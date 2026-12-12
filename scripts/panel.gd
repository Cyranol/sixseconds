extends "res://scripts/view.gd"

var actions: Array[String] = []
var areas: Array[Rect2] = []
var focus: int

func label(content: String, at: Vector2, h := C.BODY, ink := C.PAPER, centered := false, limit := INF) -> void:
	Text.write(self, content, at, h, ink, centered, limit)

func frame(page: String, selected: int, device: int, listening: bool) -> void:
	focus = selected
	box(Rect2(Vector2.ZERO, C.SCREEN), C.OVERLAY if page == "pause" else C.MENU_BG)
	if page != "pause":
		for x in range(0, int(C.SCREEN.x), int(C.CELL * 2)):
			box(Rect2(x, 0, C.THIN, C.SCREEN.y), C.MENU_GRID)
		for y in range(0, int(C.SCREEN.y), int(C.CELL * 2)):
			box(Rect2(0, y, C.SCREEN.x, C.THIN), C.MENU_GRID)
	var start := Vector2(C.MARGIN, C.HEAD_Y)
	box(Rect2(start, Vector2(C.TRACK_HEIGHT, C.SMALL)), C.ACCENT)
	label(tr("title.english"), start + Vector2.RIGHT * C.SMALL, C.SMALL, C.ACCENT)
	label(tr("title.code"), Vector2(C.SCREEN.x - C.MARGIN - C.HUD_PAUSE_PAD, C.HEAD_Y), C.SMALL, C.MUTED)
	box(Rect2(C.MARGIN, C.FOOT_Y - C.SMALL, C.SCREEN.x - C.MARGIN * 2, C.THIN), C.RULE)
	var hint := tr("menu.padhelp") if device == C.PAD else tr("menu.kbhelp")
	label(tr("menu.cancel") if listening else hint, Vector2(C.MARGIN, C.FOOT_Y), C.SMALL, C.MUTED)
	if page not in ["home", "result"]:
		var heading := C.PAUSE_ROW - Vector2.DOWN * C.NAV_STEP if page == "pause" else C.HEAD_POS
		label(tr("menu." + page), heading, C.TITLE_SIZE)

func row(action: String, caption: String, rect: Rect2, primary := false) -> void:
	var active := actions.size() == focus
	areas.append(rect)
	actions.append(action)
	box(rect, (C.ACCENT if primary else C.ROW_FOCUS) if active else C.ROW_BG)
	if active and not primary:
		box(Rect2(rect.position, Vector2(C.BEVEL, rect.size.y)), C.ACCENT)
	var ink := C.MENU_BG if active and primary else (C.ACCENT if active else C.PAPER)
	label(caption, Vector2(rect.position.x + C.CELL, rect.get_center().y - C.BODY / 2), C.BODY, ink)
	if primary and active:
		var pt := Vector2(rect.end.x - C.CELL, rect.get_center().y)
		line(self, [pt - Vector2.ONE * C.ARROW_SIZE, pt, pt + Vector2(-1, 1) * C.ARROW_SIZE], ink, C.EDGE)

func buttons(origin: Vector2, commands: Array) -> void:
	for i in commands.size():
		var pt := origin + Vector2.DOWN * C.NAV_STEP * i
		row(commands[i], tr("menu." + commands[i]), Rect2(pt, Vector2(C.NAV_WIDTH, C.NAV_HEIGHT)), true)

func contact(at: Vector2, direction: float, radius: float, ink: Color, fill: Color) -> void:
	var points := PackedVector2Array([at])
	for i in C.SEGMENTS + 1:
		var angle := direction + C.SCOPE_ARC * (float(i) / C.SEGMENTS * 2 - 1)
		points.append(at + Vector2.from_angle(angle) * radius)
	var fan := Polygon2D.new()
	fan.color = fill
	fan.polygon = points
	add_child(fan)
	line(self, points, ink, C.THIN, true)
	line(self, circle(C.RADIUS * C.POINTER), ink, C.EDGE, true).position = at
	line(self, circle(C.RADIUS / 2), ink, C.RADIUS, true).position = at

func dial(center: Vector2, radius: float) -> void:
	line(self, circle(radius), C.RADAR, C.EDGE, true).position = center
	for i in C.SCOPE_MARKS:
		var dir := Vector2.from_angle(TAU * i / C.SCOPE_MARKS)
		var major := i % C.SCOPE_MAJOR == 0
		var a := center + dir * (radius + C.FRAME)
		var b := a + dir * (C.SCOPE_TICK if major else C.BEVEL)
		line(self, [a, b], C.ACCENT if major else C.RULE, C.EDGE if major else C.THIN)

