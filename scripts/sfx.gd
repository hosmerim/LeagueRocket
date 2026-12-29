extends Node
# All sounds are synthesized here, so no audio files are needed.
const RATE := 22050
var players := {}

func _ready() -> void:
	_add("engine", 0.5, func(t): return (fmod(t * 60.0, 1.0) - 0.5) * 0.5 + sin(TAU * 120.0 * t) * 0.2, true, -18.0)
	_add("boost", 0.5, func(_t): return randf_range(-0.5, 0.5), true, -16.0)
	_add("hit", 0.25, func(t): return (sin(TAU * 90.0 * t) + randf_range(-0.3, 0.3)) * exp(-18.0 * t), false, -4.0)
	_add("goal", 1.4, func(t): return (signf(sin(TAU * 220.0 * t)) + signf(sin(TAU * 277.0 * t))) * 0.22 * minf(1.0, (1.4 - t) * 3.0), false, -8.0)
	_add("pickup", 0.15, func(t): return sin(TAU * (600.0 + 2400.0 * t) * t) * (1.0 - t / 0.15) * 0.6, false, -10.0)
	_add("beep", 0.12, func(t): return sin(TAU * 660.0 * t) * 0.5, false, -10.0)

func _add(key: String, length: float, wave: Callable, loop: bool, volume: float) -> void:
	var data := PackedByteArray()
	var count := int(length * RATE)
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE), -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.volume_db = volume
	add_child(node)
	players[key] = node

func play(key: String, pitch := 1.0) -> void:
	players[key].pitch_scale = pitch
	players[key].play()

func loop(key: String, on: bool, pitch := 1.0) -> void:
	var node: AudioStreamPlayer = players[key]
	node.pitch_scale = pitch
	if on != node.playing:
		if on: node.play()
		else: node.stop()
