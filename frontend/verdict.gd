extends CanvasLayer

const C := preload("res://config.gd")
const View := preload("res://frontend/view.gd")
const Figure := preload("res://frontend/figure.gd")
const EchoView := preload("res://frontend/echo_view.gd")
const Skyline := preload("res://frontend/skyline.gd")
const Text := preload("res://frontend/lettering.gd")
const Replay := preload("res://backend/replay.gd")
const Nav := preload("res://backend/nav.gd")

var board := View.new()
var history := View.new()
var live := View.new()
var replay: Replay
var guards: Array
var captor: int
var summary: String
var score: String
var cursor: ColorRect
var info: View
var decoy: Line2D
var phantom: EchoView
var player: Figure
var memory: Line2D
var blackout: ColorRect
var clock := 0.0
var index := -1
var playing := true
var dragging := false

func present(record: Replay, id: int, nav: Nav, units: Array, delay_ms: int, retry: String, device: int) -> void:
	replay = record
	captor = id
	guards = units
	add_child(board)
	board.add_child(Skyline.new(false))
	Text.write(board, tr("replay.title"), C.TITLE_POS, C.TITLE_SIZE, C.PAPER, false, INF, C.HEAD_PEN)
	score = tr("replay.score") % [replay.correct, replay.total]
	var width := Text.width(score, C.BODY)
	Text.write(board, score, C.VERDICT_SCORE - Vector2(width, C.BODY / 2), C.BODY, C.ACCENT)
	build_map(history, C.MAP_ORIGIN, nav, tr("replay.history") % (delay_ms / C.MS_PER_SECOND), C.FEED)
	build_map(live, C.MAP_RIGHT, nav, tr("replay.live"), C.CYAN)
	draw_tracks()
	if replay.echo:
		phantom = EchoView.new()
		live.add_child(phantom)
	if not replay.lure.is_empty():
		decoy = live.line(live, live.circle(C.DECOY_RING), C.PULSE, C.REPLAY_PEN, true)
		decoy.position = replay.lure.point
	memory = live.line(live, live.circle(C.REPLAY_PIN), C.FEED, C.REPLAY_PEN, true)
	player = Figure.new(Figure.RUNNER, C.PLAYER_TRACK)
	player.scale = Vector2.ONE * C.DOT_SCALE
	live.add_child(player)
	blackout = history.box(Rect2(Vector2.ZERO, C.SCREEN), Color.BLACK)
	board.box(C.SCRUB, C.RULE)
	if replay.echo and replay.echo_tick >= replay.frames.front().tick:
		tick_mark(replay.echo_tick, C.ECHO_INK)
	var last_view := false
	for frame in replay.frames:
		if frame.viewed and not last_view:
			tick_mark(frame.tick, C.FEED)
		last_view = frame.viewed
	var turn: Dictionary = replay.turns.get(captor, {})
	var found: Dictionary = replay.detections.get(captor, {})
	event(turn, C.CYAN, "replay.turn", C.MAP_ORIGIN.x)
	event(found, C.PLAYER_TRACK, "replay.found", C.MAP_RIGHT.x)
	event({"tick": replay.ticks}, C.GUARD_TRACK, "replay.caught", C.SCRUB.end.x - C.CLOCK_PAD)
	cursor = board.box(C.SCRUB, C.CYAN)
	summary = tr("replay.no_turn")
	if found.is_empty():
		summary = tr("replay.tracking")
	elif not turn.is_empty() and found.tick >= turn.tick:
		var gap := float(found.tick - turn.tick) * C.DT
		summary = tr("replay.instant") if roundi(gap * C.TENTHS) == 0 else tr("replay.early") % gap
	elif guards[id].sentry:
		summary = tr("replay.sweep")
	var middle := C.SCREEN.x / 2
	Text.write(board, summary, Vector2(middle, C.SUMMARY_Y), C.SUMMARY_SIZE, C.PAPER, true, C.SCRUB.size.x, C.HEAD_PEN)
	var controls := tr("replay.pad" if device == C.PAD else "replay.keys")
	Text.write(board, tr("touch.replay") if device == C.TOUCH else controls, C.PLAY_KEYS, C.SMALL, C.SOFT_INK)
	board.action_plate(C.RETRY_HIT, C.PULSE, C.SUN_HIGH)
	Text.write(board, tr("replay.retry") % retry, C.RETRY_HIT.get_center() - Vector2.DOWN * C.LABEL_SIZE / 2, C.LABEL_SIZE, C.FRAME_INK, true, C.KEY_BOX.x - C.CELL)
	var back := tr("input.padpause") if device == C.PAD else tr("input.esc")
	if device == C.TOUCH:
		back = tr("touch.tap")
	board.action_plate(C.REPLAY_HOME_HIT, C.TILE, C.ACCENT)
	Text.write(board, tr("replay.back") % back, C.REPLAY_HOME_HIT.get_center() - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, C.PAPER, true, C.REPLAY_HOME_HIT.size.x - C.CELL)
	clock = maxf(replay.frames.front().tick, replay.ticks - C.PLAY_SECONDS * C.HZ)
	refresh()

func build_map(map: View, origin: Vector2, nav: Nav, caption: String, ink: Color) -> void:
	board.add_child(map)
	map.position = origin
	map.scale = Vector2.ONE * C.MAP_HEIGHT / C.SCREEN.y
	map.build(C.SCREEN, nav, true, guards)
	Text.write(board, caption, Vector2(origin.x, C.MAP_LABEL_Y), C.BODY, ink)
	var focus := map.enemies[captor]
	map.line(focus, map.circle(C.REPLAY_PIN), ink, C.REPLAY_PEN, true)

