extends SceneTree

const C := preload("res://scripts/config.gd")
const Shell := preload("res://scripts/shell.gd")
const Progress := preload("res://scripts/progress.gd")
const Nav := preload("res://scripts/nav.gd")
const REMAPPED := [[1,2], [3,2], [7,1], [7,2]]
const WAIT_TICKS := 60 * C.HZ

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failed = true

func run() -> void:
	var shell := Shell.new()
	root.add_child(shell)
	shell.progress = Progress.new(true)
	shell.settings.bindings = C.BINDINGS.duplicate(true)
	shell.settings.use_web_crouch()
	check(shell.settings.bindings.crouch[C.KEYBOARD] == KEY_C, "web default")
	shell.settings.bindings = C.BINDINGS.duplicate(true)
	shell.settings.bindings.run[C.KEYBOARD] = KEY_C
	shell.settings.use_web_crouch()
	check(shell.settings.bindings.run[C.KEYBOARD] == KEY_C and shell.settings.bindings.crouch[C.KEYBOARD] == KEY_Z, "preserve assigned C")
	shell.settings.bindings.crouch[C.KEYBOARD] = KEY_F
	shell.settings.use_web_crouch()
	check(shell.settings.bindings.crouch[C.KEYBOARD] == KEY_F, "preserve custom crouch")
	for pair in REMAPPED:
		shell.progress.select(pair[0])
		shell.progress.reach(pair[1])
		shell.play()
		var game := shell.game
		game.set_physics_process(false)
		await physics_frame
		await physics_frame
		var at := game.player.position
		check(at == game.nav.checkpoints[pair[1] - 1], "checkpoint loaded")
		var safe := true
		# 使用同一实机场景的碰撞体及原始巡逻首帧，跳过重复绘制。
		for tick in WAIT_TICKS:
			for guard in game.guards:
				if guard.step(at, game.world.ray(guard.position, at) == at, 0.0):
					safe = false
					break
			if not safe:
				break
		check(safe, "unsafe checkpoint %s %s" % [pair, at])
		print("Stage ", pair[0], " checkpoint ", pair[1], " ", at, " safe ", safe)
	shell.progress.select(C.FIRST_STAGE)
	shell.play()
	var game := shell.game
	game.set_physics_process(false)
	await physics_frame
	await physics_frame
	var guard := game.guards.front() as Shell.Game.Guard
	guard.position = Nav.center(Vector2i(11, 10))
	guard.facing = Vector2.UP
	guard.wait = C.HZ
	game.player.position = Nav.center(Vector2i(12, 10))
	game._physics_process(C.DT)
	check(game.world.clear_sight[guard], "open sight")
	game.player.position = Nav.center(Vector2i(8, 10))
	game._physics_process(C.DT)
	check(not game.world.clear_sight[guard], "wall blocks on next tick")
	game.world.set_posture(C.CROUCH)
	for tick in C.HZ:
		game.world.show_player(Transform2D(-PI/2, game.nav.spawn), false, 0)
	var rays := game.world.light.polygon
	check(is_equal_approx(rays[C.RAYS / 2 + 1].length(), C.LIGHT_RANGE), "crouch light range")
	check(is_equal_approx(rays[1].angle_to(rays[-1]), C.LIGHT_ANGLE), "crouch light angle")
	shell.open("home")
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Fairness checks: ", "FAILED" if failed else "PASS")
	quit(int(failed))
