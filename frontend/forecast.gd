extends "res://frontend/view.gd"

signal closed

const Run := preload("res://backend/forecast_run.gd")
const Postcard := preload("res://frontend/postcard.gd")
const Field := preload("res://frontend/view.gd")
const Skyline := preload("res://frontend/skyline.gd")
const Bank := preload("res://frontend/sound_bank.gd")
enum { WATCH, AIM, REVEAL, RESULT }

var run: Run
var mode := WATCH
var current_round: int
var board: Field
var map: Field
var rail: Field
var gap_line: Line2D
var trace: Line2D
var marker: Node2D
var sweep: Node2D
var digits: Node2D
var audio := AudioStreamPlayer.new()
var elapsed := 0.0
var stamp := -1
var frame := -1
var dial_ink: Color
var picked := false
var route := PackedVector2Array()

func _ready() -> void:
	add_child(Skyline.new(false))
	add_child(audio)
	audio.volume_db = C.FORECAST_SOUND_DB
	start()

func start() -> void:
	run = Run.new(Time.get_date_string_from_system())
	advance()

func cue(name: String) -> void:
	audio.stream = Bank.clip(name)
	audio.play()

func advance() -> void:
	current_round = run.scores.size()
	run.prepare()
	if board:
		board.hide()
		board.queue_free()
	board = Field.new()
	add_child(board)
	var clip := Control.new()
	clip.position = C.FORECAST_MAP.position
	clip.size = C.FORECAST_MAP.size
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.clip_contents = true
	board.add_child(clip)
	map = Field.new()
	clip.add_child(map)
	map.scale = C.FORECAST_MAP.size / C.SCREEN
	route = PackedVector2Array(run.guard.points)
	if run.stage == C.Room.SURGERY and current_round == C.FORECAST_ROUTES.size() - 1:
		map.scale *= C.FORECAST_FOCUS
	map.build(C.SCREEN, run.nav, true, [run.guard], run.stage)
	board.corners(C.FORECAST_MAP.grow(C.BEVEL), C.ACCENT, C.CELL)
	map.line(map, route, C.FRAME_INK, C.BEVEL)
	map.line(map, route, C.MUTED, C.THIN)
	for i in range(1, route.size()):
		var length := roundi(route[i - 1].distance_to(route[i]) / C.CELL)
		for step in range(1, length):
			var at := route[i - 1].lerp(route[i], float(step) / length)
			map.box(Rect2(at - Vector2.ONE * C.EDGE, Vector2.ONE * C.EDGE * 2), C.SOFT_INK)
	for i in route.size():
		var at := route[i]
		var is_end := i == 0 or i == route.size() - 1
		if is_end:
			map.line(map, map.circle(C.FRAME), C.FEED, C.REPLAY_PEN, true).position = at
		else:
			map.corners(Rect2(at - C.CENTER, C.CENTER * 2), C.SOFT_INK)
		if run.guard.dwell[i] > 0:
			var above := at.y > C.SCREEN.y / 2
			for neighbor in [i - 1, i + 1]:
				if neighbor >= 0 and neighbor < route.size() and route[neighbor].y != at.y:
					above = route[neighbor].y > at.y
			var pos := at + Vector2.UP * C.CELL * 2 * (1 if above else -1)
			var label := tr("forecast.stop") % str(run.guard.dwell[i])
			map.plate(Rect2(pos - C.FORECAST_STOP / 2, C.FORECAST_STOP), C.HUD_PANEL, C.PULSE)
			Text.write(map, label, pos - Vector2.DOWN * C.LABEL_SIZE / 2, C.LABEL_SIZE, C.PULSE, true, C.FORECAST_STOP.x - C.FRAME)
	trace = map.line(map, [], C.FEED, C.TRACE_WIDTH)
	gap_line = map.line(map, [], C.PAPER, C.EDGE)
	map.move_child(map.enemies[0], -1)
	var outline := Field.new()
	map.enemies[0].add_child(outline)
	outline.corners(Rect2(Vector2.ONE * -C.FORECAST_ARM / 2, Vector2.ONE * C.FORECAST_ARM), C.FEED)
	marker = Node2D.new()
	map.add_child(marker)
	map.glow(marker, Vector2.ZERO, C.FORECAST_ARM, Color(C.FORECAST_MARK, C.LAMP_WASH))
	map.line(marker, map.circle(C.FORECAST_PIN), C.FRAME_INK, C.DIAL_WIDTH, true)
	map.line(marker, map.circle(C.FORECAST_PIN), C.FORECAST_MARK, C.REPLAY_PEN, true)
	for axis in [Vector2.RIGHT, Vector2.DOWN, Vector2.UP, Vector2.LEFT]:
		map.line(marker, [axis * C.BEVEL, axis * C.ICON_SIZE], C.FORECAST_MARK, C.EDGE)
	watch()

