extends "res://frontend/view.gd"

const Skyline := preload("res://frontend/skyline.gd")
const Postcard := preload("res://frontend/postcard.gd")
const Incident := preload("res://frontend/incident.gd")
var incident: Incident
var actions: Array[String] = []
var areas: Array[Rect2] = []
var load_spots: Dictionary[int, Vector2] = {}
var focus: int
var scenery: Node2D
var cover: bool
var touch := false

func label(content: String, at: Vector2, h := C.BODY, ink := C.PAPER, centered := false, limit := INF) -> void:
	Text.write(self, content, at, h, ink, centered, limit)

func pause_backdrop() -> void:
	var area := Rect2(-get_viewport().global_canvas_transform.origin, get_viewport_rect().size)
	draw_rect(area, C.OVERLAY)
	draw_rect(Rect2(area.position, Vector2(area.size.x, C.HEAD_POS.y - C.SMALL - area.position.y)), C.SKY_SHADE)
	var y := C.FOOT_Y - C.SMALL
	draw_rect(Rect2(area.position.x, y, area.size.x, area.end.y - y), C.SKY_SHADE)

func frame(page: String, selected: int, device: int, listening: bool, previous: Node) -> void:
	touch = device == C.TOUCH
	focus = selected
	cover = page == "home"
	if page == "pause":
		draw.connect(pause_backdrop)
		get_viewport().size_changed.connect(queue_redraw)
		plate(C.PAUSE_BOX, C.TILE, C.RULE)
		corners(C.PAUSE_BOX.grow(C.BEVEL), C.PULSE)
	elif previous and previous.scenery and previous.cover == cover:
		scenery = previous.scenery
		scenery.reparent(self, false)
	else:
		scenery = Node2D.new()
		add_child(scenery)
		var backdrop := Backdrop.new()
		scenery.add_child(backdrop)
		var sky := Skyline.new(cover)
		backdrop.artwork.add_child(sky)
		if cover:
			# 时针和围巾逐帧动画，留在缓存外。
			sky.hand.reparent(scenery, false)
			sky.scarf.reparent(scenery, false)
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
	if touch:
		hint = tr("touch.help")
	label(tr("menu.cancel") if listening else hint, Vector2(C.MARGIN, C.FOOT_Y), C.SMALL, C.SOFT_INK)
	if page == "pause":
		label(tr("menu.pause"), Vector2(C.PAUSE_BOX.get_center().x,C.PAUSE_ROW.y-C.NAV_STEP-C.BEVEL), C.SUBTITLE, C.PAPER,true)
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
		"forecast":
			line(mark,circle(r),ink,pen,true)
			line(mark,[Vector2.UP*r,Vector2.ZERO,Vector2(r/2,r/2)],ink,pen)
		"hell":
			for j in [-1,0,1]:
				var offset: Vector2 = Vector2.RIGHT * j * C.BEVEL
				line(mark,[offset + Vector2(-C.BEVEL,r),offset + Vector2(C.BEVEL,-r)],ink,pen)
		"journal", "guide":
			line(mark, [Vector2(-r,r),Vector2(-r,0),Vector2(0,0),Vector2(0,r),Vector2(0,-r),Vector2(r,-r),Vector2(r,r)],ink,pen)
			line(mark,[Vector2(-r,r),Vector2(r,r)],ink,pen)
		"saves":
			line(mark,[Vector2(-r,-r), Vector2(r,-r), Vector2(r,r), Vector2(0,r/2), Vector2(-r,r)],ink,pen,true)
			line(mark,[Vector2(-r/2,-r/2),Vector2(r/2,-r/2)],ink,pen)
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

