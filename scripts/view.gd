extends Node2D

const C := preload("res://scripts/config.gd")
const Text := preload("res://scripts/lettering.gd")
const Nav := preload("res://scripts/nav.gd")
var runner: Node2D
var vision_mode := C.VISION_MODE
var clear_sight: Dictionary[RefCounted, bool] = {}
var enemies: Array[Node2D] = []
var light: Polygon2D
var sights: Array[Polygon2D] = []
var arrest: Line2D
var marks: Array[Vector2] = []
var pads: Array[Line2D] = []
var shortcuts: Node2D
var clock: Node2D
var pause_hint: Node2D

func box(area: Rect2, ink: Color) -> void:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = ink
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

func line(parent: Node, points: PackedVector2Array, ink: Color, width: float, closed := false) -> Line2D:
	var stroke := Line2D.new()
	stroke.points = points
	stroke.default_color = ink
	stroke.width = width
	stroke.closed = closed
	stroke.antialiased = true
	parent.add_child(stroke)
	return stroke

func circle(radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in C.SEGMENTS:
		points.append(Vector2.from_angle(TAU * i / C.SEGMENTS) * radius)
	return points

func wall(area: Rect2, tablet: bool) -> void:
	if tablet:
		box(area.grow(-C.THIN), C.PLAN_WALL)
		return
	box(Rect2(area.position + Vector2.DOWN * C.BEVEL, area.size), C.SHADE)
	box(area, C.WALL_SIDE)
	box(Rect2(area.position, area.size - Vector2.DOWN * C.BEVEL), C.WALL)
	box(Rect2(area.position, Vector2(area.size.x, C.EDGE)), C.WALL_TOP)

func actor(ink: Color, beam: Polygon2D, zoom: float) -> Node2D:
	var pivot := Node2D.new()
	add_child(pivot)
	pivot.add_child(beam)
	var r := C.RADIUS * zoom
	var dot := Polygon2D.new()
	dot.polygon = circle(r)
	dot.color = ink
	pivot.add_child(dot)
	line(pivot, circle(r), C.FRAME_INK, C.EDGE, true)
	line(pivot, circle(r * C.RING), ink, C.THIN * zoom, true)
	var tip := Polygon2D.new()
	tip.polygon = PackedVector2Array([Vector2(r, -r / 2), Vector2(r * C.POINTER, 0), Vector2(r, r / 2)])
	tip.color = ink
	pivot.add_child(tip)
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
		var border := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
		line(self, border, C.FRAME_INK, C.FRAME * 2, true)
		line(self, border, C.CYAN, C.EDGE, true)
	box(bounds, C.PANEL if tablet else C.FLOOR)
	var ink := C.SCAN_GRID if tablet else C.GRID
	for x in range(0, int(size.x), int(C.CELL)):
		box(Rect2(x, 0, C.THIN, size.y), ink)
	for y in range(0, int(size.y), int(C.CELL)):
		box(Rect2(0, y, size.x, C.THIN), ink)
	for zone in nav.glare:
		box(zone, C.GLARE_FILL)
		line(self, [zone.position, Vector2(zone.end.x, zone.position.y), zone.end, Vector2(zone.position.x, zone.end.y)], C.GLARE_EDGE, C.EDGE, true)
	for area in nav.walls:
		wall(area, tablet)
	if not tablet:
		for i in nav.checkpoints.size():
			var pad := line(self, circle(C.PAD_RADIUS), C.PAD_INK, C.EDGE, true)
			pad.position = nav.checkpoints[i]
			pads.append(pad)
			Text.write(self, tr("hud.number") % (i + 1), pad.position - Vector2.DOWN * C.BAR_TYPE / 2, C.BAR_TYPE, C.PAPER, true)
		var r := C.PAD_RADIUS
		line(self, [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)], C.EXIT_INK, C.EDGE, true).position = nav.goal
		arrow(nav.goal, r * C.EXIT_ARROW)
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
		arrest = line(self, circle(C.RADIUS), C.ENEMY, C.EDGE, true)
		arrest.hide()

