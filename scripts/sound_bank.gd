extends RefCounted

const C := preload("res://scripts/config.gd")
static var clips: Dictionary[String, AudioStreamWAV] = {}

static func clip(key: String) -> AudioStreamWAV:
	if clips.has(key):
		return clips[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = C.AUDIO_SEED
	var mix := PackedFloat32Array()
	for layer in C.VOICES[key]:
		var start := roundi(layer[0] * C.AUDIO_RATE)
		var count := roundi(layer[1] * C.AUDIO_RATE)
		mix.resize(maxi(mix.size(), start + count))
		var phase := 0.0
		var noise := 0.0
		for i in count:
			var t := float(i) / C.AUDIO_RATE
			var pitch := lerpf(layer[2], layer[3], float(i) / count)
			phase += TAU * pitch / C.AUDIO_RATE
			noise = lerpf(noise, rng.randf_range(-1.0, 1.0), C.NOISE_FILTER)
			var fade := minf(1.0, minf(t, layer[1] - t) / C.CLICK_FADE)
			mix[start + i] += (sin(phase) * layer[4] + noise * layer[5]) * exp(-layer[6] * t) * fade
	var bytes := PackedByteArray()
	bytes.resize(mix.size() * C.SAMPLE_BYTES)
	for i in mix.size():
		bytes.encode_s16(i * C.SAMPLE_BYTES, roundi(clampf(mix[i], -1.0, 1.0) * C.PCM_PEAK))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = C.AUDIO_RATE
	wave.data = bytes
	clips[key] = wave
	return wave
