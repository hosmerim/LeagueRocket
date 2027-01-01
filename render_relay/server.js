const http = require('http');
const WebSocket = require('ws');

const port = Number(process.env.PORT || 8080);
const lobbies = new Map();
const queue = new Set();
const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

function makeCode() {
  let code = '';
  do {
    code = '';
    for (let i = 0; i < 8; i++) code += alphabet[Math.floor(Math.random() * alphabet.length)];
  } while (lobbies.has(code));
  return code;
}

function send(ws, payload) {
  if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(payload));
}

function broadcast(lobby, payload) {
  lobby.players.forEach((ws) => send(ws, payload));
}

const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, {'Content-Type': 'application/json'});
    res.end(JSON.stringify({ok: true, lobbies: lobbies.size}));
    return;
  }
  res.writeHead(200, {'Content-Type': 'text/plain'});
  res.end('League Rocket relay');
});

const wss = new WebSocket.Server({server});

wss.on('connection', (ws) => {
  ws.lobbyCode = null;
  ws.isHost = false;

  ws.on('message', (raw) => {
    let payload;
    try { payload = JSON.parse(raw.toString()); } catch (_) { return send(ws, {type: 'error', message: 'Geçersiz mesaj'}); }

    if (payload.type === 'create') {
      if (ws.lobbyCode) return;
      const code = makeCode();
      const lobby = {host: ws, players: new Set([ws])};
      lobbies.set(code, lobby);
      ws.lobbyCode = code;
      ws.isHost = true;
      send(ws, {type: 'created', code});
      return;
    }

    if (payload.type === 'join') {
      const code = String(payload.code || '').toUpperCase();
      const lobby = lobbies.get(code);
      if (!lobby) return send(ws, {type: 'error', message: 'Lobi bulunamadı'});
      if (lobby.players.size >= 2) return send(ws, {type: 'error', message: 'Lobi dolu'});
      ws.lobbyCode = code;
      ws.isHost = false;
      lobby.players.add(ws);
      send(ws, {type: 'joined', code, player_count: lobby.players.size});
      broadcast(lobby, {type: 'player_joined', player_count: lobby.players.size});
      return;
    }

    if (payload.type === 'start') {
      const lobby = lobbies.get(ws.lobbyCode);
      if (!lobby || !ws.isHost) return send(ws, {type: 'error', message: 'Oyunu başlatma yetkiniz yok'});
      if (lobby.players.size < 2) return send(ws, {type: 'error', message: 'Rakip bekleniyor'});
      lobby.players.forEach((player) => send(player, {type: 'start', host: player === lobby.host}));
      return;
    }

    if (payload.type === 'game_state') {
      const lobby = lobbies.get(ws.lobbyCode);
      if (!lobby || !lobby.players.has(ws)) return;
      const state = Array.isArray(payload.state) ? payload.state : [];
      lobby.players.forEach((player) => {
        if (player !== ws && player.bufferedAmount < 32768) {
          send(player, {type: 'game_state', host: ws.isHost, state});
        }
      });
      return;
    }

    if (payload.type === 'match_event') {
      const lobby = lobbies.get(ws.lobbyCode);
      if (!lobby || !lobby.players.has(ws) || !ws.isHost) return;
      lobby.players.forEach((player) => {
        if (player !== ws) send(player, {type: 'match_event', event: payload.event});
      });
      return;
    }

    if (payload.type === 'ball_hit_request') {
      const lobby = lobbies.get(ws.lobbyCode);
      if (!lobby || !lobby.players.has(ws) || ws.isHost) return;
      send(lobby.host, {type: 'ball_hit_request', hit: payload.hit});
      return;
    }

    if (payload.type === 'leave') {
      leaveLobby(ws);
    }

    if (payload.type === 'queue') {
      if (queue.has(ws)) return;
      queue.add(ws);
      ws.lobbyCode = 'QUEUE';
      send(ws, {type: 'joined', code: 'QUEUE', player_count: 1});
      if (queue.size >= 2) {
        const players = Array.from(queue);
        queue.clear();
        const code = makeCode();
        const lobby = {host: players[0], players: new Set(players)};
        lobbies.set(code, lobby);
        players[0].isHost = true;
        players[0].lobbyCode = code;
        players[1].isHost = false;
        players[1].lobbyCode = code;
        lobby.players.forEach((player) => send(player, {type: 'player_joined', player_count: 2}));
        lobby.players.forEach((player) => send(player, {type: 'start', host: player === lobby.host}));
      }
      return;
    }
  });

  ws.on('close', () => leaveLobby(ws));
});

function leaveLobby(ws) {
  queue.delete(ws);
  if (!ws.lobbyCode) return;
  const lobby = lobbies.get(ws.lobbyCode);
  if (!lobby) return;
  lobby.players.delete(ws);
  if (ws.isHost || lobby.players.size === 0) {
    broadcast(lobby, {type: 'player_left', player_count: lobby.players.size});
    lobby.players.forEach((player) => { player.lobbyCode = null; player.isHost = false; });
    lobbies.delete(ws.lobbyCode);
  } else {
    broadcast(lobby, {type: 'player_left', player_count: lobby.players.size});
  }
  ws.lobbyCode = null;
  ws.isHost = false;
}

server.listen(port, '0.0.0.0', () => console.log(`League Rocket relay listening on ${port}`));
