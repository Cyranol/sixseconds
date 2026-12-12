extends Node2D

const C := preload("res://scripts/config.gd")
const Text := preload("res://scripts/lettering.gd")
const Nav := preload("res://scripts/nav.gd")
const Deck := preload("res://scripts/deck.gd")
const AlertHistory := preload("res://scripts/alert_history.gd")
var runner: Node2D
var vision_mode := C.VISION_MODE
var clear_sight: Dictionary[RefCounted, bool] = {}
var enemies: Array[Node2D] = []
var light: Polygon2D
var player_dot: Polygon2D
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
var marks: Array[Vector2] = []
var pads: Array[Line2D] = []
var shortcuts: Node2D
var clock: Node2D
var pause_hint: Node2D
var posture_labels: Dictionary[float, Node2D] = {}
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

func plan_wall(area: Rect2) -> void:
	box(area.grow(-C.THIN), C.PLAN_WALL)
	box(Rect2(area.position + Vector2.ONE * C.THIN, Vector2(area.size.x - C.THIN * 2, C.THIN)), C.PLAN_LINE)

func actor(ink: Color, beam: Polygon2D, zoom: float) -> Node2D:
	var pivot := Node2D.new()
	add_child(pivot)
	pivot.add_child(beam)
	var r := C.RADIUS * zoom
	glow(pivot, Vector2.ZERO, r * C.ACTOR_GLOW, Color(ink, C.LAMP_WASH))
	var dot := Polygon2D.new()
	dot.polygon = circle(r)
	dot.color = ink
	pivot.add_child(dot)
	line(dot, circle(r), C.FRAME_INK, C.EDGE, true)
	var rim := line(dot, circle(r * C.RING), ink, C.THIN * zoom, true)
	if beam == light:
		player_dot = dot
		solid_rim = rim
		dashed_rim = Node2D.new()
		dot.add_child(dashed_rim)
		dashed_circle(dashed_rim, r * C.RING, C.CROUCH_DASHES, ink, C.EDGE)
		dashed_rim.hide()
	var tip := Polygon2D.new()
	tip.polygon = PackedVector2Array([Vector2(r, -r / 2), Vector2(r * C.POINTER, 0), Vector2(r, r / 2)])
	tip.color = ink
	dot.add_child(tip)
	return pivot

func hearing_ring(pivot: Node2D, zoom: float) -> void:
	var radius := C.HEARING * C.DOG_HEARING_MULTIPLIER
	var ink := Color(C.DOG_INK, C.DOG_RING_ALPHA)
	line(pivot, circle(radius), ink, C.DOG_RING_WIDTH * zoom, true)
	for i in C.DOG_TICKS:
		var axis := Vector2.from_angle(TAU * i / C.DOG_TICKS)
		line(pivot, [axis * (radius - C.DOG_TICK_LENGTH), axis * radius], ink, C.EDGE * zoom)

func build(size: Vector2, nav: Nav, tablet: bool, guards: Array) -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	if tablet:
		box(bounds.grow(C.FRAME),C.FRAME_INK)
		plate(bounds.grow(C.BEVEL),C.PANEL,C.CYAN)
	box(bounds, C.PANEL if tablet else C.FLOOR)
	glow(self,size/2,size.x/2,C.FLOOR_GLOW)
	if tablet:
		for x in range(0, int(size.x), int(C.CELL)):
			box(Rect2(x, 0, C.THIN, size.y), C.SCAN_GRID)
		for y in range(0, int(size.y), int(C.CELL)):
			box(Rect2(0, y, size.x, C.THIN), C.SCAN_GRID)
	else:
		add_child(Deck.new(size, nav.walls))
		var start := nav.spawn + Vector2.DOWN * C.CELL - Vector2.RIGHT * C.BRAND_BARS * C.BRAND_STEP / 2
		for i in C.BRAND_BARS:
			var p := start + Vector2.RIGHT * i * C.BRAND_STEP
			line(self, [p + Vector2.DOWN * C.SMALL, p + Vector2.RIGHT * C.BRAND_STEP], C.DECK_STAMP, C.BEVEL)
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
		for area in nav.walls:
			plan_wall(area)
		corners(bounds.grow(C.BEVEL), C.CYAN, C.SCREEN_RIM, C.BEVEL)
	else:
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
		box(gate,Color(C.EXIT_INK,C.LAMP_WASH))
		corners(gate,C.EXIT_INK,C.BRACKET_SIZE)
		arrow(nav.goal, r * C.EXIT_ARROW)
		noise_ring = line(self, [], C.ALERT, C.NOISE_WIDTH, true)
		noise_dashes = Node2D.new()
		noise_ring.add_child(noise_dashes)
		noise_dashes.hide()
		set_noise(C.WALK)
		for alpha in C.TRAIL_ALPHA:
			var ghost := Polygon2D.new()
			ghost.polygon = circle(C.RADIUS)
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
		var enemy := actor(C.DOG_INK if guard.dog else color, sight, zoom)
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
		runner = actor(C.PLAYER, light, 1.0)
		runner.z_index = C.PLAYER_Z
		arrest = line(self, circle(C.RADIUS), C.ENEMY, C.EDGE, true)
		arrest.z_index = C.PLAYER_Z
		arrest.hide()