func row(action: String, caption: String, rect: Rect2, primary := false, locked := false) -> void:
	var active := actions.size() == focus
	var level := action in ["level", "restore"]
	var accent: Color = C.ROOMS[actions.size()+C.FIRST_STAGE].accent if level else C.ACCENT
	areas.append(rect)
	actions.append(action)
	var ink := C.MENU_BG if active and primary else (accent if active else C.PAPER)
	var fill := (C.PULSE if primary else C.ROW_FOCUS) if active else C.ROW_BG
	if locked:
		fill = C.ROW_BG if active else C.LOCK_BG
		ink = C.PAPER if active else C.LOCK_INK
		accent = C.PULSE if active else C.LOCK_INK
	elif level and active:
		fill = C.ROW_BG.lerp(accent, C.ROOM_FOCUS)
	var rim := (C.SUN_HIGH if primary else accent) if active else C.KEYLINE
	var start := rect.position
	var y := rect.get_center().y
	if action == "back":
		action_plate(rect, fill, rim)
		icon(action, Vector2(rect.end.x - C.SUBTITLE, y), ink if active else C.SOFT_INK)
	elif primary:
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
			box(Rect2(start,Vector2(C.BEVEL,rect.size.y)),accent)
	var offset := C.BUTTON_INSET if primary and action != "back" else C.CELL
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

func home(progress, stage_name: String) -> void:
	var title := Text.write(self,tr("title.name"),C.HOME_POS,C.HOME_TYPE,C.PAPER,false,INF,C.TITLE_PEN)
	title.skew = C.TITLE_SHEAR
	var solo := tr("title.solo")
	label(solo,C.SOLO_POS,C.SUBTITLE,C.PULSE)
	var rule_x := C.SOLO_POS.x+Text.width(solo,C.SUBTITLE)+C.SMALL
	box(Rect2(rule_x,C.SOLO_POS.y+C.SUBTITLE/2,C.NAV_WIDTH+C.MARGIN-rule_x,C.THIN),C.RULE)
	label(tr("title.hint"), C.HOME_HINT, C.HINT_TYPE, C.SOFT_INK)
	var saved: bool = progress.has_slot(progress.stage, progress.checkpoint)
	var items := ["continue" if saved else "start", "forecast", "saves", "stages", "journal", "settings"]
	if not OS.has_feature("web"):
		items.append("exit")
	for i in items.size():
		var pt := C.HOME_ROW + Vector2.DOWN * C.HOME_STEP * i
		row(items[i], tr("menu." + items[i]), Rect2(pt, Vector2(C.NAV_WIDTH, C.HOME_HEIGHT)), true)
		if items[i] == "forecast":
			label(tr("menu.daily"), pt + Vector2(C.NAV_WIDTH-C.BUTTON_INSET*2,(C.HOME_HEIGHT-C.SMALL)/2), C.SMALL, C.FRAME_INK if i == focus else C.ACCENT,true)
	var slot := C.HELL_HOME
	actions.append("hell")
	areas.append(slot)
	var live := focus == actions.size()-1
	var ink := C.MENU_BG if live else C.HELL_ALERT
	plate(slot,C.HELL_ALERT if live else C.HELL_BG,C.HELL_ALERT)
	icon("hell", slot.position + Vector2(C.SUBTITLE, slot.size.y/2), ink)
	label(tr("menu.hell"),slot.position + Vector2(C.BUTTON_INSET,(slot.size.y-C.BODY)/2),C.BODY,ink)
	label(tr("hell.short"),slot.position + Vector2(C.STAGE_PAD,(slot.size.y-C.SMALL)/2),C.SMALL,ink,false,slot.size.x-C.STAGE_PAD-C.CENTER.x)
	if not progress.save_error.is_empty():
		label(tr(progress.save_error), C.HOME_STATUS, C.SMALL, C.ENEMY)
	elif saved:
		var info := tr("menu.level") % [progress.stage, stage_name] + "   /   " + point_name(progress.checkpoint)
		label(info, C.HOME_STATUS, C.SMALL, C.ACCENT)
	else:
		label(tr("menu.empty"), C.HOME_STATUS, C.SMALL, C.MUTED)

func point_name(point: int) -> String:
	return tr("menu.spawn") if point == 0 else tr("menu.point") % point

