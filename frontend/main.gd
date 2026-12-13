extends Node2D

signal cleared
signal failed(reason: String)

const C := preload("res://config.gd")
const Relay := preload("res://backend/relay.gd")
const RelayView := preload("res://frontend/relay_view.gd")
const Guard := preload("res://backend/guard.gd")
const State := preload("res://backend/guard_state.gd")
const Buffer := preload("res://backend/delay_buffer.gd")
const AlertHistory := preload("res://backend/alert_history.gd")
const View := preload("res://frontend/view.gd")
const Touch := preload("res://frontend/touch_controls.gd")
const MarkBar := preload("res://frontend/mark_bar.gd")
const Decoy := preload("res://backend/decoy.gd")
const Echo := preload("res://backend/echo.gd")
const EchoView := preload("res://frontend/echo_view.gd")
const Bank := preload("res://frontend/sound_bank.gd")
const StepNoise := preload("res://backend/noise.gd")
const Footsteps := preload("res://frontend/footsteps.gd")
const Replay := preload("res://backend/replay.gd")
const Verdict := preload("res://frontend/verdict.gd")
const Nav := preload("res://backend/nav.gd")
const Progress := preload("res://backend/progress.gd")
const Text := preload("res://frontend/lettering.gd")
const Settings := preload("res://frontend/settings.gd")

const Stamina := preload("res://backend/stamina.gd")
const Alert := preload("res://backend/alert.gd")

var stamina := Stamina.new()
var alert := Alert.new()
var alert_history: AlertHistory
var world: View
var hud: View
var tools := View.new()
var posture := C.WALK
var floor_speed := 1.0
var layer: CanvasLayer
var tablet: View
var player: CharacterBody2D
var guards: Array[Guard] = []
var histories: Array[Buffer] = []
var decoy := Decoy.new()
var echo := Echo.new()
var phantom := EchoView.new()
var echo_audio := Footsteps.new()
var echo_text: Node2D
var echo_caption := ""
var echo_key := ""
var echo_meter: ColorRect
var lure_audio: Footsteps
var beacon: Line2D
var lure_text: Node2D
var lure_caption := ""
var steps: Footsteps
var rhythm := StepNoise.new()
var cues: Array[AudioStreamPlayer] = []
var boots: Array[Footsteps] = []
var facing := Vector2.UP
var size: Vector2
var nav := Nav.new()
var progress: Progress
var checkpoint := 0 # 本次尝试的进度，重开不覆盖“继续游戏”的存档。
var settings: Settings
var device: int
var touch: Touch
var cursor: Line2D
var pause_tag: View
var mark_bar := MarkBar.new()
var feed_sample := -1
var new_read := false
var data: Dictionary
var blackout: ColorRect
var blackout_ticks := 0
var replay := Replay.new()
var archive: Node2D
var archive_label: Node2D
var carrying := false
var departure: Vector2
var full_run := false
var personal_best := false
var hell := false
var restricted_assist: bool:
	get: return settings.assist and not hell
