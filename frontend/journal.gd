extends "res://frontend/panel.gd"

var trace: Line2D
var cursor: Node2D
var path := PackedVector2Array()
var elapsed := 0.0

func duration(ticks: int) -> String:
	var secs := ticks / C.HZ
	return tr("score.duration") % [secs / C.SECONDS_PER_MINUTE, secs % C.SECONDS_PER_MINUTE, ticks * C.TENTHS / C.HZ % C.TENTHS]

func display(maps: Array, progress) -> void:
	var tip := tr("record.hint")
	if progress.archives.size() == maps.size():
		tip = tr("record.done")
	label(tip, C.LOG_HEADER, C.SMALL, C.ACCENT)
	for i in maps.size():
		var at := C.LOG_ROW + Vector2.DOWN * C.LOG_GAP * i
		var number := i + C.FIRST_STAGE
		var entry: Dictionary = progress.records.get(str(number), {})
		row("tape", tr("menu.level") % [number, tr(maps[i].name)], Rect2(at, Vector2(C.LOG_WIDTH, C.HOME_HEIGHT)))
		var end := at + Vector2(C.LOG_WIDTH-C.CELL,C.HOME_HEIGHT/2)
		if number in progress.archives:
			archive_icon(end)
		if entry.get("clean", false):
			line(self, circle(C.FRAME), C.ACCENT, C.EDGE, true).position = end - Vector2.RIGHT*C.LOG_OUTER
		if entry.get("linked", false):
			var pts := PackedVector2Array([Vector2(0,-C.ICON_SIZE),Vector2(C.ICON_SIZE,C.FRAME),Vector2(-C.ICON_SIZE,C.FRAME)])
			line(self, pts, C.SERVER_LED, C.EDGE, true).position = end - Vector2.RIGHT*C.LOG_OUTER*2
	var bottom := C.LOG_ROW + Vector2.DOWN * C.LOG_GAP * maps.size()
	buttons(bottom, ["back"])
	var index: int = focus if focus < maps.size() else progress.stage - C.FIRST_STAGE
	var id := index + C.FIRST_STAGE
	var entry: Dictionary = progress.records.get(str(id), {})
	var accent: Color = C.ROOMS[id].accent
	plate(C.LOG_TAPE,C.TILE,accent)
	label(tr("record.tape") % [id, maps.size()], C.LOG_TAPE.position + C.CENTER + Vector2.RIGHT*C.CENTER.x, C.BODY, C.ARCHIVE_INK)
	insignia(id, Vector2(C.LOG_GRADE_X,C.LOG_TAPE.position.y+C.CELL),C.ROOM_PREVIEW_BADGE)
	var walls: Array[Rect2] = []
	for wall in maps[index].walls:
		walls.append(Nav.area(wall))
	var rect := Rect2(C.LOG_MAP, C.SCREEN*C.LOG_SCALE)
	var clip := box(rect, C.PANEL)
	clip.clip_contents = true
	var deck := Deck.new(C.SCREEN, walls, id)
	clip.add_child(deck)
	deck.scale = Vector2.ONE * C.LOG_SCALE
	corners(rect.grow(C.BEVEL),accent)
	var grade := "-"
	if entry.has("time"):
		var raw := PackedInt32Array(entry.route)
		for i in range(0, raw.size(), C.LOG_ROUTE_POINTS):
			path.append(C.LOG_MAP + Vector2(raw[i], raw[i+1])*C.LOG_SCALE)
		line(self,path,Color(C.PAPER, C.HALO_ALPHA), C.LOG_TRACE)
		trace = line(self, [], C.LOG_INK, C.LOG_TRACE)
		cursor = Node2D.new()
		add_child(cursor)
		glow(cursor,Vector2.ZERO,C.LOG_HALO,C.LOG_INK)
		line(cursor,circle(C.LOG_ROUTER),C.PAPER,C.EDGE,true)
		var seconds := ceili(minf(float(entry.time)*C.DT,float(path.size())/C.SAMPLE_HZ))
		label(tr("record.path") % seconds, Vector2(C.LOG_MAP.x,C.LOG_TIME_Y),C.SMALL,C.MUTED)
		for threshold in C.RANKS:
			if entry.score >= threshold:
				grade = tr(C.RANKS[threshold])
				break
	else:
		label(tr("record.empty"), Vector2(C.LOG_MAP.x,C.LOG_TIME_Y),C.SMALL,C.MUTED)
	label(tr("record.rank"), Vector2(C.LOG_GRADE_X,C.LOG_GRADE_Y-C.LOG_BADGE),C.SMALL,C.MUTED,true)
	label(grade, Vector2(C.LOG_GRADE_X,C.LOG_GRADE_Y-C.CELL),C.LOG_DIGITS,C.PULSE,true)
	var best := duration(int(entry.time)) if entry.has("time") else "-"
	label(tr("record.fast")+"  "+best, C.LOG_METRICS,C.SMALL,C.PAPER,false,C.CLOCK_PAD-C.BEVEL)
	label(tr("record.clean"), C.LOG_METRICS + Vector2.RIGHT*C.CLOCK_PAD,C.SMALL,C.ACCENT if entry.get("clean",false) else C.LOCK_INK)
	label(tr("record.link"), C.LOG_METRICS + Vector2.RIGHT*(C.CLOCK_PAD+C.STATUS_GAP+C.LOG_BADGE),C.SMALL,C.SERVER_LED if entry.get("linked",false) else C.LOCK_INK)
	box(Rect2(C.LOG_METRICS.x, C.LOG_PREVIEW_Y, C.LOG_TAPE.size.x-C.LOG_ROUTE_PAD*2, C.THIN),C.RULE)
	var found: bool = id in progress.archives
	var message := tr("record.%d" % id) if found else tr("record.stolen")
	label(message, C.LOG_TEXT, C.BAR_TYPE, C.PAPER if found else C.MUTED, false, C.LOG_TAPE.size.x-C.LOG_ROUTE_PAD*2)
	if progress.hell_ticks and id == C.STAGES:
		label(tr("record.hell") % duration(progress.hell_ticks),Vector2(C.LOG_GRADE_X-C.LOG_OUTER,C.LOG_TIME_Y),C.SMALL,C.ENEMY,true,C.CLOCK_PAD)
	set_process(path.size() > 1)

func restart_trace() -> void:
	elapsed = 0.0

func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, C.LOG_DURATION)
	var offset := elapsed / C.LOG_DURATION * (path.size()-1)
	var i := mini(floori(offset),path.size()-2)
	cursor.position = path[i].lerp(path[i+1],offset-i)
	var shown := path.slice(0,i+1)
	shown.append(cursor.position)
	trace.points = shown
