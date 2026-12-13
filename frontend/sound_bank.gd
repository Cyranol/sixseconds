extends RefCounted

const C := preload("res://config.gd")
static var clips: Dictionary[String, AudioStreamWAV] = {}

static func clip(key: String, take := 0, stage := 0) -> AudioStreamWAV:
	var id := "%s/%d/%d" % [key, take, stage]
	if clips.has(id):
		return clips[id]
	var layers: Array = C.VOICES[key]
	if stage:
		layers = layers + [C.FLOOR_TAIL[stage - C.FIRST_STAGE]]
	var shape: Array = C.STEP_TAKES[take]
	var step := key in C.STEP_KEYS
	var rng := RandomNumberGenerator.new()
	rng.seed = C.AUDIO_SEED + take
	var mix := PackedFloat32Array()
	for j in layers.size():
		var layer: Array = layers[j]
		var start := roundi(layer[0] * C.AUDIO_RATE * shape[1])
		var level: float = shape[2] if j else 1.0
		var surface := stage > 0 and j == layers.size() - 1
		if surface and key == "crouch":
			level *= C.FLOOR_SOFTNESS
		if step:
			level *= C.STEP_GAIN
		var count := roundi(layer[1] * C.AUDIO_RATE)
		var omega: float = TAU * layer[2] * shape[0] / C.AUDIO_RATE
		var sweep: float = (TAU * layer[3] * shape[0] / C.AUDIO_RATE - omega) / count
		var tone: float = layer[4] * level
		var texture: float = layer[5] * level
		var fall := exp(-float(layer[6]) / C.AUDIO_RATE)
		var gain := 1.0
		var grain := 0.0
		var sole := step and not surface
		var cutoff := C.GRAIN_FILTER if sole else C.NOISE_FILTER
		mix.resize(maxi(mix.size(), start + count))
		var phase := 0.0
		var noise := 0.0
		for i in count:
			phase += omega
			omega += sweep
			noise = lerpf(noise, rng.randf_range(-1.0, 1.0), cutoff)
			var body := sin(phase)
			if sole:
				# 鞋底摩擦和低频冲击来自同一段噪声，减少重复的纯音。
				grain = lerpf(grain, noise, C.SOLE_FILTER)
				body = body * C.SOLE_TONE + grain * C.SOLE_GRAIN
			var fade := minf(1.0, mini(i, count - i) / C.FADE_SAMPLES)
			mix[start + i] += (body * tone + noise * texture) * gain * fade
			gain *= fall
	var bytes := PackedByteArray()
	bytes.resize(mix.size() * C.SAMPLE_BYTES)
	for i in mix.size():
		bytes.encode_s16(i * C.SAMPLE_BYTES, roundi(clampf(mix[i], -1.0, 1.0) * C.PCM_PEAK))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = C.AUDIO_RATE
	wave.data = bytes
	clips[id] = wave
	return wave