var timer_row: Node2D
var relay: Relay
var circuit := RelayView.new()
var tip: View
var tip_left := 0
var tip_seen := false
var tip_synced := false
var synced: bool:
	get: return relay.linked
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
	steps = Footsteps.new(progress.stage)
	for i in C.MASTER_VOICES:
		var voice := AudioStreamPlayer.new()
		cues.append(voice)
		add_child(voice)
	blackout = ColorRect.new()
	for area in nav.walls:
		var wall := StaticBody2D.new()
		wall.position = area.get_center()
		wall.collision_layer = C.WALL_LAYER
		var shape := RectangleShape2D.new()
		shape.size = area.size
		add_body(wall, shape)
	player.position = nav.spawn if checkpoint == 0 else nav.checkpoints[checkpoint - 1]
	departure = player.position
	full_run = checkpoint == 0
	carrying = (checkpoint > 0 and progress.carrying) or progress.stage in progress.archives
	replay.target_ticks = ceili(nav.distance(departure, nav.goal) / C.WALK * C.TARGET_TIME_FACTOR * C.HZ)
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
	alert_history = AlertHistory.new(data.delay_ms)
	for tick in alert_history.lag * C.SAMPLE_TICKS + 1:
		alert_history.record(AlertHistory.NORMAL)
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
		var audio := Footsteps.new(progress.stage, boots.size() + 1)
		boots.append(audio)
		add_child(audio)
	record_frame()
	world.install(self, size, nav, progress.stage)
	world.build(size, nav, false, guards, progress.stage)
	for point in range(1, checkpoint + 1):
		if point == checkpoint or progress.has_slot(progress.stage, point):
			world.activate(point)
	relay = Relay.new(nav.links, data.get("pulses", []))
	circuit.relay = relay
	world.add_child(circuit)
	world.landmarks.append_array(nav.links)
	echo.record(player.position, false)
	world.add_child(phantom)
	add_child(echo_audio)
	lure_audio = Footsteps.new()
	add_child(lure_audio)
	beacon = world.line(world, world.circle(C.DECOY_RING), C.PULSE, C.EDGE, true)
	beacon.hide()
	add_child(layer)
	layer.add_child(tablet)
	tablet.scale = Vector2.ONE * C.TABLET_SCALE
	tablet.position = size * (1.0 - C.TABLET_SCALE) - Vector2.ONE * C.TABLET_MARGIN
	tablet.build(size, nav, true, guards, progress.stage)
	cursor = tablet.line(tablet, tablet.circle(C.CURSOR_SIZE), C.CYAN, C.EDGE, true)
	cursor.position = size / 2
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		tablet.line(cursor, [-axis * C.RADIUS, axis * C.RADIUS], C.PAPER, C.EDGE)
	blackout.position = tablet.position
	blackout.size = size * tablet.scale
	blackout.color = Color.BLACK
	blackout.hide()
	layer.add_child(blackout)
	if data.blackout_seconds:
		Text.write(blackout, tr("hud.offline"), blackout.size / 2 - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, C.PULSE, true)
	layer.add_child(mark_bar)
	mark_bar.changed.connect(sync_marks)
	get_window().focus_exited.connect(mark_bar.cancel_hold)
	get_window().mouse_exited.connect(mark_bar.cancel_hold)
	pause_tag = View.new()
	layer.add_child(pause_tag)
	pause_tag.position = tablet.position - Vector2.DOWN * C.ASSIST_BADGE.y
	pause_tag.box(Rect2(Vector2.ZERO, C.ASSIST_BADGE), C.PULSE)
	var tag_center := (C.ASSIST_BADGE - Vector2.DOWN * C.BAR_TYPE) / 2
	Text.write(pause_tag, tr("hud.assist"), tag_center, C.BAR_TYPE, C.MENU_BG, true)
	var note := Rect2(Vector2.RIGHT * C.ASSIST_BADGE.x, C.ASSIST_BADGE)
	pause_tag.box(note, C.MENU_BG)
	Text.write(pause_tag, tr("hud.vision"), note.get_center() - Vector2.DOWN * C.SMALL / 2, C.SMALL, C.PULSE, true)
	var hud_layer := CanvasLayer.new()
	add_child(hud_layer)
	hud = View.new()
	hud_layer.add_child(hud)
	hud.signs(size, data, progress.stage, hell)
	hud.show_saves(progress)
	hud.add_child(tools)
	tools.box(C.ECHO_HUD, C.HUD_PANEL)
	echo_meter = tools.box(Rect2(C.ECHO_HUD.position + Vector2.DOWN * (C.ECHO_HUD.size.y - C.EDGE), Vector2(0, C.EDGE)), C.ECHO_INK)
	if nav.archive != Vector2.ZERO:
		archive = world.archive_icon(nav.archive)
		hud.archive_icon(C.ARCHIVE_HUD - Vector2(C.CELL, -C.BAR_TYPE / 2))
		show_archive()
	apply_settings()
	layer.hide()
	if hell:
		notify(tr("hell.quest") % C.HELL_SECONDS, C.ENEMY)
		update_timer()
	elif not progress.practice and full_run and progress.stage not in progress.cleared:
		match progress.stage:
			C.Room.POWER: notify(tr("touch.first") if device == C.TOUCH else tr("hud.first") % settings.label("tablet",device), C.ACCENT, C.NOTE_FIRST)
			C.Room.ARCHIVE: notify(tr("hud.second"), C.PULSE, C.NOTE_FIRST)
			C.Room.GARAGE: notify(tr("hud.third") % settings.label("decoy",device), C.PULSE, C.NOTE_FIRST)
			C.Room.CANTEEN: notify(tr("hud.fourth") % echo_key, C.ECHO_INK, C.NOTE_FIRST)
			C.Room.SERVER: notify(tr("hud.fifth"), C.PULSE, C.NOTE_FIRST)
			C.Room.SURGERY: notify(tr("hud.sixth") % hud.hearing_cells(C.CROUCH, true), C.DOG_INK, C.NOTE_FIRST)
			C.Room.ROOF: notify(tr("hud.seventh"), C.MARK, C.NOTE_FIRST)
			C.Room.CLOCK: notify(tr("hud.last"), C.ENEMY, C.NOTE_FIRST)

