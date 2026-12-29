class_name Sounds
extends Node
## Krótkie dźwięki liczone przy starcie, bez plików audio.

const RATE := 22050
## Im bliżej kamery wyląduje kulka, tym wyższy ton (pentatonika, w półtonach).
const SCALE: Array[int] = [0, 2, 4, 7, 9, 12]

var enabled := true

var _players := {}


func _init() -> void:
	_add(&"land", _notes([392.0], 0.0, 0.22, 0.5))
	_add(&"win", _notes([523.25, 659.25, 783.99, 1046.5], 0.1, 0.5, 0.35))
	_add(&"turn", _whoosh(0.3, 0.3))
	_add(&"blocked", _thud(0.2, 0.6))


func land(nearness: float) -> void:
	var note := SCALE[roundi(clampf(nearness, 0.0, 1.0) * (SCALE.size() - 1))]
	play(&"land", pow(2.0, note / 12.0))


func play(sound: StringName, pitch := 1.0) -> void:
	if enabled:
		_players[sound].pitch_scale = pitch
		_players[sound].play()


func _add(sound: StringName, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -6.0
	add_child(player)
	_players[sound] = player


## Tony jak z drewnianych cymbałków: podstawowy i krótki, jasny składnik uderzenia.
static func _notes(frequencies: Array[float], gap: float, length: float, volume: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int((gap * (frequencies.size() - 1) + length) * RATE))
	for n in frequencies.size():
		var first := int(n * gap * RATE)
		for i in int(length * RATE):
			var t := float(i) / RATE
			var envelope := minf(t / 0.003, 1.0) * minf((length - t) / 0.02, 1.0)
			var tone := sin(TAU * frequencies[n] * t) * exp(-t * 14.0)
			tone += 0.3 * sin(TAU * frequencies[n] * 4.0 * t) * exp(-t * 60.0)
			samples[first + i] += tone * envelope * volume
	return samples


static func _whoosh(length: float, volume: float) -> PackedFloat32Array:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var samples := PackedFloat32Array()
	samples.resize(int(length * RATE))
	var smooth := 0.0
	for i in samples.size():
		var part := float(i) / samples.size()
		smooth = lerpf(smooth, random.randf_range(-1.0, 1.0), 0.05 + 0.12 * sin(PI * part))
		samples[i] = smooth * pow(sin(PI * part), 2.0) * volume * 2.0
	return samples


static func _thud(length: float, volume: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(length * RATE))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(190.0, 95.0, t / length) / RATE
		samples[i] = sin(phase) * exp(-t * 16.0) * minf(t / 0.003, 1.0) * minf((length - t) / 0.02, 1.0) * volume
	return samples
