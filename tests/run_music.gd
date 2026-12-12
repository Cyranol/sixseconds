extends SceneTree

const Song := preload("res://scripts/theme_music.gd")
const State := preload("res://scripts/guard_state.gd")
const C := preload("res://scripts/config.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)

func run() -> void:
	var music := Song.new()
	root.add_child(music)
	var game := {"layer": {"visible": false}, "captor": C.NO_GUARD,
		"guards": [{"state": {"mode": State.PATROL}}], "alert": {"ticks": 0}}
	music.advance(C.DT, 0, "home", null)
	check(music.samples.is_empty(), "no synthesis when muted")
	var start := Time.get_ticks_usec()
	var slices := 0
	while music.samples.size() < Song.LENGTHS.size():
		music.advance(C.DT, C.MUSIC, "home", null)
		slices += 1
	print("Synthesis: ", Time.get_ticks_usec() - start, " us in ", slices, " slices")
	for sample in music.samples:
		var data := sample.data
		var peak := 0
		for i in range(0, data.size(), C.SAMPLE_BYTES):
			peak = maxi(peak, absi(data.decode_s16(i)))
		check(peak > 0 and peak < C.PCM_PEAK and sample.stereo, "non-clipping stereo")
	music.advance(C.DT, C.MUSIC, "home", null)
	check(music.mode == "title" and music.step == 0, "title")
	for i in C.DECOY_TICKS:
		music.advance(C.DT, C.MUSIC, "", game)
	check(music.mode == "stealth" and music.step == C.SONG_PHRASE, "six seconds")
	game.alert.ticks = C.ALERT_TICKS
	music.advance(C.DT, C.MUSIC, "", game)
	check(music.mode == "alert", "alert")
	game.guards.front().state.mode = State.CHASE
	music.advance(C.DT, C.MUSIC, "", game)
	check(music.mode == "chase", "chase")
	var previous: float = music.gain[Song.PAD]
	game.layer.visible = true
	music.advance(C.DT, C.MUSIC, "", game)
	check(music.gain[Song.PAD] < previous, "tablet ducking")
	game.layer.visible = false
	music.advance(C.DT, C.MUSIC, "pause", game)
	check(music.mode == "pause", "pause")
	game.captor = 0
	music.advance(C.DT, C.MUSIC, "", game)
	check(music.mode == "caught", "caught")
	for i in C.HZ:
		music.advance(C.DT, C.MUSIC, "result", game)
	check(music.finish_note == C.CODA.size(), "exit cadence")
	music.advance(C.DT, 0, "home", null)
	for voice in music.voices:
		check(not voice.playing or is_zero_approx(voice.volume_linear), "mute active notes")
	music.queue_free()
	await create_timer(C.STEP_TICKS * C.DT).timeout
	print("Music checks: ", "PASS" if failures == 0 else "FAILED")
	quit(1 if failures else 0)