func apply_settings() -> void:
	if device == C.TOUCH and not touch:
		touch = Touch.new()
		hud.add_child(touch)
	if touch:
		touch.visible = device == C.TOUCH
		touch.reset()
	tablet.modulate.a = float(settings.opacity) / C.PERCENT
	cursor.visible = device == C.PAD
	pause_tag.visible = restricted_assist
	mark_bar.configure(tablet, settings, device, restricted_assist)
	world.vision_mode = C.FLASHLIGHT if hell else settings.effective_vision()
	world.noise_dashes.visible = restricted_assist
	hud.hints(size, data.delay_ms, settings, device, data.tablet_once and progress.snapshot.size() == guards.size())
	update_decoy()
	echo_key = settings.label("echo", device)
	update_echo()

func trigger_echo() -> void:
	if get_tree().paused or (layer.visible and restricted_assist) or not echo.start():
		return
	replay.echo = echo
	replay.echo_tick = replay.ticks
	play_cue("echo_start")
	# 起始位置也是回声的一帧，按键时不推进封锁线或静音时钟。
	update_relay(player.position, 0)
	update_echo()

func update_echo() -> void:
	var remaining := C.ECHO_TICKS - (echo.tick if echo.used else echo.path.size() - 1)
	var seconds := ceili(float(remaining) / C.HZ)
	var caption: String
	if echo.used:
		caption = tr("hud.echo_play") % seconds if remaining > 0 else tr("hud.echo_spent")
	elif remaining > 0:
		caption = tr("hud.echo_wait") % [echo_key, seconds]
	elif echo.ready:
		caption = tr("hud.echo_ready") % echo_key
	else:
		caption = tr("hud.echo_move") % [echo_key, C.ECHO_DISTANCE / C.CELL]
	var amount := remaining if echo.used else C.ECHO_TICKS - remaining
	echo_meter.size.x = C.ECHO_HUD.size.x * maxf(0, amount) / C.ECHO_TICKS
	echo_meter.color = C.ECHO_INK if (echo.active and remaining > 0) or echo.ready else C.MUTED
	if echo.active or echo.ready:
		phantom.display(echo, echo.tick, not echo.used)
	else:
		phantom.hide()
	if caption == echo_caption:
		return
	echo_caption = caption
	if echo_text:
		echo_text.queue_free()
	var at := C.ECHO_HUD.get_center() - Vector2.DOWN * C.SMALL / 2
	echo_text = Text.write(tools, caption, at, C.SMALL, echo_meter.color, true, C.ECHO_HUD.size.x - C.FRAME)

func play_cue(key: String, through_pause := false) -> void:
	var voice: AudioStreamPlayer = cues.pop_front()
	voice.process_mode = PROCESS_MODE_ALWAYS if through_pause or key in ["open", "close", "pin", "unpin"] else PROCESS_MODE_PAUSABLE
	voice.stream = Bank.clip(key)
	voice.play()
	cues.append(voice)

func drop_decoy() -> void:
	if get_tree().paused or (layer.visible and restricted_assist) or not decoy.drop(player.position):
		return
	replay.lure = {"tick": replay.ticks, "point": decoy.point}
	beacon.position = decoy.point
	lure_audio.position = decoy.point
	beacon.show()
	play_cue("arm")
	update_decoy()

