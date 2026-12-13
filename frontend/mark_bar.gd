extends "res://frontend/view.gd"

signal changed

var tablet: Node2D
var key: String
var allow_undo: bool
var hot := -1
var holding := false
var elapsed := 0.0
var progress: ColorRect

func configure(map, settings, device: int, assist: bool) -> void:
	tablet = map
	key = settings.label("pin", device)
	allow_undo = device == C.KEYBOARD
	for pair in settings.bindings.values():
		if pair[C.KEYBOARD] == -MOUSE_BUTTON_RIGHT:
			allow_undo = false
	position = tablet.position - Vector2.DOWN * (C.PIN_BAR_HEIGHT + C.BEVEL)
	if assist:
		position.y -= C.ASSIST_BADGE.y
	cancel_hold()
	redraw_bar()

func redraw_bar() -> void:
	for child in get_children():
		child.free()
	var width := C.SCREEN.x * C.TABLET_SCALE
	var count: int = tablet.marks.size()
	var full := count == C.MAX_MARKS
	var tint := C.PULSE if full else C.PIN_INK
	var y := (C.PIN_BAR_HEIGHT - C.SMALL) / 2
	plate(Rect2(0, 0, width, C.PIN_BAR_HEIGHT), C.FRAME_INK, C.KEYCAP)
	box(Rect2(0, 0, C.PIN_COUNT_WIDTH, C.PIN_BAR_HEIGHT), tint)
	var caption := tr("pin.full" if full else "pin.count") % [count, C.MAX_MARKS]
	Text.write(self, caption, Vector2(C.PIN_COUNT_WIDTH / 2, y), C.SMALL, C.FRAME_INK, true)
	var x := C.PIN_COUNT_WIDTH + C.BAR_EDGE
	var hint := tr("pin.toggle" if count else "pin.place")
	if hot >= 0:
		hint = tr("pin.cancel") % C.PIN_NAMES[hot]
	elif full:
		hint = tr("pin.remove")
	var action := key + " " + hint
	var label := Text.write(self, action, Vector2(x, y), C.BAR_TYPE, C.PULSE if hot >= 0 else C.PAPER, false, C.PIN_ACTION_WIDTH - C.BAR_EDGE)
	keycaps(label, action, [key])
	if allow_undo:
		x += C.PIN_ACTION_WIDTH
		var right := tr("input.right_click")
		var undo := right + " " + tr("pin.undo")
		var row := Text.write(self, undo, Vector2(x, y), C.BAR_TYPE, C.PAPER if count else C.MUTED)
		keycaps(row, undo, [right])
		x += Text.width(undo, C.BAR_TYPE) + C.BAR_EDGE * 2
		Text.write(self, tr("pin.clear") % C.PIN_CLEAR_SECONDS, Vector2(x, y), C.SMALL, C.MUTED, false, width - x - C.BAR_EDGE)
	progress = box(Rect2(0, C.PIN_BAR_HEIGHT, width * elapsed / C.PIN_CLEAR_SECONDS, C.BEVEL), C.PULSE)

func cancel_hold() -> void:
	holding = false
	elapsed = 0.0
	if progress:
		progress.size.x = 0.0

func advance(delta: float) -> void:
	if not holding:
		return
	elapsed += delta
	progress.size.x = C.SCREEN.x * C.TABLET_SCALE * elapsed / C.PIN_CLEAR_SECONDS
	if elapsed >= C.PIN_CLEAR_SECONDS:
		commit({}, -1)

func hover(point: Vector2) -> void:
	var inside := Rect2(Vector2.ZERO, C.SCREEN).has_point(point)
	if not inside:
		cancel_hold()
	var next: int = tablet.mark_at(point) if inside else -1
	if next != hot:
		hot = next
		tablet.show_marks(tablet.marks, hot)
		redraw_bar()

func handle(event: InputEvent, point: Vector2) -> void:
	hover(point)
	if not Rect2(Vector2.ZERO, C.SCREEN).has_point(point) or event is InputEventMouseMotion:
		return
	var pins: Dictionary[int, Vector2] = tablet.marks.duplicate()
	if event.is_action_pressed("pin"):
		cancel_hold()
		if hot >= 0:
			pins.erase(hot)
			commit(pins, -1)
			return
		for slot in C.MAX_MARKS:
			if not pins.has(slot):
				pins[slot] = point
				commit(pins, slot)
				return
	elif allow_undo and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			holding = not pins.is_empty()
		elif holding:
			var last: int = pins.keys().back()
			pins.erase(last)
			commit(pins, -1 if last == hot else hot)

func commit(points: Dictionary[int, Vector2], selection: int) -> void:
	cancel_hold()
	hot = selection
	tablet.show_marks(points, hot)
	redraw_bar()
	changed.emit()
