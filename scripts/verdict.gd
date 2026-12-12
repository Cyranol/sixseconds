extends CanvasLayer

const C := preload("res://scripts/config.gd")
const View := preload("res://scripts/view.gd")
const Text := preload("res://scripts/lettering.gd")
const Replay := preload("res://scripts/replay.gd")

var board := View.new()
var summary: String
var score: String

func marker(point: Vector2, turn: bool) -> void:
	var shape := board.circle(C.EVENT_RADIUS)
	if turn:
		shape = PackedVector2Array([Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT])
		for i in shape.size():
			shape[i] *= C.EVENT_RADIUS
	board.line(board, shape, C.FRAME_INK, C.FRAME, true).position = point
	board.line(board, shape, C.CYAN if turn else C.PLAYER_TRACK, C.EDGE, true).position = point

func event_row(event: Dictionary, turn: bool, ratio: float) -> void:
	var pos := C.TURN_POS if turn else C.FOUND_POS
	var label := tr("replay.turn") if turn else tr("replay.found")
	var time := tr("replay.none")
	if not event.is_empty():
		time = tr("replay.seconds") % (event.tick * C.DT)
		marker(C.MAP_ORIGIN + event.point * ratio, turn)
		marker(pos, turn)
	pos.y -= C.LABEL_SIZE / 2
	Text.write(board, label, pos + Vector2.RIGHT * C.EVENT_PAD, C.LABEL_SIZE, C.MUTED)
	Text.write(board, time, pos + Vector2.RIGHT * C.TIME_PAD, C.LABEL_SIZE, C.PAPER)

func tracks(replay: Replay, ratio: float) -> void:
	for id in range(replay.frames.front().size() - 1, -1, -1):
		var ink := C.PLAYER_TRACK if id == 0 else C.GUARD_TRACK
		var points := PackedVector2Array()
		for frame in replay.frames:
			var point := C.MAP_ORIGIN + frame[id] * ratio
			if points.is_empty() or points[-1] != point:
				points.append(point)
		if points.size() > 1:
			board.line(board, points, ink, C.TRACE_WIDTH)
		board.line(board, board.circle(C.TRACE_WIDTH), ink, C.EDGE, true).position = points[-1]

func present(replay: Replay, captor: int, size: Vector2, walls: Array[Rect2], retry: String, device: int) -> void:
	add_child(board)
	board.box(Rect2(Vector2.ZERO, size), C.FRAME_INK)
	var ratio := C.MAP_HEIGHT / size.y
	board.box(Rect2(C.MAP_ORIGIN, size * ratio), C.FLOOR)
	for area in walls:
		board.wall(Rect2(C.MAP_ORIGIN + area.position * ratio, area.size * ratio), true)
	tracks(replay, ratio)
	Text.write(board, tr("replay.title"), C.TITLE_POS, C.TITLE_SIZE, C.PAPER)
	var names := [tr("replay.player"), tr("replay.guard")]
	for i in names.size():
		var pos := C.KEY_POS + Vector2.RIGHT * C.KEY_SPAN * i
		var ink := C.PLAYER_TRACK if i == 0 else C.GUARD_TRACK
		board.line(board, [pos, pos + Vector2.RIGHT * C.KEY_WIDTH], ink, C.TRACE_WIDTH)
		var offset := Vector2(C.KEY_WIDTH + C.EVENT_RADIUS, -C.LABEL_SIZE / 2)
		Text.write(board, names[i], pos + offset, C.LABEL_SIZE, ink)
	var turn: Dictionary = replay.turns.get(captor, {})
	var found: Dictionary = replay.detections.get(captor, {})
	event_row(turn, true, ratio)
	if not found.is_empty():
		event_row(found, false, ratio)
	var middle := size.x / 2
	board.box(Rect2(C.MAP_ORIGIN.x, size.y / 2, size.x - C.MAP_ORIGIN.x * 2, C.EDGE), C.GRID)
	summary = tr("replay.no_turn")
	if found.is_empty():
		summary = tr("replay.tracking")
	elif not turn.is_empty():
		summary = tr("replay.early") % ((found.tick - turn.tick) * C.DT)
	score = tr("replay.score") % [replay.correct, replay.total]
	Text.write(board, summary, Vector2(middle, C.SUMMARY_Y), C.SUMMARY_SIZE, C.PAPER, true)
	Text.write(board, score, Vector2(middle, C.SCORE_Y), C.SCORE_SIZE, C.PLAYER_TRACK, true)
	var key := Vector2(middle, C.RESTART_Y)
	board.box(Rect2(key - C.KEY_BOX / 2, C.KEY_BOX), C.CYAN)
	Text.write(board, tr("replay.retry") % retry, key - Vector2.DOWN * C.LABEL_SIZE / 2, C.LABEL_SIZE, C.FRAME_INK, true, C.KEY_BOX.x - C.CELL)
	var back := tr("input.padpause") if device == C.PAD else tr("input.esc")
	Text.write(board, tr("replay.back") % back, key + Vector2.DOWN * C.KEY_BOX.y, C.BAR_TYPE, C.MUTED, true)