func update_decoy() -> void:
	var seconds := ceili(float(decoy.remaining) / C.HZ)
	var caption := tr("hud.spent")
	if not decoy.used:
		caption = tr("hud.decoy") % [settings.label("decoy", device), C.DECOY_TICKS / C.HZ]
	elif decoy.remaining:
		caption = tr("hud.armed") % seconds
		var amount := ceili(C.SEGMENTS * float(decoy.remaining) / C.DECOY_TICKS)
		beacon.points = world.circle(C.DECOY_RING).slice(0, maxi(2, amount))
		beacon.closed = false
	elif decoy.ringing:
		caption = tr("hud.ringing")
		var phase := float((decoy.elapsed - C.DECOY_TICKS) % C.STEP_TICKS) / C.STEP_TICKS
		beacon.closed = true
		beacon.points = world.circle(lerpf(C.DECOY_RING, C.HEARING, phase))
		beacon.modulate.a = 1.0 - phase
	else:
		beacon.hide()
	if caption == lure_caption:
		return
	lure_caption = caption
	if lure_text:
		lure_text.queue_free()
	else:
		tools.box(C.DECOY_HUD, C.HUD_PANEL)
	var at := C.DECOY_HUD.get_center() - Vector2.DOWN * C.SMALL / 2
	var ink := C.MUTED if decoy.used and not decoy.remaining and not decoy.ringing else C.PULSE
	lure_text = Text.write(tools, caption, at, C.SMALL, ink, true, C.DECOY_HUD.size.x - C.FRAME)

func add_body(body: PhysicsBody2D, shape: Shape2D) -> void:
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func record_frame(final := false) -> void:
	var frozen: bool = data.tablet_once and progress.snapshot.size() == guards.size()
	var level := progress.snapshot_alert if frozen else alert_history.delayed()
	replay.sample(player.position, guards, histories, alert.level, level, blackout_ticks > 0,
			progress.snapshot if frozen else [], final)

func show_verdict() -> void:
	set_physics_process(false)
	verdict = Verdict.new()
	add_child(verdict)
	verdict.present(replay, captor, nav, guards, data.delay_ms, settings.label("retry", device), device)

func show_archive() -> void:
	archive.visible = not carrying
	if archive_label:
		archive_label.queue_free()
	archive_label = Text.write(hud, tr("hud.archive") % int(carrying), C.ARCHIVE_HUD, C.BAR_TYPE, C.ARCHIVE_INK)

func check_progress() -> void:
	if archive and not carrying and player.position.distance_to(nav.archive) <= C.PAD_RADIUS:
		carrying = true
		var length := nav.distance(departure, nav.archive) + nav.distance(nav.archive, nav.goal)
		replay.target_ticks = ceili(length / C.WALK * C.TARGET_TIME_FACTOR * C.HZ)
		show_archive()
		notify(tr("hell.saved" if hell else "hud.archive_ok"), C.ARCHIVE_INK)
		play_cue("archive")
	if blackout_ticks > 0:
		blackout_ticks -= 1
		if blackout_ticks == 0:
			play_cue("power_on")
	for i in range(checkpoint, nav.checkpoints.size()):
		if player.position.distance_to(nav.checkpoints[i]) <= C.PAD_RADIUS:
			checkpoint = i + 1
			progress.reach(checkpoint, carrying)
			hud.show_saves(progress)
			if progress.save_error:
				notify(tr("menu.save_error"), C.ENEMY)
			elif not progress.practice:
				notify(tr("hud.save_ok") % checkpoint, C.PAD_INK)
			world.activate(checkpoint)
			if checkpoint == data.blackout_checkpoint:
				blackout_ticks = roundi(data.blackout_seconds * C.HZ)
				play_cue("power_off")
			elif not progress.practice and progress.save_error.is_empty():
				play_cue("save")
	if blackout.visible and blackout_ticks == 0 and layer.visible:
		update_feed()
	blackout.visible = blackout_ticks > 0
	tablet.visible = not blackout.visible
	mark_bar.visible = tablet.visible
	if blackout.visible:
		mark_bar.cancel_hold()
	if player.position.distance_to(nav.goal) > C.PAD_RADIUS:
		return
	if hell and not carrying:
		if not tip_left:
			notify(tr("hell.need"), C.ARCHIVE_INK)
		return
	set_physics_process(false)
	layer.hide()
	replay.finish()
	record_frame(true)
	if not hell:
		if full_run:
			personal_best = progress.record_run(replay, synced)
		progress.next_stage(carrying)
	cleared.emit()

