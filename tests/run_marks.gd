extends SceneTree

const Shell := preload("res://scripts/shell.gd")
const C := preload("res://scripts/config.gd")
const A := Vector2(128, 160)
const B := Vector2(512, 384)
const D := Vector2(944, 560)
const EXTRA := Vector2(816, 720)
var menu := Shell.new()
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] ", label)
		failures += 1

func click(point: Vector2, button := MOUSE_BUTTON_LEFT, down := true) -> void:
	var event := InputEventMouseButton.new()
	event.position = menu.game.tablet.get_global_transform_with_canvas() * point
	event.button_index = button
	event.pressed = down
	menu._input(event)

func run() -> void:
	root.add_child(menu)
	menu.settings.bindings = C.BINDINGS.duplicate(true)
	menu.settings.install()
	menu.progress.stage = C.FIRST_STAGE
	menu.progress.checkpoint = 0
	menu.play()
	var g := menu.game
	g.set_physics_process(false)
	click(A)
	check(g.tablet.marks.is_empty(), "closed tablet")
	g.set_tablet(true)
	click(-A)
	check(g.tablet.marks.is_empty(), "outside tablet")
	for point in [A, B, D, EXTRA]:
		click(point)
	check(g.tablet.marks == {0:A, 1:B, 2:D}, "capacity")
	click(g.tablet.badges[1] / g.tablet.scale)
	check(g.tablet.marks == {0:A, 2:D}, "cancel by letter without renumbering")
	click(EXTRA)
	check(g.tablet.marks[1] == EXTRA, "reuse B")
	click(A, MOUSE_BUTTON_RIGHT)
	click(A, MOUSE_BUTTON_RIGHT, false)
	check(g.tablet.marks == {0:A, 2:D}, "undo most recent placement")
	click(D)
	click(A, MOUSE_BUTTON_RIGHT)
	g.set_tablet(false)
	check(g.world.mark_layer.is_visible_in_tree() and g.world.marks == {0:A}, "world waypoint")
	g.set_tablet(true)
	click(A, MOUSE_BUTTON_RIGHT, false)
	check(g.tablet.marks == {0:A} and not g.world.mark_layer.visible, "cancel pending undo")
	click(A, MOUSE_BUTTON_RIGHT)
	g.blackout_ticks = 2
	g.check_progress()
	click(B)
	check(not g.mark_bar.visible and not g.mark_bar.holding and g.tablet.marks == {0:A}, "blackout")
	g.check_progress()
	menu.settings.bindings.run[C.KEYBOARD] = -MOUSE_BUTTON_RIGHT
	menu.settings.install()
	g.apply_settings()
	click(A, MOUSE_BUTTON_RIGHT)
	click(A, MOUSE_BUTTON_RIGHT, false)
	check(g.tablet.marks == {0:A} and not g.mark_bar.allow_undo, "respect rebind")
	menu.settings.bindings = C.BINDINGS.duplicate(true)
	menu.settings.install()
	menu.settings.assist = true
	g.apply_settings()
	g._physics_process(C.DT)
	click(B)
	click(A, MOUSE_BUTTON_RIGHT)
	menu._process(C.PIN_CLEAR_SECONDS - C.DT)
	check(paused and g.tablet.marks.size() == 2 and g.mark_bar.progress.size.x > 0, "hold while paused")
	menu._process(C.DT)
	check(g.tablet.marks.is_empty() and g.world.marks.is_empty() and g.mark_bar.progress.size.x == 0, "clear")
	click(A)
	click(A, MOUSE_BUTTON_RIGHT, false)
	check(g.tablet.marks == {0:A}, "release cannot undo twice")
	g.replay.ticks = C.SAMPLE_TICKS
	g.record_frame()
	click(B)
	g.replay.ticks += C.SAMPLE_TICKS
	g.record_frame()
	click(A)
	g.set_tablet(false)
	g.captor = 0
	g.show_verdict()
	g.verdict.seek(g.replay.ticks)
	check(g.verdict.live.marks == {1:B}, "replay deletion")
	g.verdict.seek(C.SAMPLE_TICKS)
	check(g.verdict.history.marks == {0:A, 1:B}, "seek before deletion")
	g.verdict.seek(0)
	check(g.verdict.live.marks == {0:A}, "first snapshot unchanged")
	menu.play()
	check(menu.game.world.marks.is_empty(), "new attempt")
	menu.open("home")
	# 加速跑帧时音频线程仍按真实时间释放平板开合声。
	await process_frame
	OS.delay_msec(C.SAMPLE_MS)
	await process_frame
	print("Mark checks: ", "PASS" if failures == 0 else "FAILED")
	quit(1 if failures else 0)