func arrow(at: Vector2, r: float) -> void:
	line(self, [Vector2(-r, 0), Vector2(r, 0)], C.EXIT_INK, C.EDGE).position = at
	line(self, [Vector2(0, -r), Vector2(r, 0), Vector2(0, r)], C.EXIT_INK, C.EDGE).position = at

func posture_label(key: String, at: Vector2, pace: float, ink: Color) -> void:
	var row := Text.write(self,tr(key),at,C.BAR_TYPE,ink)
	posture_labels[pace] = row
	for i in C.GAIT_PIPS[pace]:
		var foot := Vector2(-C.FRAME-i*C.GAIT_BAR_STEP,C.BAR_TYPE-C.EDGE)
		line(row,[foot,foot-Vector2.DOWN*(C.BAR_TYPE-C.GAIT_BAR_STEP*(i+1))],ink,C.GAIT_BAR_WIDTH)

func signs(size: Vector2, data: Dictionary, stage: int) -> void:
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	for y in [0, size.y - C.CELL]:
		box(Rect2(0, y, size.x, C.CELL), C.FRAME_INK)
	for y in [C.CELL-C.THIN,size.y-C.CELL]:
		box(Rect2(0,y,size.x,C.THIN),C.RULE)
	var step := (C.STAGE_PAD-C.CELL*2)/C.STAGES
	for i in C.STAGES:
		box(Rect2(C.CELL+i*step,C.CELL-C.EDGE,step-C.PROGRESS_GAP,C.EDGE),C.CYAN if i < stage else C.RULE)
	for x in [C.STAGE_PAD-C.CELL/2,size.x-C.CLOCK_PAD-C.CELL/2]:
		box(Rect2(x,top,C.THIN,h),C.RULE)
	Text.write(self, tr("menu.floor") % [stage, C.STAGES], Vector2(C.CELL, top), h, C.CYAN)
	Text.write(self, tr(data.name), Vector2(C.STAGE_PAD, top), h, C.PAPER)
	var badge := Vector2(C.STAGE_PAD, C.CELL + top)
	var badge_width := Text.width(tr("hud.stand"),h) + C.CELL + C.NOTCH
	plate(Rect2(C.STAGE_PAD-C.CELL,C.CELL,badge_width,C.CELL),C.HUD_PANEL,C.RULE)
	posture_label("hud.stand",badge,C.WALK,C.PLAYER)
	posture_label("hud.crouch",badge,C.CROUCH,C.CYAN)
	posture_label("hud.run",badge,C.RUN,C.MARK)
	show_posture(C.WALK)
	var info := ""
	if data.blackout_seconds > 0:
		info = tr("hud.blackout") % [data.blackout_checkpoint, data.blackout_seconds]
	elif not data.glare.is_empty():
		info = tr("hud.glare")
	elif data.tablet_once:
		info = tr("hud.once")
	elif stage == C.FIRST_STAGE + 1:
		info = tr("hud.lesson")
	for guard in data.guards:
		if guard.dog:
			info = tr("hud.dog") % C.DOG_HEARING_MULTIPLIER
	if not info.is_empty():
		Text.write(self, info, Vector2(size.x / 2, top), h, C.MARK, true)
	status_back = box(Rect2(size.x / 2, C.CELL, 0, C.CELL), C.HUD_PANEL)
	status_back.hide()
	Text.write(self, tr("hud.save"), Vector2(size.x - C.LEGEND_PAD, bottom), h, C.PAD_INK)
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