func slot_rect(cell: Rect2, point: int) -> Rect2:
	var x := cell.end.x - C.SLOT_INSET - C.SLOT_WIDTH - (C.CHECKPOINTS - point) * (C.SLOT_WIDTH + C.SLOT_GAP)
	return Rect2(x, cell.position.y + C.SLOT_INSET, C.SLOT_WIDTH, cell.size.y - C.SLOT_INSET * 2)

func saved_points(cell: Rect2, number: int, progress, selected: int) -> void:
	for p in C.CHECKPOINTS + 1:
		var area := slot_rect(cell, p)
		var exists: bool = progress.has_slot(number, p)
		var ink := C.ACCENT if exists else C.LOCK_INK
		var active := p == selected
		if exists:
			action_plate(area, ink if active else C.FRAME_INK, ink)
		else:
			plate(area, C.FRAME_INK, ink if active else C.RULE, C.BEVEL)
		var caption := tr("menu.spawn") if p == 0 else str(p)
		label(caption, area.get_center() - Vector2.DOWN * C.SMALL / 2, C.SMALL, C.FRAME_INK if active and exists else ink, true)
		if exists and number == progress.stage and p == progress.checkpoint:
			box(Rect2(area.position.x, area.end.y + C.EDGE, area.size.x, C.EDGE), C.PULSE)

func lock(at: Vector2, ink: Color) -> void:
	var r := C.LOCK_SIZE
	var arc := line(self, circle(r - C.EDGE).slice(C.SEGMENTS / 2), ink, C.EDGE)
	arc.position = at - Vector2.DOWN * C.BEVEL
	box(Rect2(at - Vector2(r, C.BEVEL), Vector2(r * 2, C.ICON_SIZE)), ink)
	box(Rect2(at - Vector2.RIGHT * C.THIN, Vector2(C.EDGE, C.BEVEL)), C.FRAME_INK)

