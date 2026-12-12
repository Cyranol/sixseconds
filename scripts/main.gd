extends Node2D

signal cleared

const C := preload("res://scripts/config.gd")
const Guard := preload("res://scripts/guard.gd")
const State := preload("res://scripts/guard_state.gd")
const Buffer := preload("res://scripts/delay_buffer.gd")
const View := preload("res://scripts/view.gd")
const Footsteps := preload("res://scripts/footsteps.gd")
const Replay := preload("res://scripts/replay.gd")
const Verdict := preload("res://scripts/verdict.gd")
const Nav := preload("res://scripts/nav.gd")
const Progress := preload("res://scripts/progress.gd")
const Text := preload("res://scripts/lettering.gd")
const Settings := preload("res://scripts/settings.gd")

var world: View
var layer: CanvasLayer
var tablet: View
var player: CharacterBody2D
var guards: Array[Guard] = []
var histories: Array[Buffer] = []
var steps: Footsteps
var boots: Array[Footsteps] = []
var facing := Vector2.UP
var size: Vector2
var nav := Nav.new()
var progress: Progress
var settings: Settings
var device: int
var cursor: Line2D
var pause_tag: View
var feed_sample := -1
var data: Dictionary
var blackout: ColorRect
var blackout_ticks := 0
var replay := Replay.new()
var captor := C.NO_GUARD
var verdict: Verdict

func _init(save: Progress, options: Settings, source: int, level: Dictionary) -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	progress = save
	settings = options
	device = source
	data = level

func _ready() -> void:
	var path := C.MAP % progress.stage
	var error := nav.build(data)
	if error.is_empty() and int(data.delay_ms) not in C.DELAYS_MS:
		error = tr("error.delay")
	if not error.is_empty():
		set_physics_process(false)
		set_process_input(false)
		push_error(path + " " + error)
		get_tree().quit(FAILED)
		assert(false, path + " " + error)
		return
	size = Vector2(nav.grid.region.size) * C.CELL
	world = View.new()
	layer = CanvasLayer.new()
	tablet = View.new()
	player = CharacterBody2D.new()
	steps = Footsteps.new(C.PLAYER_HZ)
	blackout = ColorRect.new()
	for area in nav.walls:
		var wall := StaticBody2D.new()
		wall.position = area.get_center()
		wall.collision_layer = C.WALL_LAYER
		var shape := RectangleShape2D.new()
		shape.size = area.size
		add_body(wall, shape)
	player.position = nav.spawn if progress.checkpoint == 0 else nav.checkpoints[progress.checkpoint - 1]
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	player.collision_layer = 0
	player.collision_mask = C.WALL_LAYER
	var body := CircleShape2D.new()
	body.radius = C.RADIUS
	add_body(player, body)
	var listener := AudioListener2D.new()
	player.add_child(listener)
	listener.make_current()
	add_child(steps)
	for entry in data.guards:
		var guard := Guard.new(entry, nav.grid, nav.glare)
		guards.append(guard)
		guard.state.arrested.connect(show_verdict)
		var history := Buffer.new(data.delay_ms)
		histories.append(history)
		for tick in history.lag * C.SAMPLE_TICKS:
			history.record(guard.pose())
			guard.patrol()
		history.record(guard.pose())
		var audio := Footsteps.new(C.GUARD_HZ)
		boots.append(audio)
		add_child(audio)
	replay.sample(player.position, guards)
	add_child(world)
	world.build(size, nav, false, guards)
	world.signs(size, data, progress.stage)
	world.activate(progress.checkpoint)
	add_child(layer)
	layer.add_child(tablet)
	tablet.scale = Vector2.ONE * C.TABLET_SCALE
	tablet.position = size * (1.0 - C.TABLET_SCALE) - Vector2.ONE * C.TABLET_MARGIN
	tablet.build(size, nav, true, guards)
	cursor = tablet.line(tablet, tablet.circle(C.CURSOR_SIZE), C.CYAN, C.EDGE, true)
	cursor.position = size / 2
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		tablet.line(cursor, [-axis * C.RADIUS, axis * C.RADIUS], C.PAPER, C.EDGE)
	blackout.position = tablet.position
	blackout.size = size * tablet.scale
	blackout.color = Color.BLACK
	blackout.hide()
	layer.add_child(blackout)
	pause_tag = View.new()
	layer.add_child(pause_tag)
	pause_tag.position = tablet.position - Vector2.DOWN * C.ASSIST_BADGE.y
	pause_tag.box(Rect2(Vector2.ZERO, C.ASSIST_BADGE), C.PULSE)
	var tag_center := (C.ASSIST_BADGE - Vector2.DOWN * C.BAR_TYPE) / 2
	Text.write(pause_tag, tr("hud.assist"), tag_center, C.BAR_TYPE, C.MENU_BG, true)
	var note := Rect2(Vector2.RIGHT * C.ASSIST_BADGE.x, C.ASSIST_BADGE)
	pause_tag.box(note, C.MENU_BG)
	Text.write(pause_tag, tr("hud.vision"), note.get_center() - Vector2.DOWN * C.SMALL / 2, C.SMALL, C.PULSE, true)
	apply_settings()
	layer.hide()