func scope() -> void:
	var center := C.SCOPE_CENTER
	label(tr("title.monitor"), C.SCOPE_LABEL, C.SMALL, C.MUTED)
	label(tr("title.time"), C.SCOPE_CLOCK, C.SMALL, C.PULSE)
	dial(center, C.SCOPE_RADIUS)
	for i in range(1, C.SCOPE_DIVS):
		line(self, circle(C.SCOPE_RADIUS * i / C.SCOPE_DIVS), C.RADAR, C.THIN, true).position = center
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		line(self, [center - axis * C.SCOPE_RADIUS, center + axis * C.SCOPE_RADIUS], C.RADAR, C.THIN)
	for wall in C.SCOPE_WALLS:
		box(Rect2(center + wall.position, wall.size), C.RULE)
	for i in range(1, C.SCOPE_TRAIL.size()):
		var a := center + Vector2(C.SCOPE_TRAIL[i - 1])
		var b := center + Vector2(C.SCOPE_TRAIL[i])
		while a.distance_to(b) > C.THIN:
			line(self, [a, a.move_toward(b, C.SCOPE_DASH / 2)], C.PAPER, C.EDGE)
			a = a.move_toward(b, C.SCOPE_DASH)
	contact(center + C.SCOPE_PAST, C.PAST_ANGLE, C.SCOPE_GHOST, C.PULSE, C.GHOST)
	contact(center + C.SCOPE_NOW, C.SCOPE_ANGLE, C.SCOPE_SWEEP, C.ACCENT, C.SWEEP)
	for i in 2:
		var pt := C.SCOPE_LEGEND + Vector2.RIGHT * C.SCOPE_KEY_STEP * i
		var ink := C.PULSE if i == 0 else C.ACCENT
		line(self, circle(C.RADIUS / 2), ink, C.EDGE, true).position = pt + Vector2.DOWN * C.SMALL / 2
		label(tr("title.past") if i == 0 else tr("title.live"), pt + Vector2.RIGHT * C.SMALL, C.SMALL, ink)

func home(progress) -> void:
	label(tr("title.name"), C.HOME_POS, C.HOME_TYPE)
	label(tr("title.solo"), C.SOLO_POS, C.TITLE_SIZE, C.ACCENT)
	label(tr("title.hint"), C.HOME_HINT, C.SMALL, C.MUTED)
	var saved := FileAccess.file_exists(C.SAVE)
	var items := ["continue" if saved else "start", "stages", "settings"]
	if not OS.has_feature("web"):
		items.append("exit")
	buttons(C.HOME_ROW, items)
	if saved:
		var info := tr("menu.floor") % [progress.stage, C.STAGES] + "    " + tr("menu.saved") % [progress.checkpoint, C.CHECKPOINTS]
		label(info, C.HOME_STATUS, C.SMALL, C.MUTED)
	scope()

func stages(maps: Array) -> void:
	var step := minf(C.LIST_STEP, (C.FOOT_Y - C.SMALL - C.NAV_HEIGHT - C.LIST_POS.y) / maps.size())
	for i in maps.size():
		var pt := C.LIST_POS + Vector2.DOWN * step * i
		row("level", tr("menu.level") % [i + C.FIRST_STAGE, tr(maps[i].name)], Rect2(pt, Vector2(C.LIST_WIDTH, minf(step - C.BEVEL, C.LIST_HEIGHT))))
	buttons(C.LIST_POS + Vector2.DOWN * step * maps.size(), ["back"])
	var data: Dictionary = maps[mini(focus, maps.size() - 1)]
	box(C.PREVIEW, C.ROW_BG)
	var base := C.PREVIEW.position + C.PREVIEW_PAD
	label(tr(data.name), C.PREVIEW.position + Vector2.ONE * C.CELL, C.BODY, C.ACCENT)
	box(Rect2(base, C.SCREEN * C.PREVIEW_SCALE), C.MENU_BG)
	for w in data.walls:
		var rect := Nav.area(w)
		box(Rect2(base + rect.position * C.PREVIEW_SCALE, rect.size * C.PREVIEW_SCALE), C.PLAN_WALL)
	for p in [data.spawn, data.goal]:
		var at := base + Nav.center(Vector2i(p.x, p.y)) * C.PREVIEW_SCALE
		line(self, circle(C.BEVEL), C.ACCENT if p == data.spawn else C.PULSE, C.BEVEL, true).position = at
	label(tr("menu.info") % (data.delay_ms / C.MS_PER_SECOND), C.PREVIEW_STATS, C.BODY, C.PULSE)
	label(tr("menu.count") % data.guards.size(), C.PREVIEW_STATS + Vector2.RIGHT * C.BIND_GAP, C.BODY)

