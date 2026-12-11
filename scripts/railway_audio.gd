extends Node

const SAMPLE_RATE := 22050
var ambient: AudioStreamPlayer
var cue: AudioStreamPlayer

func _ready() -> void:
	ambient = AudioStreamPlayer.new()
	ambient.volume_db = -22.0
	ambient.stream = _make_ambient()
	add_child(ambient)
	cue = AudioStreamPlayer.new()
	cue.volume_db = -17.0
	cue.stream = _make_cue()
	add_child(cue)

func set_enabled(enabled: bool) -> void:
	if enabled and not ambient.playing:
		ambient.play()
	elif not enabled:
		ambient.stop()

func arrival() -> void:
	if ambient.playing:
		cue.play()

func _make_ambient() -> AudioStreamWAV:
	var samples := PackedByteArray()
	var duration := 8.0
	samples.resize(int(SAMPLE_RATE * duration) * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 518
	var filtered := 0.0
	for i in samples.size() / 2:
		var t := float(i) / SAMPLE_RATE
		filtered = lerpf(filtered, noise.randf_range(-1, 1), 0.065)
		var swell := (0.26 + sin(t * TAU / duration) * 0.15) * sin(t * PI / duration)
		var sample := filtered * swell + sin(t * TAU * 63) * 0.011 * swell
		samples.encode_s16(i * 2, roundi(sample * 32767))
	var stream := _stream(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size() / 2
	return stream

func _make_cue() -> AudioStreamWAV:
	var samples := PackedByteArray()
	samples.resize(int(SAMPLE_RATE * 0.68) * 2)
	for i in samples.size() / 2:
		var t := float(i) / SAMPLE_RATE
		var p := maxf(0.0, t - 0.13)
		var first := sin(t * TAU * 523.25) * exp(-10*t) * minf(t*55, 1.0)
		var second := sin(p * TAU * 783.99) * exp(-8*p) * minf(p*55, 1.0)
		var end := 1.0 - smoothstep(0.58,0.68,t)
		samples.encode_s16(i * 2, int((first + second * 0.64) * end * 5800))
	return _stream(samples)

func _stream(samples: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = samples
	return stream