func stages(maps: Array, progress, page: String, point: int) -> void:
	var trial := page == "practice"
	var loading := page == "saves"
	var caption := tr("menu.trial") if trial else tr("menu.available") % [progress.unlocked, C.STAGES]
	label(caption, C.COUNTER_POS, C.SMALL, C.PULSE if trial else C.ACCENT)
	var step := minf(C.LIST_STEP, (C.FOOT_Y - C.SMALL - C.NAV_HEIGHT - C.LIST_POS.y) / maps.size())
	for i in maps.size():
		var number := i + C.FIRST_STAGE
		var pt := C.LIST_POS + Vector2.DOWN * step * i
		var cell := Rect2(pt, Vector2(C.LIST_WIDTH, minf(step - C.BEVEL, C.LIST_HEIGHT)))
		var locked: bool = not trial and not progress.can_play(number)
		row("restore" if loading else "level", tr("menu.level") % [number, tr(maps[i].name)], cell, false, locked)
		insignia(number, Vector2(pt.x + C.ROOM_LIST_X, cell.get_center().y), C.ROOM_LIST_BADGE)
		var notch := Vector2(cell.end.x-C.CELL, cell.get_center().y)
		if locked:
			lock(notch, C.PULSE if focus == i else C.LOCK_INK)
		elif loading:
			saved_points(cell, number, progress, point if focus == i else -1)
		elif not trial and number in progress.cleared:
			label(tr("menu.cleared_level"), notch - Vector2(C.CELL * 2, C.SMALL / 2), C.SMALL, C.ACCENT, true)
			line(self, [notch-Vector2.RIGHT*C.FRAME, notch+Vector2(-C.EDGE,C.BEVEL), notch+Vector2(C.FRAME,-C.ARROW_SIZE)], C.ACCENT, C.EDGE)
		else:
			line(self,[notch-Vector2.ONE*C.BEVEL,notch,notch+Vector2(-1,1)*C.BEVEL],C.ROOMS[number].accent,C.EDGE)
		if not loading and not trial and number in progress.archives:
			archive_icon(notch - Vector2.RIGHT * C.CELL * 4)
	var bottom := C.LIST_POS + Vector2.DOWN * step * maps.size()
	buttons(bottom, ["back"])
	if page == "stages" and OS.is_debug_build():
		var trial_box := Rect2(C.PREVIEW.end.x - C.PRACTICE_WIDTH, bottom.y, C.PRACTICE_WIDTH, C.NAV_HEIGHT)
		row("practice", tr("menu.practice"), trial_box)
	var index: int = focus if focus < maps.size() else progress.stage - C.FIRST_STAGE
	var data: Dictionary = maps[index]
	var stage := index + C.FIRST_STAGE
	var locked: bool = not trial and not progress.can_play(stage)
	var saved: bool = loading and progress.has_slot(stage, point)
	var tip := tr("menu.fresh")
	if locked:
		tip = tr("menu.locked") % (stage - 1)
	elif loading:
		tip = tr("menu.auto") if progress.slots.is_empty() else tr("menu.missing")
		if saved:
			tip = tr("menu.load")
	label(tip, C.STAGE_FOOT, C.SMALL, C.PULSE if locked or trial else C.SOFT_INK)
	var accent: Color = C.ROOMS[stage].accent
	plate(C.PREVIEW,C.TILE,C.RULE.lerp(accent,C.ROOM_TRIM))
	var base := C.PREVIEW.position + C.PREVIEW_PAD
	label(tr(data.name), C.PREVIEW.position + Vector2.ONE * C.CELL, C.BODY, accent)
	insignia(stage,Vector2(C.PREVIEW.end.x,C.PREVIEW.position.y)+C.ROOM_PREVIEW_INSET*Vector2(-1,1),C.ROOM_PREVIEW_BADGE)
	var map := Rect2(base, C.SCREEN * C.PREVIEW_SCALE)
	var clip := box(map,C.PANEL)
	clip.clip_contents = true
	var walls: Array[Rect2] = []
	for w in data.walls:
		walls.append(Nav.area(w))
	var deck := Deck.new(C.SCREEN, walls, stage)
	clip.add_child(deck)
	deck.scale = Vector2.ONE * C.PREVIEW_SCALE
	corners(map.grow(C.BEVEL),accent)
	var start := base + Nav.center(Vector2i(data.spawn.x, data.spawn.y)) * C.PREVIEW_SCALE
	if loading and not locked and focus < maps.size():
		for p in data.checkpoints.size() + 1:
			var cell := Vector2i(data.spawn.x, data.spawn.y)
			if p:
				var xy: Array = data.checkpoints[p - 1]
				cell = Vector2i(xy[0], xy[1])
			var at := base + Nav.center(cell) * C.PREVIEW_SCALE
			if progress.has_slot(stage, p):
				load_spots[p] = at
			if saved and point == p:
				start = at
				continue
			if p == 0:
				if load_spots.has(p):
					corners(Rect2(at - C.CENTER, C.CENTER * 2), C.ACCENT, C.BEVEL)
				continue
			var ink := C.MARK if load_spots.has(p) else C.LOCK_INK
			glow(self, at, C.CELL, C.FRAME_INK)
			line(self, circle(C.ICON_SIZE), ink, C.EDGE, true).position = at
			label(str(p), at - Vector2.DOWN * C.SMALL / 2, C.SMALL, ink, true)
		if saved:
			line(self, circle(C.PREVIEW_PIN), C.ACCENT, C.EDGE, true).position = start
	var exit := base + Nav.center(Vector2i(data.goal.x, data.goal.y)) * C.PREVIEW_SCALE
	if not loading or saved:
		glow(self, start, C.CELL, Color(C.PLAYER, C.WASH_ALPHA))
		var figure := Figure.new(Figure.RUNNER, C.PLAYER)
		add_child(figure)
		figure.position = start
		figure.facing = -1.0 if exit.x < start.x else 1.0
		figure.scale = Vector2.ONE * C.FIGURE_BADGE
	glow(self, exit, C.CELL, Color(C.EXIT_INK, C.WASH_ALPHA))
	corners(Rect2(exit - C.CENTER, C.CENTER * 2), C.EXIT_INK, C.BRACKET_SIZE)
	arrow(exit, C.ICON_SIZE * C.EXIT_ARROW)
	if locked:
		box(map, C.VEIL)
		lock(map.get_center(), C.PAPER)
	if loading and not locked:
		label(point_name(point) if saved else tr("menu.empty"), C.PREVIEW_STATS, C.BODY, C.ACCENT if saved else C.MUTED)
		if saved and stage == progress.stage and point == progress.checkpoint:
			label(tr("menu.current"), C.PREVIEW_STATS + Vector2.RIGHT * C.BIND_GAP, C.BODY, C.PULSE)
		return
	label(tr("menu.info") % (data.delay_ms / C.MS_PER_SECOND), C.PREVIEW_STATS, C.BODY, C.PULSE)
	var dogs := 0
	for guard in data.guards:
		if guard.dog:
			dogs += 1
	var at := C.PREVIEW_STATS + Vector2.RIGHT * C.BIND_GAP
	var count := tr("menu.count") % (data.guards.size() - dogs)
	label(count, at, C.BODY)
	if dogs:
		at.x += Text.width(count, C.BODY) + C.CELL
		dog_badge(at + Vector2.DOWN * C.BODY / 2)
		label(tr("menu.dogs") % dogs, at + Vector2.RIGHT * C.FIGURE_BADGE_GAP, C.BODY, C.DOG_INK)

