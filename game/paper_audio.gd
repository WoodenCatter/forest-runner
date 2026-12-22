extends AudioStreamPlayer

const SAMPLE_RATE := 22050
var clips: Dictionary = {}


func _ready() -> void:
	clips["coin"] = _make_note(660, 990, 0.22, 0.20)
	clips["hit"] = _make_note(116, 77, 0.24, 0.17)
	clips["start"] = _make_note(310, 463, 0.34, 0.13)
	clips["warmth"] = _make_note(392, 587, 0.30, 0.16)


func cue(kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	stream = clips[kind]
	play()


func _make_note(first_hz: float, tail_hz: float, duration: float, gain: float) -> AudioStreamWAV:
	var count := roundi(duration * SAMPLE_RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var time := float(i) / SAMPLE_RATE
		var tail := maxf(0.0, time - duration * 0.24)
		var first := sin(TAU * first_hz * time) + sin(TAU * first_hz * 2.01 * time) * 0.19
		var envelope := minf(time * 170, 1.0) * exp(-time * 15)
		var second := sin(TAU * tail_hz * tail) * minf(100 * tail, 1.0) * exp(-tail * 9)
		var sample := 32767 * gain * (first * envelope + second * 0.6) * (1.0 - time / duration)
		bytes.encode_s16(i * 2, clampi(roundi(sample), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = bytes
	return wav
