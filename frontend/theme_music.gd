extends Node

const C := preload("res://config.gd")
const Bank := preload("res://frontend/sound_bank.gd")
const State := preload("res://backend/guard_state.gd")

enum { PAD, BELL, BASS, DRUMS, CODA, BOW }
const LENGTHS := [C.PAD_DURATION, C.BELL_DURATION, C.BASS_DURATION, C.THUMP_DURATION, C.BRUSH_DURATION, C.BOW_DURATION]
var rng := RandomNumberGenerator.new()
var samples: Array[AudioStreamWAV] = []
var pcm := PackedByteArray()
var index := 0
var voices: Array[Voice] = []
var button := AudioStreamPlayer.new()
var accepted := AudioStreamPlayer.new()
var last_click := -C.NAV_INTERVAL_MS
var mode := ""
var gain := PackedFloat32Array()
var transpose := 0
var step := -1
var until_step := 0.0
var finish_note := 0
var until_note := 0.0

class Voice extends AudioStreamPlayer:
	var group: int
	var strength: float

func _ready() -> void:
	rng.seed = C.AUDIO_SEED
	process_mode = PROCESS_MODE_ALWAYS
	gain.resize(C.SONG_MIX.title.size())
	add_child(button)
	add_child(accepted)
	button.stream = Bank.clip("nav")
	accepted.stream = Bank.clip("accept")
	# 较长的提示音提前缓存，第一次被发现时无需再合成。
	for key in ["chase", "alarm", "caught", "save"]:
		Bank.clip(key)

func click(confirm := false) -> void:
	var now := Time.get_ticks_msec()
	if confirm:
		accepted.play()
	elif now - last_click >= C.NAV_INTERVAL_MS:
		button.play()
	else:
		return
	last_click = now

# 降调后长音自然拉长，左右微调相位制造宽度，低音留在中间。
func _tone(kind: int, t: float) -> Vector2:
	var x := TAU * C.D5 * t
	match kind:
		PAD:
			var phase := x + C.PAD_TAPE * sin(TAU * C.PAD_SLOW * t)
			var body := sin(phase) + C.PAD_OVERTONE * sin(phase * 2)
			var spread := x * C.PAD_DETUNE
			var width := Vector2(sin(x - spread), sin(x + spread))
			var fade := smoothstep(0, C.PAD_ATTACK, t) * smoothstep(C.PAD_DURATION, C.PAD_DURATION / 2, t)
			return (Vector2.ONE * body + width * C.PAD_AIR) * fade
		BELL:
			var edge := C.BELL_INDEX * exp(-t * C.BELL_BLOOM) * sin(C.BELL_RATIO * x)
			var width := Vector2(sin(x - x * C.BELL_DETUNE), sin(x + x * C.BELL_DETUNE))
			var fade := minf(t / C.BELL_ATTACK, 1.0) * exp(-t * C.BELL_DECAY)
			return (Vector2.ONE * sin(x + edge) + width * C.BELL_SHINE) * fade
		BASS:
			var phase := x / 4
			var body := sin(phase) + C.BASS_EDGE * sin(phase * 2) + C.BASS_GRIT * sin(phase * 3)
			return Vector2.ONE * body * minf(t / C.BASS_ATTACK, 1.0) * exp(-t * C.BASS_DECAY)
		DRUMS:
			var phase := TAU * C.THUMP_BODY * t - C.THUMP_PITCH * exp(-C.THUMP_FALL * t)
			return Vector2.ONE * sin(phase) * exp(-C.THUMP_DECAY * t) * minf(t / C.THUMP_ATTACK, 1.0)
		BOW:
			# 两侧略微失谐，弓毛摩擦只出现在音头。高次泛音先消退。
			var angle := x / 4 + C.BOW_VIBRATO * sin(TAU * t / C.SONG_STEP)
			var spread := angle * C.BOW_DRIFT
			var pair := Vector2.ZERO
			for n in C.BOW_PARTIALS.size():
				var peak: float = C.BOW_PARTIALS[n] * exp(-n * t * C.BOW_DECAY / 2)
				pair += Vector2(sin((angle - spread) * (n+1)), sin((angle + spread) * (n+1))) * peak
			var attack := smoothstep(0, C.BOW_ATTACK, t)
			var scrape := rng.randf_range(-1, 1) * C.BOW_ROSIN * exp(-t / C.BOW_ATTACK)
			return (pair + Vector2.ONE * scrape) * attack * exp(-C.BOW_DECAY * t)
		_:
			var hiss := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			var bright := C.BRUSH_EDGE * sin(TAU * C.BRUSH_METAL * t)
			return (Vector2.ONE * bright + hiss * C.BRUSH_SPREAD) * exp(-C.BRUSH_DECAY * t) * minf(t / C.CLICK_FADE, 1.0)

# Web 单线程也可逐帧准备原音，不在启动或第一次追逐时整段烘焙。
func _prepare() -> void:
	var end := Time.get_ticks_usec() + C.SONG_BUDGET_US
	var kind := samples.size()
	var duration: float = LENGTHS[kind]
	var count := roundi(C.SONG_RATE * duration)
	if index == 0:
		pcm.resize(count * C.SAMPLE_BYTES * 2)
	while index < count:
		var t := float(index) / C.SONG_RATE
		var pair := _tone(kind, t) * minf(1.0, (duration - t) / C.NOTE_RELEASE) * C.SONG_HEADROOM
		var offset := index * C.SAMPLE_BYTES * 2
		pcm.encode_s16(offset, roundi(pair.x * C.PCM_PEAK))
		pcm.encode_s16(offset + C.SAMPLE_BYTES, roundi(pair.y * C.PCM_PEAK))
		index += 1
		if index % C.SONG_BLOCK == 0 and Time.get_ticks_usec() >= end:
			return
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.stereo = true
	wave.mix_rate = C.SONG_RATE
	wave.data = pcm
	samples.append(wave)
	index = 0
	pcm = PackedByteArray()