func unlock_status(stage: int, progress, maps: Array) -> void:
	var caption := tr("menu.trial")
	if not progress.save_error.is_empty():
		caption = tr(progress.save_error)
	elif not progress.practice:
		caption = tr("menu.all_clear") if stage == C.STAGES else tr("menu.unlock") % [stage + 1, tr(maps[stage].name)]
	label(caption, C.UNLOCK_POS, C.SMALL, C.PULSE)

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
		elif action in C.SLIDERS:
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
		elif action == "bind":
			var tip := Vector2(C.VALUE_X,y)
			line(self, [tip-Vector2.ONE*C.ARROW_SIZE,tip,tip+Vector2(-1,1)*C.ARROW_SIZE],C.SOFT_INK,C.EDGE)
	label(tr("touch.assist" if touch else "menu.help"), C.HELP_POS, C.SMALL, C.MUTED)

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
		var caption := tr("menu.cancel_key") if listening and command == "back" else tr("menu." + command)
		row(command, caption, Rect2(pt, Vector2(C.SETTINGS_WIDTH, C.BIND_HEIGHT)))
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

func contract(data: Dictionary, progress, page: String, game, cause: String) -> void:
	var intro := page == "hell"
	var won := page == "win"
	var ink := C.ACCENT if won else C.HELL_ALERT
	var nav := Nav.new()
	if not nav.build(data).is_empty():
		return
	plate(C.HELL_PANEL, C.TILE, ink)
	label(tr("stage.08"),C.HELL_TITLE,C.BODY,C.PAPER)
	label(tr("hell.short"),C.HELL_TAG,C.SMALL,ink)
	var origin := C.HELL_PREVIEW
	var clip := box(Rect2(origin,C.SCREEN*C.HELL_SCALE),C.PANEL)
	clip.clip_contents = true
	var deck := Deck.new(C.SCREEN,nav.walls,C.STAGES)
	clip.add_child(deck)
	deck.scale = Vector2.ONE*C.HELL_SCALE
	corners(clip.get_rect().grow(C.BEVEL),ink)
	for g in data.pulses if page != "fail" else []:
		var rect := Nav.area(g)
		var axis := Vector2.DOWN if rect.size.y > rect.size.x else Vector2.RIGHT
		var half := axis*rect.size/2
		line(self,[origin+(rect.get_center()-half)*C.HELL_SCALE,origin+(rect.get_center()+half)*C.HELL_SCALE],C.PULSE_LOCK,C.BEVEL)
	archive_icon(origin+nav.archive*C.HELL_SCALE)
	arrow(origin+nav.goal*C.HELL_SCALE,C.ICON_SIZE)
	line(self,circle(C.FRAME),C.ACCENT,C.EDGE,true).position = origin+nav.spawn*C.HELL_SCALE
	var rows := [tr("hell.quest") % C.HELL_SECONDS, tr("hell.law"), tr("hell.gate"), tr("hell.rule"), tr("hell.assist")]
	if won:
		var path := PackedVector2Array()
		for frame in game.replay.frames:
			var pos: Vector2 = origin+frame.player*C.HELL_SCALE
			if path.is_empty() or path[-1] != pos:
				path.append(pos)
		if path.size() > 1:
			line(self,path,C.PLAYER_TRACK,C.EDGE)
		line(self,circle(C.ICON_SIZE),ink,C.BEVEL,true).position = path[-1]
	if not intro:
		rows = [tr("hell.done" if won else cause),tr("hell.timer") % [game.replay.ticks*C.DT,C.HELL_SECONDS]]
		if won and game.personal_best:
			rows.append(tr("record.new"))
	if page == "fail":
		incident = Incident.new(game, cause == "hell.fail_sight")
		add_child(incident)
		match cause:
			"hell.fail_red":
				var wait: int = C.PULSE_DANGER - game.relay.phase(game.relay.tripped)
				rows.append(tr("hell.wait") % (ceilf(wait * C.DT * C.TENTHS) / C.TENTHS))
				rows.append(tr("hell.watch"))
			"hell.fail_sight":
				var guard = game.guards[incident.guard_id]
				rows.append(tr("hell.range") % (incident.discovery.origin.distance_to(game.player.position) / C.CELL))
				rows.append(tr("hell.turn" if guard.sentry or game.echo.used else "hell.lure"))
			"hell.fail_time":
				rows.append(tr("hell.saved" if game.carrying else "hell.need"))
	for i in rows.size():
		var pos := C.HELL_DESC+Vector2.DOWN*i*C.HELL_LINE
		label(rows[i],pos,C.BODY if i == 0 else C.BAR_TYPE,ink if i == 0 else C.PAPER,false,C.HELL_PANEL.position.x-pos.x-C.CELL)
	var note := tr("hell.open")
	if won:
		var card := Postcard.new()
		add_child(card)
		card.hell(game.replay.ticks, game.synced, progress.hell_ticks)
	if progress.hell_ticks > 0:
		var t: int = progress.hell_ticks
		note = tr("record.hell") % (tr("score.duration") % [t/C.HZ/C.SECONDS_PER_MINUTE,t/C.HZ%C.SECONDS_PER_MINUTE,t*C.TENTHS/C.HZ%C.TENTHS])
	if incident:
		label(tr("hell.review") % incident.duration,C.HELL_DETAILS,C.SMALL,C.PAPER)
		label(tr("hell.you"),C.HELL_DETAILS + Vector2.RIGHT * 314,C.SMALL,C.PLAYER_TRACK)
		if incident.guard_id != C.NO_GUARD:
			label(tr("replay.guard"),C.HELL_DETAILS + Vector2.RIGHT * 400,C.SMALL,C.GUARD_TRACK)
	else:
		label(note,C.HELL_DETAILS,C.BAR_TYPE,C.PULSE)
	buttons(C.HELL_ACTIONS,["strike" if intro else "repeat","home"])
	label(tr("hell.try"),C.HELL_PROMPT,C.SMALL,C.MUTED)

