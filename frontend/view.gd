extends Node2D

const C := preload("res://config.gd")
const Text := preload("res://frontend/lettering.gd")
const Nav := preload("res://backend/nav.gd")
const Backdrop := preload("res://frontend/backdrop.gd")
const Deck := preload("res://frontend/deck.gd")
const Exterior := preload("res://frontend/exterior.gd")
const Insignia := preload("res://frontend/insignia.gd")
const Figure := preload("res://frontend/figure.gd")
const StepNoise := preload("res://backend/noise.gd")
const AlertHistory := preload("res://backend/alert_history.gd")
var runner: Node2D
var vision_mode := C.VISION_MODE
var clear_sight: Dictionary[RefCounted, bool] = {}
var enemies: Array[Node2D] = []
var light: Polygon2D
var wall_query := PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, C.WALL_LAYER)
var player_dot: Figure
var patrols: Array[Figure] = []
var tracks: Array[Line2D] = []
var solid_rim: Line2D
var dashed_rim: Node2D
var posture_tween: Tween
var crouch_mix := 0.0
var light_remaining := 0.0
var noise_ring: Line2D
var noise_dashes: Node2D
var noise_tween: Tween
var trail: Array[Polygon2D] = []
var trail_positions: Array[Vector2] = []
var sights: Array[Polygon2D] = []
var arrest: Line2D
var marks: Dictionary[int, Vector2] = {}
var mark_layer: Node2D
var badges: Dictionary[int, Vector2] = {}
var landmarks: Array[Vector2] = []
var pads: Array[Line2D] = []
var shortcuts: Node2D
var clock: Node2D
var pause_hint: Node2D
var pause_hover: Control
var gait_badge: Polygon2D
var gait_caption := ""
var save_label: Node2D
var dog_present := false
var stamina_track: Panel
var stamina_bar: Panel
var release_hint: Node2D
var status_back: ColorRect
var status_rows: Array[Node2D] = []
var alert_seconds := 0
var alarm_active := false
var outage_seconds := 0

