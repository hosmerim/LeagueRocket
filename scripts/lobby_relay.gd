extends Node

signal lobby_created(code: String)
signal lobby_joined(code: String)
signal lobby_updated(player_count: int)
signal lobby_error(message: String)
signal relay_connected()
signal match_started(host: bool)
signal peer_state_received(state: Array, from_host: bool)
signal peer_left()
signal match_event_received(event: Dictionary)
signal remote_ball_hit_requested(hit: Dictionary)

var relay_url := "wss://leaguerocket.onrender.com"
var socket := WebSocketPeer.new()
var connected := false
var lobby_code := ""
var is_host := false
var last_error := ""

func configure(url: String) -> void:
	var value := url.strip_edges()
	if not value.is_empty():
		relay_url = value

func connect_relay() -> void:
	lobby_code = ""
	connected = false
	if socket.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		socket.close()
	socket = WebSocketPeer.new()
	var err := socket.connect_to_url(relay_url)
	if err != OK:
		lobby_error.emit("Relay bağlantısı açılamadı")

func _process(_delta: float) -> void:
	socket.poll()
	var state := socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if not connected:
			connected = true
			relay_connected.emit()
		while socket.get_available_packet_count() > 0:
			_receive_packet()
	elif state == WebSocketPeer.STATE_CLOSED:
		if connected:
			connected = false
			lobby_error.emit("Relay bağlantısı kapandı")

func create_lobby() -> void:
	if not connected:
		lobby_error.emit("Relay sunucusuna bağlı değil")
		return
	is_host = true
	_send({"type": "create"})

func join_lobby(code: String) -> void:
	if not connected:
		lobby_error.emit("Relay sunucusuna bağlı değil")
		return
	lobby_code = code.strip_edges().to_upper()
	is_host = false
	_send({"type": "join", "code": lobby_code})

func start_match() -> void:
	if not is_host:
		lobby_error.emit("Oyunu yalnızca lobi sahibi başlatabilir")
		return
	_send({"type": "start"})


func send_game_state(state: Array) -> void:
	if connected and not lobby_code.is_empty() and socket.get_current_outbound_buffered_amount() < 32768:
		_send({"type": "game_state", "host": is_host, "state": state})


func send_match_event(event: Dictionary) -> void:
	if connected and not lobby_code.is_empty():
		_send({"type": "match_event", "event": event})


func send_ball_hit_request(hit: Dictionary) -> void:
	if connected and not lobby_code.is_empty():
		_send({"type": "ball_hit_request", "hit": hit})


func send_queue_request() -> void:
	if connected:
		_send({"type": "queue"})

func leave_lobby() -> void:
	if connected:
		_send({"type": "leave"})
	lobby_code = ""
	is_host = false

func _send(payload: Dictionary) -> void:
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var err := socket.send_text(JSON.stringify(payload))
	if err != OK:
		lobby_error.emit("Mesaj gönderilemedi")

func _receive_packet() -> void:
	var text: String = socket.get_packet().get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	var payload: Dictionary = parsed as Dictionary
	var type: String = str(payload.get("type", ""))
	match type:
		"created":
			lobby_code = str(payload.get("code", ""))
			lobby_created.emit(lobby_code)
			lobby_updated.emit(1)
		"joined":
			lobby_code = str(payload.get("code", lobby_code))
			lobby_joined.emit(lobby_code)
			lobby_updated.emit(int(payload.get("player_count", 2)))
		"player_joined":
			lobby_updated.emit(int(payload.get("player_count", 2)))
		"player_left":
			var player_count := int(payload.get("player_count", 1))
			lobby_updated.emit(player_count)
			if player_count < 2:
				peer_left.emit()
		"start":
			is_host = bool(payload.get("host", false))
			match_started.emit(is_host)
		"game_state":
			var state: Variant = payload.get("state", {})
			if state is Array:
				peer_state_received.emit(state as Array, bool(payload.get("host", false)))
		"match_event":
			var event: Variant = payload.get("event", {})
			if event is Dictionary:
				match_event_received.emit(event as Dictionary)
		"ball_hit_request":
			var hit: Variant = payload.get("hit", {})
			if hit is Dictionary:
				remote_ball_hit_requested.emit(hit as Dictionary)
		"error":
			lobby_error.emit(str(payload.get("message", "Lobby hatası")))
