extends SceneTree

const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const Progress := preload("res://scripts/progress.gd")
var shell := Shell.new()
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failed = true

func choose(id: String) -> void:
	shell.focus = shell.panel.actions.find(id)
	check(shell.focus >= 0, id)
	shell.choose()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(shell)
	var original := Progress.new(true)
	original.select(C.Room.ARCHIVE)
	original.reach(C.CHECKPOINTS,true)
	shell.progress = original
	shell.open("home")
	choose("forecast")
	check(shell.forecast != null, "daily")
	var back := InputEventAction.new()
	back.action = "back"
	back.pressed = true
	shell._input(back)
	check(shell.page == "home" and not shell.forecast, "daily return")
	choose("hell")
	choose("strike")
	var game := shell.game
	game.set_physics_process(false)
	game.set_tablet(true)
	root.focus_exited.emit()
	check(shell.page == "pause" and paused and not game.layer.visible, "lost focus pauses safely")
	choose("guide")
	check(shell.page == "guide" and paused, "guide during play")
	choose("back")
	check(shell.page == "pause" and paused, "guide back to pause")
	choose("resume")
	check(not paused and game == shell.game, "resume after focus loss")
	game.player.position = game.nav.goal
	game.check_progress()
	check(shell.page == "" and game.hell and not game.carrying, "archive required")
	game._physics_process(C.DT)
	game.replay.ticks = C.HELL_SECONDS*C.HZ - 1
	game._physics_process(C.DT)
	check(shell.page == "fail" and shell.failure == "hell.fail_time", "deadline")
	choose("repeat")
	game = shell.game
	check(game.player.position == game.nav.spawn and game.replay.ticks == 0, "fresh retry")
	game.player.position = game.guards.front().position + game.guards.front().facing*C.CELL
	game._physics_process(C.DT)
	check(shell.page == "fail" and shell.failure == "hell.fail_sight", "first sight ends attempt")
	shell.back()
	check(shell.progress == original and original.checkpoint == C.CHECKPOINTS and original.carrying, "campaign remains intact")
	shell.queue_free()
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Mode checks: ", "FAILED" if failed else "PASS")
	quit(int(failed))