func draw_tracks() -> void:
	for id in range(-1, guards.size()):
		var points := PackedVector2Array()
		for frame in replay.frames:
			var point := frame.player if id == -1 else frame.live[id].origin
			if points.is_empty() or points[-1] != point:
				points.append(point)
		if points.size() > 1:
			var ink := C.PLAYER_TRACK if id == -1 else C.GUARD_TRACK
			live.line(live, points, Color(ink, C.TRACE_ALPHA), C.TRACE_WIDTH)

func fraction(tick: float) -> float:
	var first: int = replay.frames.front().tick
	return (tick - first) / maxi(1, replay.ticks - first)

func tick_mark(tick: int, ink: Color) -> void:
	var x := C.SCRUB.position.x + fraction(tick) * C.SCRUB.size.x
	board.box(Rect2(x - C.EDGE, C.SCRUB.position.y - C.FRAME, C.EDGE * 2, C.SCRUB.size.y + C.FRAME * 2), ink)

func event(data: Dictionary, ink: Color, key: String, x: float) -> void:
	if data.is_empty():
		return
	var caption := tr(key) + "  " + tr("replay.seconds") % (data.tick * C.DT)
	Text.write(board, caption, Vector2(x, C.EVENT_Y), C.SMALL, ink)
	if data.tick < replay.frames.front().tick:
		return
	tick_mark(data.tick, ink)
	if data.has("point"):
		var diamond := PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
		for i in diamond.size():
			diamond[i] *= C.REPLAY_PIN
		live.line(live, diamond, ink, C.REPLAY_PEN, true).position = data.point

func refresh() -> void:
	cursor.size.x = fraction(clock) * C.SCRUB.size.x
	var next := clampi(floori((clock - replay.frames.front().tick) / C.SAMPLE_TICKS), 0, replay.frames.size() - 1)
	if clock >= replay.ticks:
		next = replay.frames.size() - 1
		playing = false
	if index == next:
		return
	index = next
	var frame := replay.frames[index]
	if phantom:
		phantom.display(replay.echo, frame.tick - replay.echo_tick)
	for i in guards.size():
		var pose := frame.live[i]
		live.show_guard(i, pose, true, guards[i].has_sight(pose.origin), true, frame.level)
		live.sights[i].modulate = C.ALERT_CONE if frame.level else C.ALERT
		pose = frame.feed[i]
		history.show_guard(i, pose, true, guards[i].has_sight(pose.origin), true, frame.history_level)
	blackout.visible = frame.blackout
	player.position = frame.player
	var previous := replay.frames[maxi(index - 1, 0)].player
	player.facing = -1.0 if frame.player.x < previous.x else 1.0
	player.queue_redraw()
	if decoy:
		var age: int = frame.tick - replay.lure.tick
		decoy.visible = age >= 0 and age < C.DECOY_TICKS + C.DECOY_STEPS * C.STEP_TICKS
		var wave := float(maxi(0, age - C.DECOY_TICKS) % C.STEP_TICKS) / C.STEP_TICKS
		decoy.points = live.circle(lerpf(C.DECOY_RING, C.HEARING, wave))
		decoy.modulate.a = 1.0 - wave
	if history.marks != frame.pins:
		history.show_marks(frame.pins)
		live.show_marks(frame.pins)
	if info:
		info.hide()
		info.queue_free()
	info = View.new()
	board.add_child(info)
	memory.hide()
	for j in range(index, -1, -1):
		var past := replay.frames[j]
		if past.viewed:
			memory.position = past.feed[captor].origin
			memory.show()
			Text.write(info, tr("replay.last") % (past.tick * C.DT), C.LAST_VIEW, C.SMALL, C.FEED)
			break
	var key := "replay.closed" if memory.visible else "replay.off"
	if frame.viewed:
		key = "replay.on"
	if frame.blackout:
		key = "replay.dark"
	elif frame.frozen:
		key = "replay.frozen"
	Text.write(info, tr(key), Vector2(C.SCREEN.x / 2 - C.STAGE_PAD, C.MAP_LABEL_Y), C.BAR_TYPE, C.PULSE)
	if not frame.blackout:
		var gap := frame.feed[captor].origin.distance_to(frame.live[captor].origin) / C.CELL
		Text.write(info, tr("replay.gap") % gap, Vector2(C.SCRUB.end.x - C.CLOCK_PAD, C.MAP_LABEL_Y), C.BAR_TYPE, C.CYAN)
	var state := "replay.play" if playing else ("replay.end" if clock >= replay.ticks else "replay.stop")
	var caption := tr(state) + "    " + tr("replay.seconds") % (frame.tick * C.DT)
	Text.write(info, caption, Vector2(C.MAP_ORIGIN.x, C.CLOCK_Y), C.SMALL, C.PAPER)

func _process(delta: float) -> void:
	if playing:
		clock = minf(replay.ticks, clock + delta * C.HZ * C.PLAY_RATE)
		refresh()

func seek(tick: float) -> void:
	playing = false
	clock = clampf(tick, replay.frames.front().tick, replay.ticks)
	index = -1
	refresh()

func control(event: InputEvent) -> void:
	if event.is_action_pressed("confirm"):
		if clock >= replay.ticks:
			clock = replay.frames.front().tick
		playing = not playing
		index = -1
		refresh()
	elif event.is_action_pressed("nav_left", true):
		seek(clock - C.SEEK_SECONDS * C.HZ)
	elif event.is_action_pressed("nav_right", true):
		seek(clock + C.SEEK_SECONDS * C.HZ)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed and C.SCRUB.grow(C.BAR_TYPE).has_point(event.position)
	if dragging and event is InputEventMouse:
		var t := inverse_lerp(C.SCRUB.position.x, C.SCRUB.end.x, event.position.x)
		seek(lerpf(replay.frames.front().tick, replay.ticks, t))