func set_tablet(open: bool) -> void:
	if open == layer.visible:
		return
	layer.visible = open
	if touch:
		touch.buttons.tablet.color = C.RADAR if open else C.HUD_PANEL
	world.mark_layer.visible = not open
	mark_bar.cancel_hold()
	if open:
		# 只在打开时选边，瞄准标记时地图不会在鼠标下移动。
		var x := size.x * (1.0 - C.TABLET_SCALE) - C.TABLET_MARGIN
		if player.position.x > size.x / 2:
			x = C.TABLET_MARGIN
		for item in [tablet, mark_bar, blackout, pause_tag]:
			item.position.x = x
	if open and tablet.visible:
		mark_bar.hover(cursor.position if device == C.PAD else tablet.get_local_mouse_position())
	play_cue("open" if open else "close")
	if open:
		new_read = not data.tablet_once or progress.snapshot.size() != histories.size()
	else:
		get_tree().paused = false

func move_cursor(delta: float) -> void:
	if not layer.visible or not tablet.visible:
		return
	mark_bar.advance(delta)
	if device == C.PAD:
		var dir := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		cursor.position = (cursor.position + dir * C.CURSOR_SPEED * delta).clamp(C.CENTER, size - C.CENTER)
		mark_bar.hover(cursor.position)

func mark(event: InputEvent) -> void:
	if layer.visible and tablet.visible:
		var point := cursor.position if device == C.PAD else tablet.get_local_mouse_position()
		if event is InputEventMouse:
			point = tablet.get_global_transform_with_canvas().affine_inverse() * event.position
		mark_bar.handle(event, point)

func sync_marks() -> void:
	play_cue("pin" if tablet.marks.size() > world.marks.size() else "unpin")
	world.show_marks(tablet.marks)
	replay.pins = tablet.marks
	if replay.frames.back().tick == replay.ticks:
		replay.frames.back().pins = replay.pins

func update_feed() -> void:
	if blackout_ticks > 0:
		return
	if data.tablet_once and new_read:
		progress.freeze(histories, alert_history)
		hud.hints(size, data.delay_ms, settings, device, true)
	replay.viewed(progress.snapshot if data.tablet_once else [], progress.snapshot_alert)
	if new_read:
		replay.predict(player.position)
		new_read = false
	var sample := replay.ticks / C.SAMPLE_TICKS
	if feed_sample == sample or (data.tablet_once and feed_sample >= 0):
		return
	feed_sample = sample
	var hist_level := progress.snapshot_alert if data.tablet_once else alert_history.delayed()
	for i in guards.size():
		var pose := progress.snapshot[i] if data.tablet_once else histories[i].delayed()
		if not data.tablet_once:
			tablet.show_track(i, histories[i].trail)
		tablet.show_guard(i, pose, true, guards[i].has_sight(pose.origin), true, hist_level)

func move_player() -> float:
	var direction := Input.get_vector("left", "right", "up", "down")
	var running := Input.is_action_pressed("run")
	var crouching := Input.is_action_pressed("crouch")
	if device == C.TOUCH:
		direction = touch.motion
		running = touch.gait == "run"
		crouching = touch.gait == "crouch"
	var pace := stamina.step(running, crouching, not direction.is_zero_approx(), restricted_assist)
	hud.show_stamina(stamina.seconds, stamina.state == Stamina.EXHAUSTED, replay.ticks)
	var before := player.position
	floor_speed = nav.speed_at(before)
	player.velocity = direction * pace * floor_speed
	player.move_and_slide()
	if not layer.visible:
		if device == C.PAD:
			var aim := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
			if not aim.is_zero_approx():
				facing = aim.normalized()
		elif device == C.TOUCH:
			if touch.aim.is_finite() and touch.aim != player.position:
				facing = player.position.direction_to(touch.aim)
			elif not direction.is_zero_approx():
				facing = direction.normalized()
		elif player.position != get_global_mouse_position():
			facing = player.position.direction_to(get_global_mouse_position())
	var stepped := rhythm.step(not before.is_equal_approx(player.position))
	var next := C.WALK if pace == C.RUN and before.is_equal_approx(player.position) else pace
	if next != posture:
		posture = next
		world.set_posture(posture)
	if posture == C.RUN:
		world.run_trail(before, player.position)
	return C.SOUND[pace] if stepped else 0.0

