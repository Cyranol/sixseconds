extends "res://scripts/view.gd"

const Skyline := preload("res://scripts/skyline.gd")
var actions: Array[String] = []
var areas: Array[Rect2] = []
var focus: int

func label(content: String, at: Vector2, h := C.BODY, ink := C.PAPER, centered := false, limit := INF) -> void:
	Text.write(self, content, at, h, ink, centered, limit)

func frame(page: String, selected: int, device: int, listening: bool) -> void:
	focus = selected
	if page == "pause":
		box(Rect2(Vector2.ZERO, C.SCREEN), C.OVERLAY)
		box(Rect2(0,0,C.SCREEN.x,C.HEAD_POS.y-C.SMALL),C.SKY_SHADE)
		box(Rect2(0,C.FOOT_Y-C.SMALL,C.SCREEN.x,C.SCREEN.y-C.FOOT_Y+C.SMALL),C.SKY_SHADE)
		plate(C.PAUSE_BOX, C.TILE, C.RULE)
		corners(C.PAUSE_BOX.grow(C.BEVEL), C.PULSE)
	else:
		add_child(Skyline.new(page == "home"))
		if page != "home":
			box(Rect2(Vector2.ZERO,C.SCREEN), C.VEIL)
	var start := C.LOGO_POS
	for i in C.BRAND_BARS:
		var p := start + Vector2.RIGHT * C.BRAND_STEP * i
		line(self, [p + Vector2.DOWN*C.SMALL, p + Vector2.RIGHT*C.BRAND_STEP], C.PULSE if i == 0 else C.PAPER, C.BEVEL)
	label(tr("title.english"), start + Vector2.RIGHT*C.BUTTON_INSET, C.SMALL, C.PAPER)
	var code := tr("title.code")
	var right := C.SCREEN.x-C.MARGIN
	label(code, Vector2(right-Text.width(code,C.SMALL),C.HEAD_Y), C.SMALL, C.SOFT_INK)
	box(Rect2(C.MARGIN,C.FOOT_Y-C.SMALL,right-C.MARGIN,C.THIN), C.RULE)
	box(Rect2(C.MARGIN,C.FOOT_Y-C.SMALL,C.CELL*2,C.EDGE), C.PULSE)
	var hint := tr("menu.padhelp") if device == C.PAD else tr("menu.kbhelp")
	label(tr("menu.cancel") if listening else hint, Vector2(C.MARGIN, C.FOOT_Y), C.SMALL, C.SOFT_INK)
	if page == "pause":
		label(tr("menu.pause"), Vector2(C.SCREEN.x/2,C.PAUSE_ROW.y-C.NAV_STEP-C.BEVEL), C.SUBTITLE, C.PAPER,true)
	elif page not in ["home", "result"]:
		var heading := C.HEAD_POS
		if page in ["settings", "bind"]:
			heading.x = C.SETTINGS_POS.x
		Text.write(self, tr("menu." + page), heading, C.TITLE_SIZE, C.PAPER, false, INF, C.HEAD_PEN)

func icon(action: String, at: Vector2, ink: Color) -> void:
	var mark := Node2D.new()
	add_child(mark)
	mark.position = at
	var r := C.ICON_SIZE
	var pen := C.BUTTON_ICON_WIDTH
	match action:
		"stages":
			for i in [-1,0,1]:
				line(mark,[Vector2(-r,i*r/2), Vector2(0,r/2+i*r/2), Vector2(r,i*r/2)],ink,pen)
			line(mark,[Vector2(-r,-r/2), Vector2.UP*r, Vector2(r,-r/2)],ink,pen)
		"settings":
			line(mark,circle(r-C.EDGE),ink,pen,true)
			line(mark,circle(C.EDGE),ink,pen,true)
			for i in C.BRAND_BARS:
				var axis := Vector2.from_angle(TAU*i/C.BRAND_BARS)
				line(mark,[axis*(r-C.EDGE),axis*(r+C.THIN)],ink,C.BEVEL)
		"exit":
			var arc := circle(r-C.THIN).slice(C.SEGMENTS/8,-C.SEGMENTS/8+1)
			line(mark,arc,ink,pen).rotation = -PI/2
			line(mark,[Vector2.UP*(r+C.EDGE),Vector2.ZERO],ink,pen)
		"home":
			line(mark,[Vector2(-r,0),Vector2(0,-r),Vector2(r,0)],ink,pen)
			line(mark,[Vector2(-r+C.EDGE,0),Vector2(-r+C.EDGE,r),Vector2(r-C.EDGE,r),Vector2(r-C.EDGE,0)],ink,pen)
		"again","back":
			line(mark,[Vector2(-r,0),Vector2(r,0),Vector2(r,r),Vector2(0,r)],ink,pen)
			line(mark,[Vector2(-r/2,-r/2),Vector2(-r,0),Vector2(-r/2,r/2)],ink,pen)
		_:
			line(mark,[Vector2(-C.FRAME,-r),Vector2(r,0),Vector2(-C.FRAME,r)],ink,pen,true)