func box(area: Rect2, ink: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = ink
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect

func line(parent: Node, points: PackedVector2Array, ink: Color, width: float, closed := false) -> Line2D:
	var stroke := Line2D.new()
	stroke.points = points
	stroke.default_color = ink
	stroke.width = width
	stroke.closed = closed
	stroke.antialiased = true
	parent.add_child(stroke)
	return stroke

func circle(radius: float, segments := C.SEGMENTS) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments:
		points.append(Vector2.from_angle(TAU * i / segments) * radius)
	return points

func plate(area: Rect2, fill: Color, rim: Color, cut := C.NOTCH) -> Polygon2D:
	var p := area.position
	var q := area.end
	var face := Polygon2D.new()
	face.polygon = PackedVector2Array([p, Vector2(q.x,p.y), q - Vector2.DOWN * cut,
		q - Vector2.RIGHT * cut, Vector2(p.x,q.y)])
	face.color = fill
	add_child(face)
	line(face, face.polygon, rim, C.THIN, true)
	return face

# 悬停反馈与点击共用同一矩形。按键和鼠标动作统一由 shell 分发。
func action_plate(area: Rect2, fill: Color, rim: Color) -> Control:
	var face := plate(area, fill, rim, minf(C.NOTCH, area.size.y / 4))
	var hover := Control.new()
	hover.position = area.position
	hover.size = area.size
	hover.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hover.mouse_entered.connect(func(): face.color = fill.lightened(C.BUTTON_HOVER))
	hover.mouse_exited.connect(func(): face.color = fill)
	face.add_child(hover)
	return hover

func corners(area: Rect2, ink: Color, length := C.ICON_SIZE, width := C.EDGE) -> void:
	for sign_xy in [Vector2.ONE, Vector2(-1,1), Vector2(1,-1), -Vector2.ONE]:
		var at: Vector2 = area.get_center() + area.size * sign_xy / 2
		line(self, [at - Vector2(sign_xy.x * length,0), at, at - Vector2(0,sign_xy.y * length)], ink, width)

func glow(parent: Node2D, at: Vector2, radius: float, ink: Color) -> Polygon2D:
	var halo := Polygon2D.new()
	var points := circle(radius)
	var colors := PackedColorArray()
	var faces := []
	for i in C.SEGMENTS:
		colors.append(Color(ink,0))
		faces.append(PackedInt32Array([i,(i+1) % C.SEGMENTS,C.SEGMENTS]))
	points.append(Vector2.ZERO)
	colors.append(ink)
	halo.polygon = points
	halo.polygons = faces
	halo.vertex_colors = colors
	halo.position = at
	parent.add_child(halo)
	return halo

func dashed_circle(parent: Node2D, radius: float, count: int, ink: Color, width: float) -> void:
	var arc := TAU / count
	var offset := (1.0 - C.DASH_FRACTION) / 2
	for i in count:
		var points := PackedVector2Array()
		for j in C.DASH_STEPS + 1:
			var angle := arc * (i + offset + C.DASH_FRACTION * j / C.DASH_STEPS)
			points.append(Vector2.from_angle(angle) * radius)
		if i == parent.get_child_count():
			line(parent, points, ink, width)
		else:
			parent.get_child(i).points = points

func plan_wall(area: Rect2, fill := C.PLAN_WALL, rim := C.PLAN_LINE) -> void:
	box(area.grow(-C.THIN), fill)
	box(Rect2(area.position + Vector2.ONE * C.THIN, Vector2(area.size.x - C.THIN * 2, C.THIN)), rim)

func insignia(stage: int, at: Vector2, diameter: float) -> void:
	var emblem := Insignia.new(stage, diameter)
	add_child(emblem)
	emblem.position = at

func actor(kind: int, ink: Color, beam: Polygon2D, zoom: float) -> Node2D:
	var pivot := Node2D.new()
	add_child(pivot)
	pivot.add_child(beam)
	line(beam, [], C.VISION_EDGE, C.VISION_WIDTH, true)
	glow(pivot, Vector2.ZERO, C.RADIUS * zoom * C.ACTOR_GLOW, Color(ink, C.LAMP_WASH))
	var figure := Figure.new(kind, ink)
	pivot.add_child(figure)
	figure.scale = Vector2.ONE * zoom
	if kind == Figure.RUNNER:
		player_dot = figure
		solid_rim = line(figure, circle(C.FIGURE_RING), Color(ink, C.FIGURE_RIM), C.THIN, true)
		solid_rim.show_behind_parent = true
		dashed_rim = Node2D.new()
		figure.add_child(dashed_rim)
		dashed_rim.show_behind_parent = true
		dashed_circle(dashed_rim, C.FIGURE_RING, C.CROUCH_DASHES, ink, C.EDGE)
		dashed_rim.hide()
	else:
		patrols.append(figure)
	if kind != Figure.DOG:
		var r := C.FIGURE_RING
		var pointer := [Vector2(r, -C.BEVEL), Vector2(r + C.BEVEL, 0), Vector2(r, C.BEVEL)]
		line(pivot, pointer, C.OUTLINE, C.BEVEL).scale = Vector2.ONE * zoom
		line(pivot, pointer, ink, C.EDGE).scale = Vector2.ONE * zoom
	return pivot

func hearing_ring(pivot: Node2D, zoom: float) -> void:
	var radius := C.HEARING * C.DOG_HEARING_MULTIPLIER
	var ink := Color(C.DOG_INK, C.DOG_RING_ALPHA)
	line(pivot, circle(radius), ink, C.DOG_RING_WIDTH * zoom, true)
	for i in C.DOG_TICKS:
		var axis := Vector2.from_angle(TAU * i / C.DOG_TICKS)
		line(pivot, [axis * (radius - C.DOG_TICK_LENGTH), axis * radius], ink, C.EDGE * zoom)

func speed_change(factor: float) -> String:
	return tr("hud.change") % roundi((factor - 1) * C.PERCENT)

func speed_strip(area: Rect2, factor: float) -> void:
	var boost := factor > 1.0
	var ink := C.CYAN if boost else C.PULSE
	var length := maxf(area.size.x, area.size.y)
	var strip := plate(Rect2(-length/2, -C.CELL/2, length, C.CELL).grow(-C.EDGE), C.FRAME_INK.lerp(ink, 0.18), ink, C.BEVEL)
	strip.position = area.get_center()
	if area.size.y > area.size.x:
		strip.rotation = -PI/2
	for side in [-1, 1]:
		for x in range(40, int(length/2)-10, 12):
			var p := Vector2(x * side, 0)
			var tip := p + Vector2(side * C.BEVEL, 0) if boost else p
			line(strip, [p + Vector2.UP*C.FRAME, tip, p + Vector2.DOWN*C.FRAME], ink, C.EDGE if boost else C.BEVEL)
	Text.write(strip, speed_change(factor), Vector2.UP*C.SMALL/2, C.SMALL, ink, true)

func install(board: Node2D, size: Vector2, nav: Nav, stage: int) -> void:
	var backdrop := Backdrop.new()
	board.add_child(backdrop)
	backdrop.artwork.add_child(Deck.new(size, nav.walls, stage))
	Exterior.install(backdrop.artwork, stage)
	# 动态图层限制在地图内，噪声环等不能越过外墙画到窗外。
	var room := Control.new()
	room.size = size
	room.clip_contents = true
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(room)
	room.add_child(self)

func build(size: Vector2, nav: Nav, tablet: bool, guards: Array, stage := 0) -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	# 回放保留统一的监视器底色，平板用当前场景的冷色简图。
	var room: Dictionary = C.ROOMS.get(stage, {})
	var accent: Color = room.get("accent", C.CYAN)
	if tablet:
		box(bounds.grow(C.FRAME),C.FRAME_INK)
		plate(bounds.grow(C.BEVEL),C.PANEL,accent)
		box(bounds, C.PANEL.lerp(room.get("floor", C.PANEL), C.ROOM_HUD))
		glow(self,size/2,size.x/2,C.FLOOR_GLOW)
		for x in range(0, int(size.x), int(C.CELL)):
			box(Rect2(x, 0, C.THIN, size.y), C.SCAN_GRID)
		for y in range(0, int(size.y), int(C.CELL)):
			box(Rect2(0, y, size.x, C.THIN), C.SCAN_GRID)
	else:
		var start := nav.spawn + Vector2.DOWN * C.CELL - Vector2.RIGHT * C.BRAND_BARS * C.BRAND_STEP / 2
		for i in C.BRAND_BARS:
			var p := start + Vector2.RIGHT * i * C.BRAND_STEP
			line(self, [p + Vector2.DOWN * C.SMALL, p + Vector2.RIGHT * C.BRAND_STEP], C.DECK_STAMP, C.BEVEL)
	for lane in nav.lanes:
		speed_strip(lane, nav.lanes[lane])
	for zone in nav.glare:
		box(zone, C.GLARE_FILL)
		line(self, [zone.position, Vector2(zone.end.x, zone.position.y), zone.end, Vector2(zone.position.x, zone.end.y)], C.GLARE_EDGE, C.EDGE, true)
		if not tablet:
			var sun := line(self, circle(C.FRAME), C.GLARE_ICON, C.EDGE, true)
			sun.position = zone.get_center()
			for i in C.GLARE_RAYS:
				var dir := Vector2.from_angle(TAU * i / C.GLARE_RAYS)
				line(sun, [dir * C.CENTER.x, dir * C.PAD_RADIUS], C.GLARE_ICON, C.EDGE)
	if tablet:
		var fill := C.PLAN_WALL.lerp(room.get("wall",C.PLAN_WALL), C.ROOM_HUD)
		var rim := C.PLAN_LINE.lerp(room.get("accent",C.PLAN_LINE), C.ROOM_TRIM)
		for area in nav.walls:
			plan_wall(area, fill, rim)
		corners(bounds.grow(C.BEVEL), accent, C.SCREEN_RIM, C.BEVEL)
		for guard in guards:
			var ink := C.DOG_INK if guard.dog else C.FEED
			var track := line(self, [], Color.WHITE, C.BEVEL)
			track.gradient = Gradient.new()
			track.gradient.colors = PackedColorArray([Color(ink, 0.25), ink])
			for second in C.TABLET_TRAIL_SECONDS:
				var dot := line(track, circle(C.BEVEL), C.FRAME_INK, C.BEVEL, true)
				line(dot, circle(C.EDGE), ink, C.BEVEL, true)
				dot.hide()
			tracks.append(track)
	# 标记铺在地图上，人物、存档数字和出口箭头仍画在最前面。
	mark_layer = Node2D.new()
	add_child(mark_layer)
	mark_layer.scale = Vector2.ONE / scale.x
	if not tablet:
		mark_layer.modulate.a = C.PIN_WORLD_ALPHA
		landmarks.append_array(nav.checkpoints)
		landmarks.append(nav.goal)
		for i in nav.checkpoints.size():
			var center := nav.checkpoints[i]
			glow(self, center, C.LAMP_RANGE, Color(C.PAD_INK,C.LAMP_WASH))
			line(self,circle(C.PAD_RADIUS/2),C.FRAME_INK,C.PAD_RADIUS,true).position = center
			var pad := line(self, circle(C.PAD_RADIUS), C.PAD_INK, C.EDGE, true)
			pad.position = center
			for j in C.PAD_TICKS:
				var axis := Vector2.from_angle(TAU*j/C.PAD_TICKS)
				line(pad,[axis*(C.PAD_RADIUS+C.EDGE),axis*(C.PAD_RADIUS+C.BRACKET_SIZE)],C.PAD_INK,C.EDGE)
			pads.append(pad)
			Text.write(self, tr("hud.number") % (i + 1), pad.position - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, C.PAPER, true)
		var r := C.PAD_RADIUS
		glow(self,nav.goal,C.LAMP_RANGE,Color(C.EXIT_INK,C.LAMP_WASH))
		var gate := Rect2(nav.goal-Vector2.ONE*r,Vector2.ONE*r*2)
		box(gate,C.GATE_BASE)
		corners(gate,C.EXIT_INK,C.BRACKET_SIZE)
		arrow(nav.goal, r * C.EXIT_ARROW)
		noise_ring = line(self, [], C.ALERT, C.NOISE_WIDTH, true)
		noise_dashes = Node2D.new()
		noise_ring.add_child(noise_dashes)
		noise_dashes.hide()
		set_noise(C.WALK)
		for alpha in C.TRAIL_ALPHA:
			var ghost := Polygon2D.new()
			ghost.polygon = PackedVector2Array([Vector2(-9,-5), Vector2(-6,-13), Vector2(0,-16),
				Vector2(8,-11), Vector2(8,-4), Vector2(12,1), Vector2(7,5), Vector2(9,14),
				Vector2(4,14), Vector2(0,8), Vector2(-5,14), Vector2(-10,14), Vector2(-7,5),
				Vector2(-11,2), Vector2(-16,0), Vector2(-9,-2)])
			ghost.color = Color(C.PLAYER, alpha)
			ghost.hide()
			add_child(ghost)
			trail.append(ghost)
	for guard in guards:
		var sight := Polygon2D.new()
		sight.modulate = C.FEED_CONE if tablet else C.ALERT
		sights.append(sight)
		var color := C.FEED if tablet else C.ENEMY
		var zoom := C.DOT_SCALE if tablet else 1.0
		var kind := Figure.DOG if guard.dog else Figure.GUARD
		var enemy := actor(kind, C.DOG_INK if guard.dog else color, sight, zoom)
		if not tablet:
			patrols.back().z_index = C.PLAYER_Z
		enemies.append(enemy)
		enemy.hide()
		if guard.dog:
			if tablet:
				# 将听觉环裁在平板边框内，避免越界叠到实况上。
				var clip := Control.new()
				clip.size = size
				clip.clip_contents = true
				clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				add_child(clip)
				enemy.reparent(clip)
			hearing_ring(enemy, zoom)
	if not tablet:
		light = Polygon2D.new()
		light.modulate = C.BEAM
		runner = actor(Figure.RUNNER, C.PLAYER, light, 1.0)
		runner.z_index = C.PLAYER_Z
		light.z_index = -C.PLAYER_Z
		arrest = line(self, circle(C.RADIUS), C.ENEMY, C.EDGE, true)
		arrest.z_index = C.PLAYER_Z
		arrest.hide()

func arrow(at: Vector2, r: float) -> void:
	line(self, [Vector2(-r, 0), Vector2(r, 0)], C.EXIT_INK, C.EDGE).position = at
	line(self, [Vector2(0, -r), Vector2(r, 0), Vector2(0, r)], C.EXIT_INK, C.EDGE).position = at

func show_track(id: int, path: PackedVector2Array) -> void:
	var track := tracks[id]
	track.points = path
	for i in C.TABLET_TRAIL_SECONDS:
		var sample := path.size() - 1 - (i + 1) * C.SAMPLE_HZ
		var dot := track.get_child(i) as Line2D
		dot.visible = sample >= 0
		if dot.visible:
			dot.position = path[sample]

func hearing_cells(pace: float, dog := false) -> String:
	return String.num(StepNoise.reach(C.SOUND[pace], dog) / C.CELL).trim_suffix(".0")

func show_motion(pace: float, speed: float, factor: float, quiet: bool) -> void:
	var gait := "hud.crouch" if pace == C.CROUCH else ("hud.run" if pace == C.RUN else "hud.walk")
	if speed == 0 and pace == C.WALK:
		gait = "hud.stand"
	var ink := C.CYAN if pace == C.CROUCH else (C.MARK if pace == C.RUN else C.PLAYER)
	var sound := tr("hud.quiet") if quiet else tr("hud.noise") % hearing_cells(pace)
	if dog_present and not quiet:
		sound += "  " + tr("hud.hound") % hearing_cells(pace, true)
	var caption := tr(gait) + "  " + tr("hud.speed") % speed + "  " + sound
	if factor != 1.0:
		caption += "  " + speed_change(factor)
		ink = C.CYAN if factor > 1.0 else C.PULSE
	if caption == gait_caption:
		return
	gait_caption = caption
	if gait_badge:
		gait_badge.queue_free()
	var span := minf(Text.width(caption, C.SMALL), 390)
	var width := span + C.CELL + C.NOTCH
	gait_badge = plate(Rect2(0, 0, width, C.CELL), C.HUD_PANEL, C.RULE)
	gait_badge.position.y = C.CELL
	var row := Text.write(gait_badge, caption, Vector2(C.CELL, (C.CELL-C.SMALL)/2), C.SMALL, ink, false, span)
	for i in C.GAIT_PIPS[pace]:
		var foot := Vector2(-C.FRAME-i*C.GAIT_BAR_STEP,C.BAR_TYPE-C.EDGE)
		line(row,[foot,foot-Vector2.DOWN*(C.BAR_TYPE-C.GAIT_BAR_STEP*(i+1))],ink,C.GAIT_BAR_WIDTH)

func dog_badge(at: Vector2) -> void:
	var dog := Figure.new(Figure.DOG, C.DOG_INK)
	add_child(dog)
	dog.scale = Vector2.ONE * C.FIGURE_BADGE
	dog.position = at

func signs(size: Vector2, data: Dictionary, stage: int, hell := false) -> void:
	var room: Dictionary = C.ROOMS[stage]
	var accent: Color = room.accent
	var rail := C.FRAME_INK.lerp(room.floor, C.ROOM_HUD)
	var rim := C.RULE.lerp(accent, C.ROOM_HUD)
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	for y in [0, size.y - C.CELL]:
		box(Rect2(0, y, size.x, C.CELL), rail)
	for y in [C.CELL-C.THIN,size.y-C.CELL]:
		box(Rect2(0,y,size.x,C.THIN),rim)
	insignia(stage, C.CENTER, C.ROOM_BADGE)
	pause_hover = action_plate(C.PAUSE_HIT, C.ROW_FOCUS, C.RULE)
	for offset in [C.FRAME, C.FRAME * 2]:
		var p := Vector2(C.PAUSE_HIT.end.x - offset, C.CENTER.y)
		line(self, [p - Vector2.DOWN * C.FRAME, p + Vector2.DOWN * C.FRAME], C.ACCENT, C.EDGE)
	var step := (C.STAGE_PAD-C.CELL*2)/C.STAGES
	for i in C.STAGES:
		box(Rect2(C.CELL+i*step,C.CELL-C.EDGE,step-C.PROGRESS_GAP,C.EDGE),accent if i < stage else C.RULE)
	for x in [C.STAGE_PAD-C.CELL/2,size.x-C.CLOCK_PAD-C.CELL/2]:
		box(Rect2(x,top,C.THIN,h),C.RULE)
	Text.write(self, tr("menu.floor") % [stage, C.STAGES], Vector2(C.CELL, top), h, accent)
	Text.write(self, tr(data.name), Vector2(C.STAGE_PAD, top), h, C.PAPER)
	show_motion(C.WALK, 0, 1.0, true)
	var info := ""
	if data.blackout_seconds > 0:
		info = tr("hud.blackout") % [data.blackout_checkpoint, data.blackout_seconds]
	elif not data.glare.is_empty():
		info = tr("hud.glare")
	elif data.tablet_once and not hell:
		info = tr("hud.once")
	elif stage == C.FIRST_STAGE + 1:
		info = tr("hud.lesson")
	for guard in data.guards:
		if guard.dog:
			dog_present = true
			info = tr("hud.dog") % C.DOG_HEARING_MULTIPLIER
			dog_badge(Vector2((size.x - Text.width(info, h)) / 2 - C.FIGURE_BADGE_GAP, C.CENTER.y))
			break
	if not info.is_empty():
		Text.write(self, info, Vector2(size.x / 2, top), h, C.MARK, true)
	status_back = box(Rect2(size.x / 2, C.CELL, 0, C.CELL), C.HUD_PANEL)
	status_back.hide()
	arrow(Vector2(size.x - C.EXIT_PAD, bottom + h / 2), h / 2)
	Text.write(self, tr("hud.exit"), Vector2(size.x - C.EXIT_PAD + C.CELL, bottom), h, C.EXIT_INK)
	var center := Vector2(size.x / 2, size.y - C.CELL - C.CENTER.y)
	var side := center - Vector2.RIGHT*C.STAMINA_BAR.x/2
	var track := Rect2(side-Vector2.ONE*C.BEVEL,Vector2(C.STAMINA_BAR.x+C.FRAME,C.FRAME))
	box(track,C.FRAME_INK)
	corners(track,C.SOFT_INK,C.EDGE,C.THIN)
	var bolt := side - Vector2.RIGHT*C.SMALL
	line(self,[bolt+Vector2(C.EDGE,-C.BAR_EDGE),bolt-Vector2.RIGHT*C.BEVEL,bolt+Vector2.RIGHT*C.BEVEL,bolt+Vector2(-C.EDGE,C.BAR_EDGE)],C.CYAN,C.EDGE)
	stamina_track = stamina_panel(self, C.SHADE)
	stamina_track.position = center - C.STAMINA_BAR / 2
	stamina_bar = stamina_panel(stamina_track, Color.WHITE)
	stamina_bar.self_modulate = C.CYAN
	var hint := center + Vector2(C.STAMINA_BAR.x / 2 + C.FRAME, -C.SMALL / 2)
	release_hint = Text.write(self, tr("hud.release"), hint, C.SMALL, C.ENEMY)
	release_hint.hide()

func stamina_panel(parent: Node, ink: Color) -> Panel:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(ceili(C.STAMINA_BAR.y / 2))
	style.bg_color = ink
	style.shadow_color = C.ENEMY
	var part := Panel.new()
	part.add_theme_stylebox_override("panel", style)
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	part.size = C.STAMINA_BAR
	parent.add_child(part)
	return part

func show_stamina(seconds: float, exhausted: bool, ticks: int) -> void:
	var ratio := seconds / C.STAMINA_MAX
	stamina_bar.size.x = C.STAMINA_BAR.x * ratio
	stamina_bar.self_modulate = C.CYAN if ratio > C.STAMINA_HIGH else (C.ENEMY if ratio < C.STAMINA_LOW else C.MARK)
	if exhausted != release_hint.visible:
		# 即使填充宽度为零，槽边也能显示呼吸效果。
		stamina_track.get_theme_stylebox("panel").shadow_size = C.STAMINA_GLOW if exhausted else 0
		release_hint.visible = exhausted
	var wave := (1.0 + cos(TAU * ticks / C.STAMINA_BLINK_TICKS)) / 2
	stamina_track.modulate.a = lerpf(C.STAMINA_MIN_ALPHA, 1.0, wave) if exhausted else 1.0

func show_status(ticks: int, alarm: bool, blackout_ticks: int) -> void:
	var seconds := ceili(float(ticks) / C.HZ)
	var outage := ceili(float(blackout_ticks) / C.HZ)
	if seconds == alert_seconds and alarm == alarm_active and outage == outage_seconds:
		return
	if alarm and not alarm_active:
		status_back.color = C.HUD_PANEL.lerp(Color.RED, C.FLASH_ALPHA)
		create_tween().tween_property(status_back, "color", C.HUD_PANEL, C.FLASH_SECONDS)
	alert_seconds = seconds
	alarm_active = alarm
	outage_seconds = outage
	for row in status_rows:
		row.hide()
		row.queue_free()
	status_rows.clear()
	var items := {}
	if seconds > 0:
		items[tr("hud.alert") % seconds] = C.PULSE
	if alarm:
		items[tr("hud.alarm")] = C.ENEMY
	if outage > 0:
		items[tr("hud.outage") % outage] = C.MARK
	status_back.visible = not items.is_empty()
	if items.is_empty():
		return
	var x := C.FRAME
	var y := status_back.position.y + (C.CELL - C.SMALL) / 2
	for message in items:
		var row := Text.write(self, message, Vector2(x, y), C.SMALL, items[message])
		var span := Text.width(message, C.SMALL)
		var edge := Vector2.DOWN * (C.CELL+C.SMALL)/2
		line(row,[edge,edge+Vector2.RIGHT*span],items[message],C.EDGE)
		status_rows.append(row)
		x += span + C.STATUS_GAP
	var center := status_back.get_rect().get_center().x
	status_back.size.x = x - C.STATUS_GAP + C.FRAME
	status_back.position.x = center - status_back.size.x / 2
	for row in status_rows:
		row.position.x += status_back.position.x

func keycaps(row: Node2D, caption: String, keys: Array) -> void:
	# 和字形使用同一个缩放坐标系，长键名压缩时底板随字一起缩放。
	var start := 0
	for key in keys:
		var index := caption.find(key,start)
		var x := Text.width(caption.left(index),C.BAR_TYPE)
		var cap := ColorRect.new()
		cap.color = C.KEYCAP
		cap.position = Vector2(x-C.BEVEL,-C.EDGE)
		cap.size = Vector2(Text.width(key,C.BAR_TYPE)+C.FRAME,C.LEGEND_HEIGHT)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.show_behind_parent = true
		row.add_child(cap)
		start = index + key.length()

func hints(size: Vector2, delay_ms: int, settings, device: int, frozen: bool) -> void:
	for row in [shortcuts, clock, pause_hint]:
		if row:
			row.queue_free()
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	if device == C.TOUCH:
		shortcuts = Text.write(self, tr("touch.keys"), Vector2(C.CELL, bottom), h, C.PAPER, false, size.x - C.HOTKEY_PAD)
	else:
		var names := [settings.movement(device), settings.label("run", device),
			settings.label("crouch", device), settings.label("tablet", device), settings.label("pin", device)]
		var keys := tr("input.controls") % names
		shortcuts = Text.write(self, keys, Vector2(C.CELL, bottom), h, C.PAPER, false, size.x - C.HOTKEY_PAD)
		keycaps(shortcuts,keys,names)
	var key: String = settings.label("tablet", device)
	var time := tr("hud.live") % key if delay_ms == 0 else tr("hud.clock") % [key, delay_ms / C.MS_PER_SECOND]
	if frozen:
		time = key + "   " + tr("replay.frozen")
	clock = Text.write(self, time, Vector2(size.x - C.CLOCK_PAD, top), h, C.CYAN, false, C.CLOCK_PAD - C.CELL)
	keycaps(clock,time,[settings.label("tablet",device)])
	var button := tr("input.padpause") if device == C.PAD else tr("input.esc")
	if device == C.TOUCH:
		button = tr("touch.tap")
	pause_hint = Text.write(self, tr("input.pause") % button, Vector2(size.x - C.CLOCK_PAD - C.HUD_PAUSE_PAD, top), h, C.PAPER, false, C.PAUSE_HIT.size.x - C.FRAME * 4)
	keycaps(pause_hint,tr("input.pause") % button,[button])

func show_saves(progress) -> void:
	if save_label:
		save_label.queue_free()
	var count := 0
	for point in range(1, C.CHECKPOINTS + 1):
		count += int(progress.has_slot(progress.stage, point))
	var text := tr("hud.no_save") if progress.practice else tr("hud.save") % [count, C.CHECKPOINTS]
	var at := C.SCREEN - Vector2(C.LEGEND_PAD, (C.CELL + C.BAR_TYPE) / 2)
	save_label = Text.write(self, text, at, C.BAR_TYPE, C.PAD_INK)

func activate(checkpoint: int) -> void:
	var pad := pads[checkpoint - 1]
	pad.default_color = C.CYAN
	for tick in pad.get_children():
		tick.default_color = C.CYAN

func ray(origin: Vector2, end: Vector2) -> Vector2:
	wall_query.from = origin
	wall_query.to = end
	var hit := get_world_2d().direct_space_state.intersect_ray(wall_query)
	return hit.get("position", end)

func can_player_see(guard_like) -> bool:
	if not clear_sight[guard_like]:
		return false
	if vision_mode == C.OCCLUSION_ONLY:
		return true
	var offset: Vector2 = guard_like.position - runner.position
	var distance := offset.length()
	if distance <= C.NEAR_VISION:
		return true
	if distance > C.LIGHT_RANGE:
		return false
	var angle := absf(runner.transform.x.angle_to(offset))
	return angle <= C.LIGHT_ANGLE / 2 or is_equal_approx(angle, C.LIGHT_ANGLE / 2)

func cone(pivot: Node2D, beam: Polygon2D, pose: Transform2D, angle: float, reach: float) -> void:
	pivot.transform = pose
	var vertices := PackedVector2Array([Vector2.ZERO])
	var colors := PackedColorArray([Color.WHITE])
	var inverse := pose.inverse()
	var space := get_world_2d().direct_space_state
	wall_query.from = pose.origin
	for i in C.RAYS + 1:
		var dir := Vector2.from_angle(angle * i / C.RAYS - angle / 2)
		var end := pose * (dir * reach)
		wall_query.to = end
		var point: Vector2 = inverse * space.intersect_ray(wall_query).get("position", end)
		vertices.append(point)
		colors.append(Color(Color.WHITE, lerpf(1.0, C.FALLOFF, point.length() / reach)))
	beam.polygon = vertices
	beam.vertex_colors = colors
	var edge: Line2D = beam.get_child(0)
	edge.points = vertices
	edge.self_modulate.a = beam.self_modulate.a

func set_posture(pace: float) -> void:
	set_noise(pace)
	if pace != C.RUN:
		clear_trail()
	var crouching := pace == C.CROUCH
	if crouching == dashed_rim.visible:
		return
	solid_rim.visible = not crouching
	dashed_rim.visible = crouching
	light_remaining = C.LIGHT_TRANSITION
	if posture_tween:
		posture_tween.kill()
	posture_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var zoom := C.CROUCH_SCALE if crouching else 1.0
	posture_tween.tween_property(player_dot, "scale", Vector2.ONE * zoom, C.CROUCH_TRANSITION)

func set_noise(pace: float) -> void:
	var radius := StepNoise.reach(C.SOUND[pace])
	noise_ring.points = circle(radius, C.NOISE_SEGMENTS)
	noise_ring.default_color = Color(C.ALERT, C.NOISE_ALPHA[pace])
	dashed_circle(noise_dashes, radius + C.BEVEL, C.NOISE_DASHES, C.ALERT, C.THIN)

func pulse_noise() -> void:
	if noise_tween:
		noise_tween.kill()
	noise_ring.scale = Vector2.ONE * C.NOISE_PULSE
	noise_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	noise_tween.tween_property(noise_ring, "scale", Vector2.ONE, C.NOISE_SECONDS)

func clear_trail() -> void:
	trail_positions.clear()
	for ghost in trail:
		ghost.hide()

func run_trail(before: Vector2, here: Vector2) -> void:
	# 0.06 秒不是整数物理帧，在真实路径的相邻采样点间插值。
	if trail_positions.is_empty():
		trail_positions.append(before)
	trail_positions.push_front(here)
	if trail_positions.size() > ceili(C.TRAIL_INTERVAL_TICKS * trail.size()) + 1:
		trail_positions.pop_back()
	for i in trail.size():
		var age := (i + 1) * C.TRAIL_INTERVAL_TICKS
		if ceili(age) < trail_positions.size():
			trail[i].position = trail_positions[floori(age)].lerp(trail_positions[ceili(age)], age - floori(age))
			trail[i].scale.x = player_dot.facing
			trail[i].show()

func show_player(pose: Transform2D, held: bool, progress: float) -> void:
	# 蹲行仅降低亮度，照亮的范围与 can_player_see 一致。
	if light_remaining > 0:
		crouch_mix = lerpf(crouch_mix, float(dashed_rim.visible), minf(1.0, C.DT / light_remaining))
		light_remaining -= C.DT
	light.self_modulate.a = lerpf(1.0, C.CROUCH_LIGHT_ALPHA, crouch_mix)
	player_dot.pose(pose, runner.position.distance_to(pose.origin), dashed_rim.visible)
	if runner.transform != pose or light.polygon.is_empty():
		cone(runner, light, pose, C.LIGHT_ANGLE, C.LIGHT_RANGE)
	else:
		light.get_child(0).self_modulate.a = light.self_modulate.a
	noise_ring.position = pose.origin
	arrest.visible = held
	if held:
		clear_trail()
		arrest.position = pose.origin
		arrest.scale = Vector2.ONE * lerpf(C.ARREST_START, C.RING, progress)

func show_guard(id: int, pose: Transform2D, seen: bool, sighted: bool, scan: bool, level: int, calling := false) -> void:
	if seen:
		var distance := enemies[id].position.distance_to(pose.origin) if runner and enemies[id].visible else 0.0
		patrols[id].pose(pose, distance, false, calling and runner != null)
	enemies[id].visible = seen
	enemies[id].transform = pose
	sights[id].visible = sighted
	var reach := C.VIEW_RANGE
	if level == AlertHistory.NORMAL:
		sights[id].modulate = C.FEED_CONE if runner == null else C.ALERT
	else:
		sights[id].modulate = C.ALERT_CONE_HISTORY if runner == null else C.ALERT_CONE
		reach *= C.ALERT_VIEW
	if scan and seen and sighted:
		cone(enemies[id], sights[id], pose, C.VIEW_ANGLE, reach)

func mark_at(point: Vector2) -> int:
	var nearest := -1
	var distance := C.PIN_HIT
	for slot in marks:
		var d := minf(point.distance_to(marks[slot]) * scale.x, (point * scale).distance_to(badges[slot]))
		if d <= distance:
			nearest = slot
			distance = d
	return nearest

func badge_position(anchor: Vector2) -> Vector2:
	var margin := Vector2.ONE * C.PIN_HIT
	var offset := C.PIN_OFFSET
	if runner:
		margin.y += C.CELL * 2
		for icon in landmarks:
			if anchor.distance_to(icon) <= C.PAD_RADIUS:
				offset += C.PAD_RADIUS
				break
	var best := Vector2.ZERO
	var clearance := -INF
	for side in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		var p: Vector2 = (anchor + side * offset).clamp(margin, C.SCREEN * scale - margin)
		var gap := p.distance_to(anchor)
		for icon in landmarks:
			gap = minf(gap, p.distance_to(icon) - C.PAD_RADIUS)
		# 仅在落笔时避开平板已经画出的历史影像。实况路标不查询守卫位置。
		if scale.x == C.TABLET_SCALE:
			for enemy in enemies:
				if enemy.visible:
					gap = minf(gap, p.distance_to(enemy.position * scale))
		for other in badges.values():
			gap = minf(gap, p.distance_to(other))
		for point in marks.values():
			gap = minf(gap, p.distance_to(point * scale))
		if gap > clearance:
			best = p
			clearance = gap
	return best

func show_marks(points: Dictionary[int, Vector2], hot := -1) -> void:
	if points != marks:
		marks = points
		badges.clear()
	for child in mark_layer.get_children():
		child.free()
	for slot in marks:
		var anchor := marks[slot] * scale
		var ink := C.PULSE if slot == hot else C.PIN_INK
		if not badges.has(slot):
			badges[slot] = badge_position(anchor)
		var center := badges[slot]
		var start := anchor.move_toward(center, C.PIN_RADIUS)
		line(mark_layer, [start, center], C.FRAME_INK, C.BEVEL)
		line(mark_layer, [start, center], ink, C.EDGE)
		line(mark_layer, circle(C.PIN_RADIUS), C.FRAME_INK, C.BEVEL, true).position = anchor
		line(mark_layer, circle(C.PIN_RADIUS), ink, C.EDGE, true).position = anchor
		var badge := Polygon2D.new()
		badge.position = center
		badge.polygon = PackedVector2Array(C.PIN_BADGE)
		badge.color = ink
		mark_layer.add_child(badge)
		line(badge, badge.polygon, C.FRAME_INK, C.EDGE, true)
		Text.write(badge, C.PIN_NAMES[slot], Vector2.UP * C.PIN_TYPE / 2, C.PIN_TYPE, C.FRAME_INK, true, INF, C.HEAD_PEN)

func archive_icon(at: Vector2) -> Node2D:
	var icon := Node2D.new()
	add_child(icon)
	icon.position = at
	var r := C.ARCHIVE_RADIUS
	glow(icon, Vector2.ZERO, C.CELL, Color(C.ARCHIVE_INK, C.WASH_ALPHA))
	var outline := PackedVector2Array([Vector2.UP * r, Vector2.RIGHT * r, Vector2.DOWN * r, Vector2.LEFT * r])
	line(icon, outline, C.FRAME_INK, C.BEVEL, true)
	line(icon, outline, C.ARCHIVE_INK, C.EDGE, true)
	line(icon, [Vector2.LEFT * C.BEVEL, Vector2.RIGHT * C.BEVEL], C.PAPER, C.EDGE)
	return icon