func watch() -> void:
	picked = false
	marker.hide()
	trace.clear_points()
	trace.default_color = C.FEED
	frame = -1
	transition(WATCH)
	cue("open")
	animate(0)

func transition(phase: int) -> void:
	mode = phase
	elapsed = 0.0
	stamp = -1
	if rail:
		rail.hide()
		rail.queue_free()
	rail = Field.new()
	board.add_child(rail)
	var home := C.FORECAST_HOME
	var action := C.FORECAST_ACTION
	var panel := C.FORECAST_PANEL
	var result := mode == RESULT
	var finished := run.scores.size() == C.FORECAST_ROUTES.size()
	var current := current_round
	var hit: bool = result and run.scores.back() == C.PERCENT
	dial_ink = C.ACCENT if mode == AIM or hit else C.PULSE
	for i in C.BRAND_BARS:
		var pt := Vector2(C.FORECAST_TITLE.x + i * C.BRAND_STEP, C.FORECAST_DATE.y)
		rail.line(rail, [pt + Vector2.DOWN * C.SMALL, pt + Vector2.RIGHT * C.BRAND_STEP], C.PULSE if i == 0 else C.PAPER, C.BEVEL)
	Text.write(rail, tr("forecast.daily") % run.day, C.FORECAST_DATE + Vector2.RIGHT * C.ICON_SIZE, C.SMALL, C.SOFT_INK)
	var best := tr("menu.save_error") if run.save_failed else tr("forecast.best") % [run.best, run.maximum()]
	Text.write(rail, best, C.FORECAST_BEST, C.BAR_TYPE, C.ACCENT, true)
	Text.write(rail, tr("menu.forecast"), C.FORECAST_TITLE, C.TITLE_SIZE, C.PAPER, false, INF, C.HEAD_PEN)
	var stage := tr("stage.%02d" % run.stage)
	Text.write(rail, tr("forecast.round") % [current + 1, stage], C.FORECAST_TAG, C.BODY, C.SOFT_INK, false, C.FORECAST_ROW.position.x - C.FORECAST_TAG.x - C.CELL)
	for i in C.FORECAST_ROUTES.size():
		var cell := C.FORECAST_ROW
		cell.position.x += i * C.FORECAST_ROW_STEP
		var active := i == current
		var value := str(run.scores[i]) if i < run.scores.size() else tr("forecast.blank")
		var ink := C.PULSE if active else (C.ACCENT if i < current else C.RULE)
		rail.plate(cell, C.ROW_FOCUS if active else C.HUD_PANEL, ink)
		Text.write(rail, tr("forecast.slot") % [i + 1, value], cell.get_center() - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, ink if i <= current else C.MUTED, true)
	rail.plate(panel, C.TILE, C.RULE)
	var state := ["forecast.watch", "forecast.aim", "forecast.reveal", "forecast.hit" if hit else "forecast.result"][mode] as String
	if result and run.top:
		state = "forecast.record"
	Text.write(rail, tr(state), C.FORECAST_STATE, C.BODY, C.PAPER, true)
	sweep = Node2D.new()
	rail.add_child(sweep)
	sweep.position = C.FORECAST_DIAL
	sweep.draw.connect(draw_timer.bind(sweep))
	var sub := tr("forecast.enter")
	if result:
		sub = tr("forecast.error") % run.error
	elif mode == REVEAL:
		sub = tr("forecast.pace") % C.FORECAST_RATE
	elif mode == AIM:
		sub = tr("forecast.later")
	else:
		sub = stage
	Text.write(rail, sub, C.FORECAST_SUB, C.SMALL, C.SOFT_INK, true)
	rail.box(Rect2(C.FORECAST_LINE, Vector2(panel.end.x + panel.position.x - 2 * C.FORECAST_LINE.x, C.THIN)), C.RULE)
	if not result:
		legend(0, tr("forecast.ask"), C.PAPER)
		legend(1, tr("forecast.rate") % (run.guard.speed / C.CELL), C.FEED)
		legend(2, tr("forecast.rule"), C.MUTED)
	else:
		legend(0, tr("forecast.total") % [run.total, run.maximum()], C.PAPER)
		legend(1, tr("forecast.guess"), C.FORECAST_MARK)
		legend(2, tr("forecast.real"), C.FEED)
	button(home, tr("forecast.back"), C.TILE, C.PAPER)
	if mode != REVEAL:
		button(C.FORECAST_AGAIN, tr("forecast.replay"), C.TILE, C.ACCENT)
		if result and finished:
			var card := Postcard.new()
			rail.add_child(card)
			card.daily(run)
		else:
			Text.write(rail, tr("forecast.controls") if mode == AIM else tr("forecast.enter"), C.FORECAST_HINT, C.SMALL, C.MUTED, true)
	if mode == WATCH or mode == REVEAL:
		button(action, tr("forecast.playing"), C.ROW_BG, C.MUTED)
	else:
		var key := "forecast.pick" if not result else ("forecast.restart" if finished else "forecast.next")
		button(action, tr(key), C.PULSE, C.FRAME_INK)
	refresh_clock()

