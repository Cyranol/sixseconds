extends SceneTree

const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const Cases := preload("res://tests/test_cases.gd")
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failed = true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var shell := Shell.new()
	root.add_child(shell)
	var save := Cases.InMemoryProgress.new(true)
	save.practice = false
	shell.progress = save
	shell.play()
	var game := shell.game
	game.replay.ticks = C.HZ
	game.player.position = game.nav.archive
	game.check_progress()
	game.player.position = game.nav.goal
	game.check_progress()
	var id := str(C.FIRST_STAGE)
	check(game.personal_best and save.records[id].clean, "first record")
	check(save.records[id].route.size() == 4, "spawn and exit")
	shell.open("home")
	shell.open("journal")
	await process_frame
	check(shell.panel.actions.size() == C.STAGES + 1, "record rows")
	shell.choose()
	shell.back()
	save.select(C.FIRST_STAGE)
	save.reach(1)
	shell.play()
	game = shell.game
	game.replay.ticks = C.HZ / 2
	game.player.position = game.nav.goal
	game.check_progress()
	check(not game.personal_best and save.records[id].time == C.HZ, "checkpoint cannot beat full run")
	save.select(C.FIRST_STAGE)
	shell.play()
	game = shell.game
	game.replay.ticks = C.HZ * 2
	game.replay.sightings = 1
	game.relay.linked = true
	game.player.position = game.nav.goal
	game.check_progress()
	check(save.records[id].clean and save.records[id].linked and save.records[id].time == C.HZ, "independent achievements")
	shell.open("home")
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Journal checks: ", "FAILED" if failed else "PASS")
	quit(int(failed))