func options(settings) -> void:
	for action in C.OPTION_ROWS:
		var pt := C.SETTINGS_POS + Vector2.DOWN * actions.size() * C.SETTINGS_STEP
		row(action, tr("menu." + action), Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.SETTINGS_HEIGHT)))
		var y := pt.y + C.SETTINGS_HEIGHT / 2
		if action == "assist":
			label(tr("menu.on") if settings.assist else tr("menu.off"), Vector2(C.VALUE_X, y - C.BODY / 2), C.BODY, C.ACCENT if settings.assist else C.MUTED, true)
		elif action == "vision_mode":
			var mode := tr("menu.flashlight") if settings.effective_vision() == C.FLASHLIGHT else tr("menu.occlusion")
			label(mode, Vector2(C.VALUE_X, y - C.BODY / 2), C.BODY, C.MUTED if settings.vision_locked() else C.ACCENT, true)
		elif action in ["volume", "opacity"]:
			var value: int = settings.get(action)
			var low := C.MIN_OPACITY if action == "opacity" else 0
			var span := C.TRACK_WIDTH * (value - low) / (C.PERCENT - low)
			var bar := Vector2(C.TRACK_X, y - C.TRACK_HEIGHT / 2)
			box(Rect2(bar, Vector2(C.TRACK_WIDTH, C.TRACK_HEIGHT)), C.RULE)
			box(Rect2(bar, Vector2(span, C.TRACK_HEIGHT)), C.ACCENT)
			box(Rect2(C.TRACK_X + span - C.BEVEL, y - C.RADIUS, C.FRAME, C.RADIUS * 2), C.PAPER)
			label(tr("menu.value") % value, Vector2(C.VALUE_X, y - C.BODY / 2), C.BODY, C.PAPER, true)
	label(tr("menu.help"), C.HELP_POS, C.SMALL, C.MUTED)

func bindings(settings, slot: int, listening: bool) -> void:
	for side in [C.KEYBOARD, C.PAD]:
		var pt := Vector2(C.BIND_FIRST + C.BIND_GAP * side, C.BIND_HEAD)
		label(tr("menu.keys") if side == C.KEYBOARD else tr("menu.pad"), pt, C.SMALL, C.MUTED, true)
	for action in settings.bindings:
		var pt := C.BIND_POS + Vector2.DOWN * actions.size() * C.BIND_STEP
		var active := focus == actions.size()
		row(action, tr("input." + action), Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.BIND_HEIGHT)))
		for side in [C.KEYBOARD, C.PAD]:
			var x: float = C.BIND_FIRST + C.BIND_GAP * side
			var selected: bool = active and side == slot
			if selected:
				box(Rect2(x - C.BIND_WIDTH / 2, pt.y, C.BIND_WIDTH, C.BIND_HEIGHT), C.PULSE if listening else C.ACCENT)
			var caption: String = tr("menu.listen") if selected and listening else settings.label(action, side)
			label(caption, Vector2(x, pt.y + (C.BIND_HEIGHT - C.BAR_TYPE) / 2), C.BAR_TYPE, C.MENU_BG if selected else C.PAPER, true, C.BIND_WIDTH - C.CELL)
	for command in ["reset", "back"]:
		var pt := C.BIND_POS + Vector2.DOWN * actions.size() * C.BIND_STEP
		row(command, tr("menu." + command), Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.BIND_HEIGHT)))
	label(tr("menu.swap"), Vector2(C.BIND_POS.x, C.BIND_FOOT), C.SMALL, C.MUTED)

func result(stage: int, replay, stage_name: String) -> void:
	label(tr("menu.complete") if stage == C.STAGES else tr("menu.cleared"), C.HEAD_POS, C.TITLE_SIZE)
	label(tr("menu.level") % [stage, stage_name], Vector2(C.RANK_CENTER.x, C.HEAD_POS.y), C.BODY, C.ACCENT, true)
	label(tr("score.accuracy"), C.RESULT_TITLE, C.BODY, C.MUTED)
	var value := tr("score.percent") % replay.accuracy() if replay.total else tr("score.empty")
	label(value, C.RESULT_TITLE + Vector2.RIGHT * C.CLOCK_PAD, C.TITLE_SIZE, C.ACCENT)
	label(tr("score.ratio") % [replay.correct, replay.total], C.RESULT_DETAIL, C.BODY)
	var seconds: int = replay.ticks / C.HZ
	var tenth: int = replay.ticks * C.TENTHS / C.HZ % C.TENTHS
	var clock_text := tr("score.duration") % [seconds / C.SECONDS_PER_MINUTE, seconds % C.SECONDS_PER_MINUTE, tenth]
	label(tr("score.time") + "    " + clock_text, C.RESULT_TIME, C.SUBTITLE, C.PULSE)
	dial(C.RANK_CENTER, C.RANK_RADIUS)
	label(tr("score.rank"), C.RANK_CENTER - Vector2.DOWN * C.RANK_LABEL, C.BODY, C.MUTED, true)
	label(tr(replay.rank_key()), C.RANK_CENTER - Vector2.DOWN * C.RANK_TYPE / 2, C.RANK_TYPE, C.PULSE, true)
	buttons(C.RESULT_ROW, ["home", "again"] if stage == C.STAGES else ["next", "again", "home"])