func apply_settings() -> void:
	tablet.modulate.a = float(settings.opacity) / C.PERCENT
	cursor.visible = device == C.PAD
	pause_tag.visible = settings.assist
	world.vision_mode = settings.effective_vision()
	world.hints(size, data.delay_ms, settings, device)

func add_body(body: PhysicsBody2D, shape: Shape2D) -> void:
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func show_verdict() -> void:
	set_physics_process(false)
	verdict = Verdict.new()
	add_child(verdict)
	verdict.present(replay, captor, size, nav.walls, settings.label("retry", device), device)

func check_progress() -> void:
	if blackout_ticks > 0:
		blackout_ticks -= 1
	for i in range(progress.checkpoint, nav.checkpoints.size()):
		if player.position.distance_to(nav.checkpoints[i]) <= C.PAD_RADIUS:
			progress.checkpoint = i + 1
			progress.save()
			world.activate(progress.checkpoint)
			if progress.checkpoint == data.blackout_checkpoint:
				blackout_ticks = roundi(data.blackout_seconds * C.HZ)
	blackout.visible = blackout_ticks > 0
	tablet.visible = not blackout.visible
	if player.position.distance_to(nav.goal) > C.PAD_RADIUS:
		return
	set_physics_process(false)
	layer.hide()
	replay.finish()
	progress.next_stage()
	cleared.emit()

func set_tablet(open: bool) -> void:
	if open == layer.visible:
		return
	layer.visible = open
	if open:
		replay.predict()
		if data.tablet_once:
			progress.freeze(histories)
	else:
		get_tree().paused = false

func move_cursor(delta: float) -> void:
	if device == C.PAD and layer.visible and tablet.visible:
		var dir := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		cursor.position = (cursor.position + dir * C.CURSOR_SPEED * delta).clamp(C.CENTER, size - C.CENTER)

func mark(event: InputEvent) -> void:
	if layer.visible and tablet.visible:
		var point := cursor.position if device == C.PAD else tablet.get_local_mouse_position()
		if event is InputEventMouseButton:
			point = tablet.get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, size).has_point(point):
			tablet.mark(point)

func update_feed() -> void:
	var sample := replay.ticks / C.SAMPLE_TICKS
	if feed_sample == sample or (data.tablet_once and feed_sample >= 0):
		return
	feed_sample = sample
	for i in guards.size():
		var pose := progress.snapshot[i] if data.tablet_once else histories[i].delayed()
		tablet.show_guard(i, pose, true, guards[i].has_sight(pose.origin), true)

func move_player() -> float:
	var direction := Input.get_vector("left", "right", "up", "down")
	var pace := C.WALK
	if Input.is_action_pressed("crouch"):
		pace = C.CROUCH
	elif Input.is_action_pressed("run"):
		pace = C.RUN
	var before := player.position
	player.velocity = direction * pace
	player.move_and_slide()
	if not layer.visible:
		if device == C.PAD:
			var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
			if not aim.is_zero_approx():
				facing = aim.normalized()
		elif player.position != get_global_mouse_position():
			facing = player.position.direction_to(get_global_mouse_position())
	return C.SOUND[pace] if steps.update_step(before, player.position) else 0.0

func _physics_process(_delta: float) -> void:
	if captor != C.NO_GUARD:
		var state := guards[captor].state
		state.advance(false, false)
		world.show_player(Transform2D(facing.angle(), player.position), true, float(state.ticks) / C.ARREST_TICKS)
		return
	if layer.visible:
		update_feed()
		if settings.assist:
			get_tree().paused = true
			return
	var scan := replay.ticks % C.SIGHT_TICKS == 0
	var sound := move_player()
	var here := player.position
	var exposed := false
	for i in guards.size():
		var guard := guards[i]
		var before := guard.pose()
		var previous := guard.state.mode
		if scan:
			world.clear_sight[guard] = world.ray(before.origin, here) == here
		var clear := world.clear_sight[guard]
		var sees := guard.step(here, clear, sound)
		replay.observe(i, previous, before, guard, here)
		boots[i].update_step(before.origin, guard.position)
		histories[i].record(guard.pose())
		exposed = exposed or sees or (clear and guard.in_cone(here - guard.position))
		if guard.state.mode == State.ARREST and captor == C.NO_GUARD:
			captor = i
	var held := captor != C.NO_GUARD
	replay.advance(here, guards, exposed, held)
	if held:
		print(tr("hud.arrest"))
		layer.hide()
	else:
		check_progress()
	world.show_player(Transform2D(facing.angle(), here), held, 0.0)
	for i in guards.size():
		var guard := guards[i]
		world.show_guard(i, guard.pose(), world.can_player_see(guard), guard.has_sight(guard.position), scan)