func arrow(at: Vector2, r: float) -> void:
	line(self, [Vector2(-r, 0), Vector2(r, 0)], C.EXIT_INK, C.EDGE).position = at
	line(self, [Vector2(0, -r), Vector2(r, 0), Vector2(0, r)], C.EXIT_INK, C.EDGE).position = at

func signs(size: Vector2, data: Dictionary, stage: int) -> void:
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	for y in [0, size.y - C.CELL]:
		box(Rect2(0, y, size.x, C.CELL), C.FRAME_INK)
	Text.write(self, tr("menu.floor") % [stage, C.STAGES], Vector2(C.CELL, top), h, C.CYAN)
	Text.write(self, tr(data.name), Vector2(C.STAGE_PAD, top), h, C.PAPER)
	var info := ""
	if data.blackout_seconds > 0:
		info = tr("hud.blackout") % [data.blackout_checkpoint, data.blackout_seconds]
	elif not data.glare.is_empty():
		info = tr("hud.glare")
	elif data.tablet_once:
		info = tr("hud.once")
	for guard in data.guards:
		if guard.dog:
			info = tr("hud.dog") % C.DOG_HEARING_MULTIPLIER
	if not info.is_empty():
		Text.write(self, info, Vector2(size.x / 2, top), h, C.MARK, true)
	Text.write(self, tr("hud.save"), Vector2(size.x - C.LEGEND_PAD, bottom), h, C.PAD_INK)
	arrow(Vector2(size.x - C.EXIT_PAD, bottom + h / 2), h / 2)
	Text.write(self, tr("hud.exit"), Vector2(size.x - C.EXIT_PAD + C.CELL, bottom), h, C.EXIT_INK)

func hints(size: Vector2, delay_ms: int, settings, device: int) -> void:
	for row in [shortcuts, clock, pause_hint]:
		if row:
			row.queue_free()
	var h := C.BAR_TYPE
	var top := (C.CELL - h) / 2
	var bottom := size.y - C.CELL + top
	var keys := tr("input.controls") % [settings.movement(device), settings.label("run", device),
		settings.label("crouch", device), settings.label("tablet", device), settings.label("pin", device)]
	shortcuts = Text.write(self, keys, Vector2(C.CELL, bottom), h, C.PAPER, false, size.x - C.HOTKEY_PAD)
	var time := tr("hud.clock") % [settings.label("tablet", device), delay_ms / C.MS_PER_SECOND]
	clock = Text.write(self, time, Vector2(size.x - C.CLOCK_PAD, top), h, C.CYAN, false, C.CLOCK_PAD - C.CELL)
	var button := tr("input.padpause") if device == C.PAD else tr("input.esc")
	pause_hint = Text.write(self, tr("input.pause") % button, Vector2(size.x - C.CLOCK_PAD - C.HUD_PAUSE_PAD, top), h, C.MUTED)

func activate(checkpoint: int) -> void:
	for i in checkpoint:
		pads[i].default_color = C.CYAN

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

func show_player(pose: Transform2D, held: bool, progress: float) -> void:
	cone(runner, light, pose, C.LIGHT_ANGLE, C.LIGHT_RANGE)
	arrest.visible = held
	if held:
		arrest.position = pose.origin
		arrest.scale = Vector2.ONE * lerpf(C.ARREST_START, C.RING, progress)

func show_guard(id: int, pose: Transform2D, seen: bool, sighted: bool, scan: bool) -> void:
	enemies[id].visible = seen
	enemies[id].transform = pose
	if not scan:
		return
	sights[id].visible = sighted
	if seen and sighted:
		cone(enemies[id], sights[id], pose, C.VIEW_ANGLE, C.VIEW_RANGE)

func mark(point: Vector2) -> void:
	if marks.size() >= C.MAX_MARKS:
		return
	marks.append(point)
	var pin := line(self, circle(C.RADIUS * C.POINTER), C.MARK, C.BEVEL, true)
	pin.position = point
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		line(pin, [-axis * C.RADIUS, axis * C.RADIUS], C.MARK, C.EDGE)