func _note(group: int, sample_id: int, relative: float, strength: float, tuning := 1.0) -> void:
	if gain[group] <= C.SONG_SILENT:
		return
	var voice: Voice
	for candidate in voices:
		if not candidate.playing:
			voice = candidate
			break
	if not voice:
		voice = Voice.new()
		voices.append(voice)
		add_child(voice)
	voice.stream = samples[sample_id]
	voice.group = group
	voice.strength = strength
	var key := transpose if group != DRUMS else 0
	voice.pitch_scale = pow(2.0, (relative + key) / C.OCTAVE) * tuning
	voice.volume_linear = strength * gain[group]
	voice.play()

func _play_step() -> void:
	var chord: Array = C.SONG_CHANGES[step / C.SONG_PHRASE]
	var at := step % C.SONG_PHRASE
	var beat := at % C.BASS_METER
	var pad := C.PAD_ONSETS.find(at)
	if pad >= 0:
		_note(PAD, PAD, chord[1][pad % chord[1].size()] - C.OCTAVE * 2, C.PAD_GAIN)
	var lead := C.BELL_ONSETS.find(at)
	if lead >= 0:
		_note(BELL, BELL, chord[2][lead] - C.OCTAVE, C.BELL_VELOCITY[lead])
	var answer := C.BELL_ONSETS.find(at - C.BELL_ECHO)
	if answer >= 0:
		_note(BELL, BELL, chord[2][answer] - C.OCTAVE, C.BELL_VELOCITY[answer] * C.BELL_RETURN, C.ECHO_DETUNE)
	if beat in C.BASS_PATTERN:
		var pitch: float = chord[0] if beat in C.BASS_UP else chord[0] - C.OCTAVE
		_note(BASS, BASS, pitch, C.BASS_PATTERN[beat])
	# 短弓从底鼓之间穿过，警报多一条切分的高声部。
	if at in C.BOW_SWELL:
		_note(BOW, PAD, chord[0] + C.BOW_SWELL[at] - C.OCTAVE * 2, C.SWELL_GAIN)
	if at % 2 == 0:
		var note := at / 2
		_note(BOW, BOW, chord[0] + C.BOW_PHRASE[note], C.BOW_LEVELS[note % C.BOW_LEVELS.size()])
	elif mode in ["alarm", "pursuit"] and beat in C.HIGH_REPLY:
		_note(BOW, BOW, chord[0] + C.BOW_PHRASE[at / 2] + C.OCTAVE, C.HIGH_REPLY[beat])
	if beat in C.KICK_PATTERN:
		_note(DRUMS, DRUMS, 0, C.KICK_PATTERN[beat])
	elif beat in C.BRUSH_PATTERN:
		_note(DRUMS, DRUMS + 1, 0, C.BRUSH_PATTERN[beat], C.BRUSH_LOW if beat % 2 else 1.0)

func _state(page: String, game) -> String:
	if page == "fail":
		return "caught"
	if page in ["result", "win"]:
		return "result"
	if not game:
		return "title"
	if page != "":
		return "pause"
	if game.captor != C.NO_GUARD:
		return "caught"
	for guard in game.guards:
		if guard.state.mode == State.CHASE:
			return "pursuit" if game.alert.alarm else "chase"
	if game.alert.alarm:
		return "alarm"
	if game.alert.ticks:
		return "alert"
	return "blackout" if game.blackout_ticks else "stealth"

func advance(delta: float, music: int, page: String, game) -> void:
	if samples.size() < LENGTHS.size():
		if music > 0:
			_prepare()
		return
	if not game:
		transpose = 0
	elif page.is_empty():
		transpose = C.ROOM_KEYS[game.progress.stage - C.FIRST_STAGE]
	var next := _state(page, game)
	if next != mode:
		mode = next
		finish_note = 0
		until_note = 0.0
	var level := float(music) / C.PERCENT
	if game and game.layer.visible:
		level *= C.SONG_DUCK
	var fade := 1.0 - exp(-C.SONG_FADE * delta)
	var release := 1.0 - exp(-C.RESTORE_FADE * delta)
	var cooling: bool = mode in ["alert", "alarm", "stealth"] and not game.layer.visible
	for i in gain.size():
		var mix: float = C.SONG_MIX[mode][i]
		if mode in ["alert", "alarm"]:
			mix = lerpf(C.SONG_MIX.stealth[i], mix, smoothstep(0, C.ALERT_TAIL, game.alert.ticks))
		var target := level * mix
		var weight := release if cooling and target < gain[i] else fade
		gain[i] = lerpf(gain[i], target, weight) if music else 0.0
	for voice in voices:
		if voice.playing:
			voice.volume_linear = voice.strength * gain[voice.group]
	if mode == "result":
		until_note -= delta
		if finish_note < C.CODA.size() and until_note <= 0:
			if finish_note < C.CODA_PAD.size():
				_note(CODA, PAD, C.CODA_PAD[finish_note] - C.OCTAVE * 2, C.PAD_GAIN)
			_note(CODA, BELL, C.CODA[finish_note] - C.OCTAVE, C.CODA_GAIN)
			finish_note += 1
			until_note += C.CADENCE_GAP
	until_step -= delta
	if until_step <= 0.0:
		var elapsed := floori(-until_step / C.SONG_STEP) + 1
		step = (step + elapsed) % (C.SONG_PHRASE * C.SONG_CHANGES.size())
		until_step += C.SONG_STEP * elapsed
		if mode != "result":
			_play_step()
