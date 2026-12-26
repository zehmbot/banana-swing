class_name Sfx
extends Node
## The short sound effects, each made from a sliding tone and some soft noise.

const RATE := 22050

var _players := {}


func _ready() -> void:
	# Each part is [from Hz, to Hz, seconds, loudness of the tone, loudness of the noise].
	_add("grab", [[220.0, 340.0, 0.1, 0.4, 0.2]])
	_add("release", [[300.0, 620.0, 0.2, 0.15, 0.45]])
	_add("grip", [[160.0, 70.0, 0.14, 0.6, 0.3]])
	_add("banana", [[880.0, 880.0, 0.06, 0.35, 0.0], [1320.0, 1340.0, 0.16, 0.35, 0.0]])
	_add("fall", [[620.0, 140.0, 0.55, 0.35, 0.0], [110.0, 50.0, 0.2, 0.6, 0.4]])


func play(sound: String) -> void:
	_players[sound].play()


func _add(sound: String, parts: Array) -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 1
	var data := PackedByteArray()
	for part: Array in parts:
		var count := int(part[2] * RATE)
		var start := data.size()
		data.resize(start + count * 2)
		var phase := 0.0
		var hiss := 0.0
		for i in count:
			var t := float(i) / count
			phase += TAU * lerpf(part[0], part[1], t) / RATE
			hiss = lerpf(hiss, noise.randf_range(-1.0, 1.0), 0.25)
			var fade := minf(i / (0.008 * RATE), 1.0) * pow(1.0 - t, 1.5)
			var value: float = (sin(phase) * part[3] + hiss * part[4]) * fade
			data.encode_s16(start + i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = 3
	add_child(player)
	_players[sound] = player
