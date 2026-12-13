extends SceneTree

const Backdrop := preload("res://scripts/backdrop.gd")
const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const SIZES := [Vector2i(1366,768), Vector2i(2560,1494), Vector2i(1920,1200),
	Vector2i(2560,1080), Vector2i(960,1080), Vector2i(1024,768)]
var failures := 0

class TestSettings extends "res://scripts/settings.gd":
	func save() -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("[FAIL] ", root.size, " ", what)
		failures += 1

func press(at: Vector2) -> void:
	var pixels := Vector2(root.size)
	var factor := minf(pixels.x / C.SCREEN.x, pixels.y / C.SCREEN.y)
	var click := InputEventMouseButton.new()
	click.position = pixels / 2 + (at - C.SCREEN / 2) * factor
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, false)
	click.pressed = false
	root.push_input(click, false)

func check_movement(settings: TestSettings) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	var arrows := {"up": KEY_UP, "left": KEY_LEFT, "down": KEY_DOWN, "right": KEY_RIGHT}
	for action in arrows:
		event.keycode = arrows[action]
		check(event.is_action_pressed(action), "arrow moves " + action)
		event.keycode = C.BINDINGS[action][C.KEYBOARD]
		check(event.is_action_pressed(action), "primary moves " + action)
	settings.bind("run", C.KEYBOARD, KEY_UP)
	event.keycode = KEY_UP
	check(event.is_action_pressed("run") and not event.is_action_pressed("up"), "custom arrow wins")
	settings.reset_keys()
	check(event.is_action_pressed("up") and not event.is_action_pressed("run"), "reset restores arrow")

func run() -> void:
	var shell := Shell.new()
	root.add_child(shell)
	var scenery := shell.panel.scenery
	shell.render()
	check(shell.panel.scenery == scenery and scenery.is_visible_in_tree(), "reuse menu background")
	shell.settings = TestSettings.new()
	shell.settings.bindings = C.BINDINGS.duplicate(true)
	shell.settings.install()
	check_movement(shell.settings)
	shell.progress.stage = C.FIRST_STAGE
	shell.progress.checkpoint = 0
	shell.play()
	var game := shell.game
	game.set_physics_process(false)
	game.set_tablet(true)
	var backdrop: Backdrop
	for child in game.get_children():
		if child is Backdrop:
			backdrop = child
	for dimensions in SIZES:
		root.size = dimensions
		await process_frame
		var pixels := Vector2(root.size)
		var visible := root.get_visible_rect().size
		var margin := root.global_canvas_transform.origin
		check(visible.is_equal_approx(C.SCREEN + margin * 2), "center")
		check(backdrop and backdrop.buffer.size == root.size and backdrop.position.is_equal_approx(-margin)
			and (pixels * backdrop.scale).is_equal_approx(visible), "background fits window")
		check(visible.x >= C.SCREEN.x and visible.y >= C.SCREEN.y, "complete map")
		check((root.get_stretch_transform() * visible).distance_to(pixels) < 1, "full window")
		# 从物理像素发出点击，不借用被测画布的坐标变换。
		var point := Vector2(224,352)
		var pos := game.tablet.position + point * C.TABLET_SCALE
		for i in 2:
			press(pos)
			if i == 0:
				check(game.world.marks.has(0) and game.world.marks[0].distance_to(point) < 2, "physical click")
		check(game.tablet.marks.is_empty(), "second click cancels")
		press(C.PAUSE_HIT.get_center())
		check(shell.page == "pause" and not game.layer.visible, "click pause")
		press(C.PAUSE_ROW + Vector2(C.NAV_WIDTH / 2, C.NAV_STEP + C.NAV_HEIGHT / 2))
		press(C.SETTINGS_POS + Vector2(C.CELL, C.OPTION_ROWS.find("bind") * C.SETTINGS_STEP + C.SETTINGS_HEIGHT / 2))
		check(shell.page == "bind", "mouse navigation to bindings")
		var old_close := Vector2(C.SETTINGS_POS.x + C.SETTINGS_WIDTH - C.CELL, C.HEAD_POS.y + C.TITLE_SIZE / 2)
		press(old_close)
		check(shell.page == "bind" and shell.panel.actions.count("back") == 1, "single bindings return")
		press(Vector2(C.BIND_FIRST, C.BIND_POS.y + C.BIND_HEIGHT / 2))
		check(shell.listening, "start capture")
		press(shell.panel.areas[-1].get_center())
		check(not shell.listening and shell.page == "bind" and shell.settings.bindings == C.BINDINGS, "cancel without rebinding")
		press(shell.panel.areas[-1].get_center())
		check(shell.page == "settings", "back to settings")
		press(old_close)
		check(shell.page == "settings" and shell.panel.actions.count("back") == 1, "single settings return")
		press(shell.panel.areas[-1].get_center())
		check(shell.page == "pause" and paused, "back to pause")
		press(shell.panel.areas[shell.panel.actions.find("resume")].get_center())
		check(not paused and shell.page == "" and shell.game == game, "resume same run")
		game.set_tablet(true)
	game.set_tablet(false)
	game.captor = 0
	game.show_verdict()
	press(C.RETRY_HIT.get_center())
	check(shell.game != game and shell.page == "", "click retry")
	shell.settings.bind("retry", C.KEYBOARD, -MOUSE_BUTTON_LEFT)
	shell.game.captor = 0
	shell.game.show_verdict()
	press(C.REPLAY_HOME_HIT.get_center())
	check(shell.page == "home", "home before remapped retry")
	# 连续开关平板后，等音频线程释放短音再退出测试。
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Window checks: ", "PASS" if failures == 0 else "FAILED")
	quit(1 if failures else 0)
