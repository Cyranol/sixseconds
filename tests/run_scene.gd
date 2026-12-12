extends SceneTree

const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const Figure := preload("res://scripts/figure.gd")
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
	menu.progress = Cases.InMemoryProgress.new(true)
	menu.settings.assist = false
	menu.progress.archives.clear()
	for stage in range(C.FIRST_STAGE, C.STAGES + 1):
		menu.progress.select(stage)
		menu.play()
		var game := menu.game
		if game.data.tablet_once:
			menu.progress.snapshot.append(Transform2D.IDENTITY)
		if game.data.blackout_seconds:
			game.blackout_ticks = C.HZ
		game.drop_decoy()
		check(game.decoy.remaining == C.DECOY_TICKS and game.beacon.visible, "decoy available")
		game.set_tablet(true)
		await physics_frame
		await physics_frame
		if game.data.blackout_seconds:
			check(game.replay.deadline == 0 and game.blackout.visible, "blackout")
			game.blackout_ticks = 1
			await physics_frame
		check(game.replay.deadline > 0, "first picture %d" % stage)
		check(game.world.player_dot.kind == Figure.RUNNER, "player figure")
		for i in game.guards.size():
			var kind := Figure.DOG if game.guards[i].dog else Figure.GUARD
			check(game.world.patrols[i].kind == kind and game.tablet.patrols[i].kind == kind, "patrol figures")
			check(is_zero_approx(game.tablet.patrols[i].global_rotation), "upright tablet figure")
			if kind == Figure.DOG:
				var pose := game.guards[i].pose()
				game.world.show_guard(i, pose, true, false, false, game.alert.level, true)
				check(game.world.patrols[i].calling and not game.tablet.patrols[i].calling, "live dog cue only")
				game.world.show_guard(i, pose, false, false, false, game.alert.level, true)
				check(not game.world.patrols[i].is_visible_in_tree(), "hidden dog cue")
		game.set_tablet(false)
		if game.data.tablet_once:
			check(menu.progress.snapshot.size() == game.guards.size(), "upgraded snapshot")
			game.replay.finish()
			game.set_tablet(true)
			await physics_frame
			check(game.replay.deadline == 0, "frozen picture")
		game.record_frame(true)
		if stage == C.FIRST_STAGE:
			game.replay.turns[0] = {"tick": 0, "point": game.guards[0].position}
			game.replay.detections[0] = {"tick": 1, "point": game.player.position}
		game.captor = 0
		game.show_verdict()
		var verdict := game.verdict
		var text := "replay.instant" if stage == C.FIRST_STAGE else "replay.tracking"
		check(verdict.summary == tr(text), "verdict event summary")
		check(verdict.history.enemies.size() == game.guards.size(), "history")
		check(verdict.live.enemies.size() == game.guards.size(), "live")
		check(verdict.player.kind == Figure.RUNNER, "replay figure")
		verdict.seek(game.replay.ticks)
		check(not verdict.playing and verdict.player.position == game.replay.frames.back().player, "scrub")
		var button := InputEventAction.new()
		button.action = "confirm"
		button.pressed = true
		verdict.control(button)
		check(verdict.playing or game.replay.frames.size() == 1, "replay")
		menu.open("home")
		await process_frame
	# 最后一组短音在音频线程释放后再退出。
	await create_timer(C.DT * C.STEP_TICKS).timeout
	menu.progress.select(C.FIRST_STAGE)
	menu.play()
	var trial := menu.game
	var direct := trial.replay.target_ticks
	trial.player.position = trial.nav.archive
	trial.check_progress()
	check(trial.carrying and trial.replay.target_ticks > direct and not trial.archive.visible, "archive detour")
	trial.player.position = trial.nav.checkpoints.back()
	trial.check_progress()
	trial.captor = 0
	trial.show_verdict()
	var retry := InputEventAction.new()
	retry.action = "retry"
	retry.pressed = true
	menu._input(retry)
	var fresh := menu.game
	check(fresh.player.position == fresh.nav.spawn and fresh.replay.target_ticks == direct, "retry at level start")
	check(not fresh.carrying and fresh.archive.visible, "retry without undelivered archive")
	fresh.player.position = fresh.nav.checkpoints.front()
	fresh.check_progress()
	check(fresh.checkpoint == 1 and menu.progress.checkpoint == C.CHECKPOINTS, "retry preserves furthest save")
	menu.open("home")
	menu.play()
	trial = menu.game
	check(trial.player.position == trial.nav.checkpoints.back(), "continue at saved checkpoint")
	check(trial.carrying and not trial.archive.visible, "archive checkpoint")
	trial.player.position = trial.nav.goal
	trial.check_progress()
	check(menu.progress.archives == [C.FIRST_STAGE] and not menu.progress.carrying, "archive delivered")
	menu.open("home")
	menu.open("stages")
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Scene checks: ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)
