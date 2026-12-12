extends SceneTree

const C := preload("res://scripts/config.gd")
const Shell := preload("res://scripts/shell.gd")
const Game := preload("res://scripts/main.gd")
const State := Game.State
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failures += 1

func recording() -> void:
	var echo := Game.Echo.new()
	for i in C.ECHO_TICKS:
		echo.record(C.CENTER, false)
	check(not echo.start(), "incomplete recording")
	echo.record(C.CENTER, false)
	check(not echo.start(), "still recording")
	for i in C.ECHO_TICKS:
		var at := C.CENTER + Vector2.RIGHT * minf(i + 1, C.CELL)
		echo.record(at, i == C.STEP_TICKS - 1)
	check(echo.ready and echo.start() and echo.position == C.CENTER, "oldest position on wrap")
	var beats := []
	var exact := true
	for t in range(1, C.ECHO_TICKS + 1):
		echo.record(C.SCREEN, true)
		if echo.advance():
			beats.append(t)
		exact = exact and echo.active and echo.position == C.CENTER + Vector2.RIGHT * minf(t, C.CELL)
	check(exact and beats == [C.STEP_TICKS], "exact path, waits and beats")
	echo.advance()
	check(not echo.active and not echo.start(), "one use")

func investigation() -> void:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(C.SCREEN / C.CELL))
	grid.cell_size = Vector2.ONE * C.CELL
	grid.offset = C.CENTER
	grid.update()
	for kind in ["human", "dog", "sentry"]:
		var guard := Game.Guard.new({"waypoints": [[0, 0], [1, 0]], "dwell": [0, 0],
			"dog": kind == "dog", "sentry": kind == "sentry", "speed": 0 if kind == "sentry" else 1}, grid)
		var edge := C.HEARING * (C.DOG_HEARING_MULTIPLIER if guard.dog else 1.0)
		guard.lure(guard.position + Vector2.RIGHT * (edge + 1), true)
		check(guard.state.mode == State.PATROL, kind + " beyond hearing")
		guard.lure(guard.position + Vector2.RIGHT * edge, true)
		var first := C.CENTER + Vector2.DOWN * C.CELL
		for t in C.TURN_TICKS:
			if t == C.STEP_TICKS:
				guard.lure(first, true)
			guard.step(C.SCREEN, false, 0.0)
		check(guard.state.mode == State.LOST and guard.last_target == first, kind + " turning deadline")
		var second := first + Vector2.RIGHT * C.CELL
		guard.lure(second, true)
		guard.step(C.SCREEN, false, 0.0)
		check(guard.state.mode == State.LOST and guard.position != C.CENTER and guard.last_target == second,
			kind + " moving investigation")
		var player := guard.position + Vector2.LEFT * C.CELL
		guard.step(player, false, C.SOUND[C.WALK])
		guard.lure(second, true)
		check(guard.last_target == player and not guard.following_echo, kind + " real sound wins")
		guard.state.enter(State.CHASE)
		guard.lure(second, true)
		check(guard.state.mode == State.CHASE and guard.last_target == player, kind + " chase protected")
		guard.state.enter(State.PATROL)
		guard.investigate(first)
		guard.lure(second, true)
		check(guard.last_target == first and guard.state.alarm_search, kind + " alarm protected")

func run() -> void:
	recording()
	investigation()
	var shell := Shell.new()
	root.add_child(shell)
	shell.progress = Game.Progress.new(true)
	shell.settings.bindings = C.BINDINGS.duplicate(true)
	shell.settings.install()
	for pad in [false, true]:
		shell.play()
		var game := shell.game
		game.set_physics_process(false)
		var event: InputEvent
		if pad:
			event = InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_LEFT_STICK
		else:
			event = InputEventKey.new()
			event.keycode = KEY_E
		event.pressed = true
		shell._input(event)
		check(not game.echo.used, "early input free")
		for tick in C.ECHO_TICKS:
			game.echo.record(game.player.position + Vector2.RIGHT * minf(tick + 1, C.CELL), tick == C.STEP_TICKS - 1)
		game.settings.assist = true
		game.set_tablet(true)
		game.trigger_echo()
		check(not game.echo.used, "assistant pause")
		game.set_tablet(false)
		game.settings.assist = false
		shell._input(event)
		check(game.echo.active and game.phantom.visible and not game.decoy.used, "input triggers independent echo")
		for tick in C.HZ:
			game._physics_process(C.DT)
		check(game.echo.tick == C.HZ and game.echo_audio.position == game.echo.point(C.STEP_TICKS), "audio position")
		check(game.alert.ticks == 0 and game.replay.sightings == 0, "no fake alarm")
		game.captor = 0
		game.show_verdict()
		game.verdict.seek(C.HZ)
		check(game.verdict.phantom.copies.front().position == game.echo.position, "verdict position")
		game.verdict.seek(0)
		check(game.verdict.phantom.copies.front().position == game.echo.point(0), "verdict rewind")
		shell.open("home")
		await process_frame
	await create_timer(C.STEP_TICKS * C.DT).timeout
	print("Echo checks: ", "PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))
