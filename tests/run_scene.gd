extends SceneTree

const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const Cases := preload("res://tests/test_cases.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failed = true

func run() -> void:
	var menu := Shell.new()
	root.add_child(menu)
	check(menu.panel != null and menu.page == "home", "home")
	menu.progress = Cases.InMemoryProgress.new()
	menu.settings.assist = false
	for stage in range(C.FIRST_STAGE, C.STAGES + 1):
		menu.progress.select(stage)
		menu.play()
		var game := menu.game
		if game.data.tablet_once:
			menu.progress.snapshot.append(Transform2D.IDENTITY)
		if game.data.blackout_seconds:
			game.blackout_ticks = C.HZ
		game.set_tablet(true)
		await physics_frame
		await physics_frame
		if game.data.blackout_seconds:
			check(game.replay.deadline == 0 and game.blackout.visible, "blackout")
			game.blackout_ticks = 1
			await physics_frame
		check(game.replay.deadline > 0, "first picture %d" % stage)
		game.set_tablet(false)
		if game.data.tablet_once:
			check(menu.progress.snapshot.size() == game.guards.size(), "upgraded snapshot")
			game.replay.finish()
			game.set_tablet(true)
			await physics_frame
			check(game.replay.deadline == 0, "frozen picture")
		menu.open("home")
		await process_frame
	print("Scene checks: ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)