func row(action: String, caption: String, rect: Rect2, primary := false) -> void:
	var active := actions.size() == focus
	areas.append(rect)
	actions.append(action)
	var ink := C.MENU_BG if active and primary else (C.ACCENT if active else C.PAPER)
	var fill := (C.PULSE if primary else C.ROW_FOCUS) if active else C.ROW_BG
	var rim := (C.SUN_HIGH if primary else C.ACCENT) if active else C.KEYLINE
	var start := rect.position
	var y := rect.get_center().y
	if primary:
		plate(rect,fill,rim)
		icon(action,Vector2(start.x+C.SUBTITLE,y),ink if active else C.SOFT_INK)
		if active:
			var pt := Vector2(rect.end.x-C.SUBTITLE,y)
			line(self,[pt - Vector2.ONE*C.ARROW_SIZE,pt,pt + Vector2(-1,1)*C.ARROW_SIZE],ink,C.EDGE)
			for i in C.BRAND_BARS:
				var p := pt - Vector2.RIGHT * (C.CELL + i*C.BRAND_STEP)
				line(self,[p+Vector2(-C.BEVEL,C.ICON_SIZE),p+Vector2(C.BEVEL,-C.ICON_SIZE)],Color(ink,C.HALO_ALPHA),C.EDGE)
	else:
		box(rect,fill)
		box(Rect2(start,Vector2(rect.size.x,C.THIN)),rim)
		if active:
			box(Rect2(start,Vector2(C.BEVEL,rect.size.y)),C.ACCENT)
	var offset := C.BUTTON_INSET if primary else C.CELL
	label(caption,Vector2(start.x+offset,y-C.BODY/2),C.BODY,ink)

func buttons(origin: Vector2, commands: Array) -> void:
	for i in commands.size():
		var pt := origin + Vector2.DOWN * C.NAV_STEP * i
		row(commands[i], tr("menu." + commands[i]), Rect2(pt, Vector2(C.NAV_WIDTH, C.NAV_HEIGHT)), true)

func dial(center: Vector2, radius: float, fraction: float) -> void:
	glow(self,center,radius,Color(C.SKY_MIDDLE,C.WASH_ALPHA))
	line(self,circle(radius,C.DISC_SEGMENTS),C.RADAR,C.DIAL_WIDTH,true).position=center
	if fraction > 0:
		var arc := PackedVector2Array()
		for i in C.DISC_SEGMENTS+1:
			arc.append(center+Vector2.UP.rotated(TAU*fraction*i/C.DISC_SEGMENTS)*radius)
		line(self,arc,C.PULSE,C.DIAL_WIDTH)
	for i in C.DIAL_MARKS:
		var dir := Vector2.UP.rotated(TAU*i/C.DIAL_MARKS)
		var major := i % C.DIAL_MAJOR == 0
		var a := center+dir*(radius-C.DIAL_GAP)
		var b := a-dir*(C.DIAL_TICK if major else C.BEVEL)
		line(self,[a,b],C.SOFT_INK if major else C.RULE,C.EDGE if major else C.THIN)

func home(progress) -> void:
	var title := Text.write(self,tr("title.name"),C.HOME_POS,C.HOME_TYPE,C.PAPER,false,INF,C.TITLE_PEN)
	title.skew = C.TITLE_SHEAR
	var solo := tr("title.solo")
	label(solo,C.SOLO_POS,C.SUBTITLE,C.PULSE)
	var rule_x := C.SOLO_POS.x+Text.width(solo,C.SUBTITLE)+C.SMALL
	box(Rect2(rule_x,C.SOLO_POS.y+C.SUBTITLE/2,C.NAV_WIDTH+C.MARGIN-rule_x,C.THIN),C.RULE)
	label(tr("title.hint"), C.HOME_HINT, C.HINT_TYPE, C.SOFT_INK)
	var saved := FileAccess.file_exists(C.SAVE)
	var items := ["continue" if saved else "start", "stages", "settings"]
	if not OS.has_feature("web"):
		items.append("exit")
	buttons(C.HOME_ROW, items)
	if saved:
		var info := tr("menu.floor") % [progress.stage, C.STAGES] + "    " + tr("menu.saved") % [progress.checkpoint, C.CHECKPOINTS]
		label(info, C.HOME_STATUS, C.SMALL, C.MUTED)