func _physics_process(_delta: float) -> void:
	if captor != C.NO_GUARD:
		var state := guards[captor].state
		state.advance(false, false)
		world.show_player(Transform2D(facing.angle(), player.position), true, float(state.ticks) / C.ARREST_TICKS)
		return
	if layer.visible:
		update_feed()
		if restricted_assist:
			get_tree().paused = true
			return
	alert.advance(guards)
	var scan := replay.ticks % C.SIGHT_TICKS == 0
	var previous_position := player.position
	var sound := move_player()
	var echo_step := false
	if not echo.used or echo.active:
		echo.record(player.position, sound > 0)
		echo_step = echo.advance()
		if echo_step:
			echo_audio.position = echo.position
			echo_audio.strike("echo")
		update_echo()
	var ping := decoy.advance()
	if ping:
		lure_audio.strike("run")
	if beacon.visible:
		update_decoy()
	var here := player.position
	update_relay(here)
	if relay.mute:
		sound = 0.0
	elif sound > 0:
		steps.position = here
		steps.strike("crouch" if posture == C.CROUCH else ("run" if posture == C.RUN else "walk"))
		world.pulse_noise()
	var speed := snappedf(player.get_real_velocity().length() / C.CELL, 0.001)
	var quiet := speed == 0 or relay.mute > 0
	world.noise_ring.visible = not quiet
	hud.show_motion(posture, speed, floor_speed, quiet)
	var at_top := here.y < C.ECHO_HUD.end.y + C.CELL
	hud.gait_badge.position.y = size.y - 2*C.CELL if at_top else C.CELL
	tools.position.x = C.CELL - C.DECOY_HUD.position.x if at_top and here.x > C.DECOY_HUD.position.x - C.CELL else 0.0
	var breach := relay.crossed(previous_position, here)
	if breach and not hell:
		trigger_breach(here)
	var exposed := false
	var reports: Array[Vector2] = []
	for i in guards.size():
		var guard := guards[i]
		var before := guard.pose()
		var previous := guard.state.mode
		# 单条感知射线每个物理步都判定，只有整片视锥的绘制使用 10 Hz。
		var clear := world.ray(before.origin, here) == here
		world.clear_sight[guard] = clear
		if ping:
			guard.lure(decoy.point)
		if echo_step:
			guard.lure(echo.position, true)
		var sees := guard.step(here, clear, sound)
		if previous == State.RETURN and guard.state.mode != State.PATROL:
			previous = State.PATROL
		if previous != State.CHASE and guard.state.mode in [State.CHASE, State.ARREST]:
			reports.append(guard.last_target)
			# 回放沿用原有发现事件入口，包含搜索途中重新发现的情况。
			if previous == State.LOST:
				previous = State.PATROL
		replay.observe(i, previous, before, guard, here)
		boots[i].follow(before.origin, guard, previous)
		exposed = exposed or sees or (clear and guard.in_cone(here - guard.position))
		if guard.state.mode == State.ARREST and captor == C.NO_GUARD:
			captor = i
	# 同一帧先完成所有守卫的感知，再统一处理首次和后续发现。
	replay.sightings += reports.size()
	var raised := false
	for point in reports:
		raised = alert.detected(guards, point) or raised
	if not reports.is_empty():
		play_cue("alarm" if raised else "chase")
	for i in guards.size():
		histories[i].record(guards[i].pose())
	alert_history.record(alert.level)
	var held := captor != C.NO_GUARD
	replay.advance(here, guards, breach or exposed or not reports.is_empty(), held)
	if hell:
		if replay.ticks % C.HZ == 0:
			update_timer()
		var cause := ""
		if breach:
			cause = "hell.fail_red"
		elif held or not reports.is_empty():
			cause = "hell.fail_sight"
		elif replay.ticks >= C.HELL_SECONDS*C.HZ and (not carrying or here.distance_to(nav.goal) > C.PAD_RADIUS):
			cause = "hell.fail_time"
		if cause != "":
			set_physics_process(false)
			record_frame(true)
			layer.hide()
			failed.emit(cause)
			return
	if held:
		if touch:
			touch.hide()
		play_cue("caught")
		for guard in guards:
			if guard.state.mode == State.LOST:
				guard.state.enter(State.PATROL)
		print(tr("hud.arrest"))
		layer.hide()
	else:
		check_progress()
	if replay.frames.back().tick != replay.ticks:
		record_frame(held)
	hud.show_status(alert.ticks, alert.alarm, blackout_ticks)
	world.show_player(Transform2D(facing.angle(), here), held, 0.0)
	for i in guards.size():
		var guard := guards[i]
		var sighted := guard.has_sight(guard.position)
		var sniffing := guard.dog and boots[i].cue != null and boots[i].cue.playing
		world.show_guard(i, guard.pose(), world.can_player_see(guard), sighted, scan, alert.level, sniffing)

