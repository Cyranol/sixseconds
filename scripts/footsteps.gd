extends AudioStreamPlayer2D

const C := preload("res://scripts/config.gd")
const StepNoise := preload("res://scripts/noise.gd")
var rhythm := StepNoise.new()

func _init(hz: float) -> void:
	var pulse := AudioStreamWAV.new()
	pulse.format = AudioStreamWAV.FORMAT_16_BITS
	pulse.mix_rate = C.AUDIO_RATE
	var count := roundi(C.AUDIO_RATE * C.PULSE_SECONDS)
	var bytes := PackedByteArray()
	bytes.resize(count * C.SAMPLE_BYTES)
	for i in count:
		var t := float(i) / C.AUDIO_RATE
		var wave := sin(TAU * hz * t) + randf_range(-C.GRIT, C.GRIT)
		bytes.encode_s16(i * C.SAMPLE_BYTES, roundi(C.IMPACT * wave * exp(-C.DECAY * t)))
	pulse.data = bytes
	stream = pulse
	max_distance = C.EAR_RANGE
	panning_strength = C.PAN

func update_step(from: Vector2, to: Vector2) -> bool:
	position = to
	if rhythm.step(not from.is_equal_approx(to)):
		play()
		return true
	return false