func stages(maps: Array, archives: Array) -> void:
	var step := minf(C.LIST_STEP, (C.FOOT_Y - C.SMALL - C.NAV_HEIGHT - C.LIST_POS.y) / maps.size())
	for i in maps.size():
		var pt := C.LIST_POS + Vector2.DOWN * step * i
		var cell := Rect2(pt, Vector2(C.LIST_WIDTH, minf(step - C.BEVEL, C.LIST_HEIGHT)))
		row("level", tr("menu.level") % [i + C.FIRST_STAGE, tr(maps[i].name)], cell)
		if i + C.FIRST_STAGE in archives:
			archive_icon(Vector2(cell.end.x - C.CELL * 2, cell.get_center().y))
		var notch := Vector2(cell.end.x-C.CELL, cell.get_center().y)
		if focus == i:
			line(self,[notch-Vector2.ONE*C.BEVEL,notch,notch+Vector2(-1,1)*C.BEVEL],C.ACCENT,C.EDGE)
		else:
			box(Rect2(notch-Vector2.RIGHT*C.FRAME,Vector2(C.FRAME,C.THIN)),C.RULE)
	buttons(C.LIST_POS + Vector2.DOWN * step * maps.size(), ["back"])
	var data: Dictionary = maps[mini(focus, maps.size() - 1)]
	plate(C.PREVIEW,C.TILE,C.RULE)
	var base := C.PREVIEW.position + C.PREVIEW_PAD
	label(tr(data.name), C.PREVIEW.position + Vector2.ONE * C.CELL, C.BODY, C.ACCENT)
	var map := Rect2(base, C.SCREEN * C.PREVIEW_SCALE)
	box(map,C.PANEL)
	glow(self,map.get_center(),map.size.y/2,C.FLOOR_GLOW)
	corners(map.grow(C.BEVEL),C.ACCENT)
	for w in data.walls:
		var rect := Nav.area(w)
		plan_wall(Rect2(base + rect.position * C.PREVIEW_SCALE, rect.size * C.PREVIEW_SCALE))
	for p in [data.spawn, data.goal]:
		var at := base + Nav.center(Vector2i(p.x, p.y)) * C.PREVIEW_SCALE
		var ink := C.ACCENT if p == data.spawn else C.PULSE
		glow(self,at,C.CELL,Color(ink,C.WASH_ALPHA))
		line(self,circle(C.FRAME),ink,C.THIN,true).position = at
		line(self,circle(C.BEVEL/2),ink,C.BEVEL,true).position = at
	label(tr("menu.info") % (data.delay_ms / C.MS_PER_SECOND), C.PREVIEW_STATS, C.BODY, C.PULSE)
	label(tr("menu.count") % data.guards.size(), C.PREVIEW_STATS + Vector2.RIGHT * C.BIND_GAP, C.BODY)