func button(area: Rect2, caption: String, bg: Color, ink: Color) -> void:
	if bg == C.ROW_BG:
		rail.plate(area, bg, C.RULE)
	else:
		rail.action_plate(area, bg, ink if bg == C.TILE else C.SUN_HIGH)
	Text.write(rail, caption, area.get_center() - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, ink, true)

func legend(row: int, caption: String, ink: Color) -> void:
	var at := C.FORECAST_TEXT + Vector2.DOWN * row * C.FORECAST_GAP_Y
	Text.write(rail, caption, at, C.BAR_TYPE, ink, true)

func draw_timer(dial: Node2D) -> void:
	var ratio := 1.0
	if mode == WATCH:
		ratio = elapsed / C.FORECAST_WATCH
	elif mode == REVEAL:
		ratio = elapsed / C.FORECAST_GAP
	elif mode == RESULT:
		ratio = float(run.scores.back()) / C.PERCENT
	else:
		ratio = 1.0 - C.ROOM_WASH * (sin(elapsed * TAU / C.HZ) + 1.0)
	for i in C.CLOCK_STEPS:
		var axis := Vector2.UP.rotated(TAU * i / C.CLOCK_STEPS)
		var major := i % C.CLOCK_MAJOR == 0
		var end := axis * C.FORECAST_RADIUS
		var start := end - axis * (C.DIAL_TICK if major else C.BEVEL)
		dial.draw_line(start, end, dial_ink if i < ratio * C.CLOCK_STEPS else C.RULE, C.EDGE if major else C.THIN)
	if ratio > 0:
		dial.draw_arc(Vector2.ZERO, C.FORECAST_RADIUS + C.FRAME, -PI/2, TAU * ratio - PI/2, C.DISC_SEGMENTS, dial_ink, C.REPLAY_PEN, true)

func refresh_clock() -> void:
	var ticks := C.FORECAST_GAP
	if mode == WATCH:
		ticks = C.FORECAST_WATCH - int(elapsed)
	elif mode == REVEAL:
		ticks = int(elapsed)
	var step := roundi(float(ticks) * C.TENTHS / C.HZ)
	if stamp == step:
		return
	if digits:
		digits.queue_free()
	stamp = step
	var caption := tr("forecast.score") % run.scores.back() if mode == RESULT else tr("forecast.unit") % (float(step) / C.TENTHS)
	digits = Text.write(rail, caption, C.FORECAST_DIAL - Vector2.DOWN * C.FORECAST_DIGITS, C.FORECAST_DIGITS, dial_ink, true)