func pace_table(active: float, factor: float, assist: bool) -> void:
	var area := C.PACE_BOX
	var origin := area.position
	plate(area, C.TILE, C.RULE)
	label(tr("pace.title"), origin + Vector2(32, 48), C.SUBTITLE)
	var ground := tr("pace.normal")
	if factor != 1.0:
		ground = tr("pace.boost" if factor > 1.0 else "pace.brake") + "  " + speed_change(factor)
	label(ground, origin + Vector2(506, 56), C.BAR_TYPE, C.PULSE if factor < 1 else C.CYAN, true)
	var columns := [66, 168, 286, 402, 538]
	var keys := ["gait", "speed", "guard", "dog", "stamina"]
	for col in columns.size():
		label(tr("pace." + keys[col]), origin + Vector2(columns[col], 124), C.SMALL, C.MUTED, true)
	var gaits := {C.CROUCH: "hud.crouch", C.WALK: "hud.walk", C.RUN: "hud.run"}
	var y := 180
	for pace: float in gaits:
		var tint := C.ACCENT if pace == active else C.PAPER
		if pace == active:
			box(Rect2(origin + Vector2(16, y-16), Vector2(area.size.x-32, 54)), C.ROW_FOCUS)
			box(Rect2(origin + Vector2(16, y-16), Vector2(C.BEVEL, 54)), tint)
		var regen := C.STAMINA_REGEN * (C.CROUCH_REGEN if pace == C.CROUCH else 1.0)
		var stamina := tr("pace.run") % C.STAMINA_MAX if pace == C.RUN else tr("pace.refill") % (C.STAMINA_MAX / regen)
		var values := [tr(gaits[pace]), "%.2f" % (pace * factor / C.CELL),
			tr("pace.range") % hearing_cells(pace), tr("pace.range") % hearing_cells(pace, true),
			tr("pace.assist") if assist else stamina]
		for col in columns.size():
			label(values[col], origin + Vector2(columns[col], y), C.BAR_TYPE, tint, true)
		y += 60
	box(Rect2(origin + Vector2(32, 368), Vector2(area.size.x-64, C.THIN)), C.RULE)
	var x := 44
	for kind in C.FLOOR_SPEED:
		speed_strip(Rect2(origin + Vector2(x, 405), Vector2(144, C.CELL)), C.FLOOR_SPEED[kind])
		label(tr("pace." + kind), origin + Vector2(x+162, 409), C.BAR_TYPE)
		x += 304
	label(tr("pace.note"), origin + Vector2(area.size.x/2, 472), C.SMALL, C.SOFT_INK, true)