func options(settings) -> void:
	for action in C.OPTION_ROWS:
		var pt := C.SETTINGS_POS + Vector2.DOWN * actions.size() * C.SETTINGS_STEP
		row(action, tr("menu." + action), Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.SETTINGS_HEIGHT)))
		var y := pt.y + C.SETTINGS_HEIGHT / 2
		if action == "assist":
			var track := Rect2(C.TRACK_X+C.TRACK_WIDTH-C.SWITCH_SIZE.x,y-C.SWITCH_SIZE.y/2,C.SWITCH_SIZE.x,C.SWITCH_SIZE.y)
			box(track,C.RULE if settings.assist else C.FRAME_INK)
			var left := track.position + Vector2.ONE*C.EDGE
			var right := track.end - C.SWITCH_KNOB - Vector2.ONE*C.EDGE
			box(Rect2(right if settings.assist else left,C.SWITCH_KNOB),C.ACCENT if settings.assist else C.MUTED)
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
			var steps := (C.PERCENT - low) / C.SLIDER_STEP
			for i in range(1, steps):
				var p := bar + Vector2.RIGHT * i * C.TRACK_WIDTH / steps
				box(Rect2(p, Vector2(C.STRIP_GAP, C.TRACK_HEIGHT)), C.MENU_BG)
			box(Rect2(C.TRACK_X + span - C.BEVEL, y - C.RADIUS, C.FRAME, C.RADIUS * 2), C.PAPER)
			label(tr("menu.value") % value, Vector2(C.VALUE_X, y - C.BODY / 2), C.BODY, C.PAPER, true)
		else:
			var tip := Vector2(C.VALUE_X,y)
			var d := C.ARROW_SIZE if action == "bind" else -C.ARROW_SIZE
			line(self, [tip-Vector2(d,C.ARROW_SIZE),tip,tip+Vector2(-d,C.ARROW_SIZE)],C.SOFT_INK,C.EDGE)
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
			var key := Rect2(x - C.BIND_WIDTH / 2, pt.y, C.BIND_WIDTH, C.BIND_HEIGHT).grow(-C.BEVEL)
			box(key, (C.PULSE if listening else C.ACCENT) if selected else C.KEYCAP)
			var caption: String = tr("menu.listen") if selected and listening else settings.label(action, side)
			label(caption, Vector2(x, pt.y + (C.BIND_HEIGHT - C.BAR_TYPE) / 2), C.BAR_TYPE, C.MENU_BG if selected else C.PAPER, true, C.BIND_WIDTH - C.CELL)
	for command in ["reset", "back"]:
		var pt := C.BIND_POS + Vector2.DOWN * actions.size() * C.BIND_STEP
		row(command, tr("menu." + command), Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.BIND_HEIGHT)))
	label(tr("menu.swap"), Vector2(C.BIND_POS.x, C.BIND_FOOT), C.SMALL, C.MUTED)

func result(stage: int, replay, stage_name: String, collected: int) -> void:
	label(tr("score.archive") % [collected, C.STAGES], C.ARCHIVE_TOTAL, C.BODY, C.ARCHIVE_INK, true)
	Text.write(self,tr("menu.complete") if stage == C.STAGES else tr("menu.cleared"),C.HEAD_POS,C.TITLE_SIZE,C.PAPER,false,INF,C.HEAD_PEN)
	label(tr("menu.level") % [stage, stage_name], Vector2(C.RANK_CENTER.x, C.HEAD_POS.y), C.BODY, C.ACCENT, true)
	label(tr("score.accuracy"), C.RESULT_TITLE, C.BODY, C.MUTED)
	for pos in [C.RESULT_DETAIL,C.RESULT_TIME]:
		box(Rect2(pos-Vector2.DOWN*C.BODY,Vector2(C.LIST_WIDTH,C.THIN)),C.RULE)
	var value := tr("score.percent") % replay.accuracy() if replay.total else tr("score.empty")
	label(value, C.RESULT_TITLE + Vector2.RIGHT * C.CLOCK_PAD, C.TITLE_SIZE, C.ACCENT)
	label(tr("score.ratio") % [replay.correct, replay.total], C.RESULT_DETAIL, C.BODY)
	var seconds: int = replay.ticks / C.HZ
	var tenth: int = replay.ticks * C.TENTHS / C.HZ % C.TENTHS
	var clock_text := tr("score.duration") % [seconds / C.SECONDS_PER_MINUTE, seconds % C.SECONDS_PER_MINUTE, tenth]
	label(tr("score.time") + "    " + clock_text, C.RESULT_TIME, C.SUBTITLE, C.PULSE)
	label(tr("score.total") % [replay.score(), replay.sightings], C.RESULT_SCORE, C.BODY, C.ACCENT)
	dial(C.RANK_CENTER, C.RANK_RADIUS, float(replay.score()) / C.PERCENT)
	label(tr("score.rank"), C.RANK_CENTER - Vector2.DOWN * C.RANK_LABEL, C.BODY, C.MUTED, true)
	label(tr(replay.rank_key()), C.RANK_CENTER - Vector2.DOWN * C.RANK_TYPE / 2, C.RANK_TYPE, C.PULSE, true)
	buttons(C.RESULT_ROW, ["home", "again"] if stage == C.STAGES else ["next", "again", "home"])