func show_posture(pace: float) -> void:
	for key in posture_labels:
		posture_labels[key].visible = key == pace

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

func hints(size: Vector2, delay_ms: int, settings, device: int) -> void:
	for row in [shortcuts, clock, pause_hint]:
		if row:
			row.queue_free()
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	var names := [settings.movement(device), settings.label("run", device),
		settings.label("crouch", device), settings.label("tablet", device), settings.label("pin", device)]
	var keys := tr("input.controls") % names
	shortcuts = Text.write(self, keys, Vector2(C.CELL, bottom), h, C.PAPER, false, size.x - C.HOTKEY_PAD)
	keycaps(shortcuts,keys,names)
	var key: String = settings.label("tablet", device)
	var time := tr("hud.live") % key if delay_ms == 0 else tr("hud.clock") % [key, delay_ms / C.MS_PER_SECOND]
	clock = Text.write(self, time, Vector2(size.x - C.CLOCK_PAD, top), h, C.CYAN, false, C.CLOCK_PAD - C.CELL)
	keycaps(clock,time,[settings.label("tablet",device)])
	var button := tr("input.padpause") if device == C.PAD else tr("input.esc")
	pause_hint = Text.write(self, tr("input.pause") % button, Vector2(size.x - C.CLOCK_PAD - C.HUD_PAUSE_PAD, top), h, C.MUTED)
	keycaps(pause_hint,tr("input.pause") % button,[button])

func activate(checkpoint: int) -> void:
	for i in checkpoint:
		pads[i].default_color = C.CYAN
		for tick in pads[i].get_children():
			tick.default_color = C.CYAN

func ray(origin: Vector2, end: Vector2) -> Vector2:
	var query := PhysicsRayQueryParameters2D.create(origin, end, C.WALL_LAYER)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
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
	for i in C.RAYS + 1:
		var dir := Vector2.from_angle(angle * i / C.RAYS - angle / 2)
		var point := inverse * ray(pose.origin, pose * (dir * reach))
		vertices.append(point)
		colors.append(Color(Color.WHITE, lerpf(1.0, C.FALLOFF, point.length() / reach)))
	beam.polygon = vertices
	beam.vertex_colors = colors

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
	var radius: float = C.SOUND[pace]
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
			trail[i].show()

func show_player(pose: Transform2D, held: bool, progress: float) -> void:
	# 只插值绘制参数，玩家视野判定和碰撞体仍使用原始尺寸。
	if light_remaining > 0:
		crouch_mix = lerpf(crouch_mix, float(dashed_rim.visible), minf(1.0, C.DT / light_remaining))
		light_remaining -= C.DT
	var angle := lerpf(C.LIGHT_ANGLE, C.CROUCH_ANGLE, crouch_mix)
	var reach := lerpf(C.LIGHT_RANGE, C.CROUCH_RANGE, crouch_mix)
	light.self_modulate.a = lerpf(1.0, C.CROUCH_LIGHT_ALPHA, crouch_mix)
	cone(runner, light, pose, angle, reach)
	noise_ring.position = pose.origin
	arrest.visible = held
	if held:
		clear_trail()
		arrest.position = pose.origin
		arrest.scale = Vector2.ONE * lerpf(C.ARREST_START, C.RING, progress)

func show_guard(id: int, pose: Transform2D, seen: bool, sighted: bool, scan: bool, level: int) -> void:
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

func mark(point: Vector2) -> void:
	if marks.size() >= C.MAX_MARKS:
		return
	marks.append(point)
	var pin := line(self, circle(C.RADIUS * C.POINTER), C.MARK, C.BEVEL, true)
	pin.position = point
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		line(pin, [-axis * C.RADIUS, axis * C.RADIUS], C.MARK, C.EDGE)

func archive_icon(at: Vector2) -> Node2D:
	var icon := Node2D.new()
	add_child(icon)
	icon.position = at
	var r := C.ARCHIVE_RADIUS
	glow(icon, Vector2.ZERO, C.CELL, Color(C.ARCHIVE_INK, C.WASH_ALPHA))
	line(icon, [Vector2.UP * r, Vector2.RIGHT * r, Vector2.DOWN * r, Vector2.LEFT * r], C.ARCHIVE_INK, C.EDGE, true)
	line(icon, [Vector2.LEFT * C.BEVEL, Vector2.RIGHT * C.BEVEL], C.PAPER, C.EDGE)
	return icon