func guide(settings, device: int, game) -> void:
	var area := C.GUIDE_ROW
	for id in ["tablet", "crouch", "decoy", "echo", "link", "exit"]:
		var tint := C.ACCENT
		var head: String
		if id == "link":
			tint = C.LINK_TINT
			head = tr("score.sync")
		elif id == "exit":
			head = tr("guide.goal")
		elif touch and id == "tablet":
			head = tr("input.tablet")
		else:
			head = settings.label(id, device) + "   /   " + tr("input." + id)
			if id == "echo":
				tint = C.LINK_TINT
			if id == "decoy":
				tint = C.PULSE
		plate(area, C.TILE, C.RULE)
		box(Rect2(area.position, Vector2(C.BEVEL, area.size.y)), tint)
		var at := area.position + Vector2(C.CELL, (area.size.y - C.HINT_TYPE)/2)
		label(head, at, C.HINT_TYPE, tint, false, C.GUIDE_KEY - C.CELL)
		var text := tr("guide." + id)
		if id == "tablet":
			if game.data.tablet_once:
				text = tr("guide.once")
			elif game.data.delay_ms:
				text = tr("guide.delay") % (int(game.data.delay_ms) / C.MS_PER_SECOND)
		elif id == "exit" and game.hell:
			text = tr("hell.quest") % C.HELL_SECONDS
		if touch:
			if id == "tablet":
				text = text.replace("按住", tr("touch.tap"))
			elif id == "crouch":
				text = tr("touch.crouch")
		label(text, at + Vector2.RIGHT*C.GUIDE_KEY, C.HINT_TYPE, C.PAPER, false, area.size.x-C.GUIDE_KEY-C.CELL*2)
		area.position.y += C.GUIDE_STEP
	label(tr("guide.mute"), Vector2(C.SCREEN.x/2, area.position.y-C.BEVEL), C.SMALL, C.LINK_TINT, true)
	buttons(C.GUIDE_BACK, ["back"])