func notify(message: String, color: Color, duration := C.NOTE_TICKS) -> void:
	if tip:
		tip.hide()
		tip.queue_free()
	tip = View.new()
	hud.add_child(tip)
	var width := minf(Text.width(message,C.NOTE_FONT),C.NOTE_LIMIT)
	var plate := Rect2(-width/2-C.CELL,-C.NOTE_SIZE/2,width+C.CELL*2,C.NOTE_SIZE)
	tip.plate(plate, C.HUD_PANEL, color, C.BEVEL)
	Text.write(tip,message,Vector2.UP*C.NOTE_FONT/2,C.NOTE_FONT,color,true,width)
	tip.position = Vector2(C.SCREEN.x/2, C.NOTE_LOW if player.position.y < C.NOTE_AVOID else C.NOTE_Y)
	tip_left = duration

func update_relay(here: Vector2, elapsed := 1) -> void:
	if tip_left:
		tip_left -= elapsed
		tip.modulate.a = minf(1.0,float(tip_left)/C.NOTE_FADE)
		if absf(tip.position.y-here.y) < C.CELL*2:
			tip.position.y = C.NOTE_LOW if here.y < C.SCREEN.y/2 else C.NOTE_Y
	var was := relay.contact
	var ghost := echo.position if echo.active else Vector2.ZERO
	if relay.step(here, ghost, elapsed):
		play_cue("sync")
		world.noise_ring.hide()
	circuit.refresh(here, ghost)
	if relay.mute:
		if relay.mute % C.HZ == 0:
			notify(tr("hud.link") % (relay.mute / C.HZ), C.LINK_TINT, C.HZ + C.NOTE_FADE)
	elif relay.contact >= 0 and not echo.used:
		if was != relay.contact:
			tip_synced = false
			notify(tr("hud.echo_hold" if relay.contact != relay.visited else "hud.echo_help"), C.LINK_TINT)
		if relay.contact != relay.visited and not tip_synced and echo.ready:
			notify(tr("hud.echo_match") % echo_key, C.LINK_TINT)
			tip_synced = true
	elif not tip_seen and layer.visible and progress.stage == C.FIRST_STAGE:
		tip_seen = true
		notify(tr("touch.closed") if device == C.TOUCH else tr("hud.first_open") % settings.label("tablet",device), C.PULSE)

func trigger_breach(here: Vector2) -> void:
	if alert.alarm:
		return
	if not alert.ticks:
		alert.detected(guards, here)
	alert.detected(guards, here)
	replay.sightings += 1
	play_cue("alarm")
	notify(tr("hud.signal"), C.ENEMY)

func update_timer() -> void:
	if timer_row:
		timer_row.queue_free()
	var left := C.HELL_SECONDS - replay.ticks / C.HZ
	timer_row = Text.write(hud,tr("hell.title") % left,C.HELL_CLOCK,C.BAR_TYPE,C.ENEMY,true)