func animate(tick: int) -> void:
	if frame == tick:
		return
	for i in range(frame + 1, tick + 1):
		if i % C.SAMPLE_TICKS == 0:
			trace.add_point(run.poses[i].origin)
	var pose := run.poses[tick]
	var distance := map.enemies[0].position.distance_to(pose.origin) if frame >= 0 else 0.0
	map.show_guard(0, pose, true, false, false, AlertHistory.NORMAL)
	map.patrols[0].pose(pose, distance)
	frame = tick

func _process(delta: float) -> void:
	elapsed += delta * C.HZ * (C.FORECAST_RATE if mode == REVEAL else 1.0)
	if mode == WATCH:
		animate(mini(C.FORECAST_WATCH, int(elapsed)))
		if elapsed >= C.FORECAST_WATCH:
			marker.position = run.poses[C.FORECAST_WATCH].origin
			marker.show()
			transition(AIM)
			cue("close")
	elif mode == AIM:
		var stick := Input.get_vector("left", "right", "up", "down")
		if not stick.is_zero_approx() and Input.get_vector("nav_left","nav_right","nav_up","nav_down").is_zero_approx():
			place(marker.position + stick * delta * C.FORECAST_STICK)
		marker.modulate.a = C.ROOM_GLOW + C.ROOM_WASH * sin(elapsed * TAU / C.HZ) if not picked else 1.0
	elif mode == REVEAL:
		animate(C.FORECAST_WATCH + mini(C.FORECAST_GAP, int(elapsed)))
		if elapsed >= C.FORECAST_GAP:
			if run.scores.size() == current_round:
				run.resolve(marker.position)
			gap_line.points = PackedVector2Array([marker.position, run.poses.back().origin])
			transition(RESULT)
			cue("power_on" if run.scores.back() == C.PERCENT else "arm")
	if mode != RESULT:
		refresh_clock()
		sweep.queue_redraw()

func place(point: Vector2) -> void:
	marker.position = point.clamp(C.CENTER, C.FORECAST_MAP.size / map.scale - C.CENTER)
	marker.modulate.a = 1.0
	picked = true

func reveal() -> void:
	transition(REVEAL)
	gap_line.clear_points()
	trace.clear_points()
	trace.add_point(run.poses[C.FORECAST_WATCH].origin)
	frame = C.FORECAST_WATCH - 1
	animate(C.FORECAST_WATCH)
	cue("arm")

func control(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed("back") or event.is_action_pressed("pause") or (click and C.FORECAST_HOME.has_point(event.position)):
		closed.emit()
		return
	var again: bool = click and C.FORECAST_AGAIN.has_point(event.position)
	again = again or (event is InputEventKey and event.keycode in [KEY_SPACE, KEY_X])
	again = again or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X)
	if mode != REVEAL and again:
		if mode == RESULT:
			reveal()
		else:
			watch()
		return
	var confirm: bool = event.is_action_pressed("confirm") or (click and C.FORECAST_ACTION.has_point(event.position))
	if mode == RESULT and confirm:
		if run.scores.size() == C.FORECAST_ROUTES.size():
			start()
		else:
			advance()
	elif mode == AIM:
		if click and C.FORECAST_MAP.has_point(event.position):
			place((event.position - C.FORECAST_MAP.position) / map.scale)
			cue("open")
		elif confirm and picked:
			reveal()
		else:
			var dir := Vector2.ZERO
			dir.x = int(event.is_action_pressed("nav_right", true)) - int(event.is_action_pressed("nav_left", true))
			dir.y = int(event.is_action_pressed("nav_down", true)) - int(event.is_action_pressed("nav_up", true))
			if not dir.is_zero_approx():
				place(marker.position + dir * C.CELL)
