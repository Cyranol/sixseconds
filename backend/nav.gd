extends RefCounted

const C := preload("res://config.gd")
var grid := AStarGrid2D.new()
var walls: Array[Rect2] = []
var checkpoints: Array[Vector2] = []
var glare: Array[Rect2] = []
var lanes: Dictionary[Rect2, float] = {}
var spawn: Vector2
var goal: Vector2
var archive := Vector2.ZERO
var links: Array[Vector2] = []

static func center(cell: Vector2i) -> Vector2:
	return Vector2(cell) * C.CELL + C.CENTER

static func area(rect: Array) -> Rect2:
	return Rect2(Vector2(rect[0], rect[1]) * C.CELL, Vector2(rect[2], rect[3]) * C.CELL)

func speed_at(point: Vector2) -> float:
	for lane in lanes:
		if lane.has_point(point):
			return lanes[lane]
	return 1.0

func reachable(start: Vector2i, end: Vector2i) -> bool:
	return grid.is_in_boundsv(end) and not grid.is_point_solid(end) and not grid.get_id_path(start, end).is_empty()

func crosses_wall(a: Vector2, b: Vector2) -> bool:
	for wall in walls:
		var bounds := wall.grow(C.RADIUS)
		var lo := bounds.position
		var hi := bounds.end
		var corners := [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
		for i in corners.size():
			if Geometry2D.segment_intersects_segment(a, b, corners[i - 1], corners[i]) != null:
				return true
	return false

func build(data: Dictionary) -> String:
	if not data.has_all(["size", "walls", "spawn", "goal", "guards", "checkpoints", "glare", "delay_ms", "name", "blackout_seconds", "blackout_checkpoint", "tablet_once"]):
		return tr("error.data")
	grid.region = Rect2i(0, 0, data.size.w, data.size.h)
	grid.cell_size = Vector2.ONE * C.CELL
	grid.offset = C.CENTER
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for w in data.walls:
		grid.fill_solid_region(Rect2i(w[0], w[1], w[2], w[3]))
		walls.append(area(w))
	for zone in data.glare:
		glare.append(area(zone))
	for kind in C.FLOOR_SPEED:
		for zone in data.get(kind, []):
			lanes[area(zone)] = C.FLOOR_SPEED[kind]
	var start := Vector2i(data.spawn.x, data.spawn.y)
	var end := Vector2i(data.goal.x, data.goal.y)
	if not grid.is_in_boundsv(start) or grid.is_point_solid(start):
		return tr("error.spawn")
	if not reachable(start, end):
		return tr("error.goal")
	spawn = center(start)
	goal = center(end)
	if data.checkpoints.size() != C.CHECKPOINTS:
		return tr("error.count")
	for p in data.checkpoints:
		var cell := Vector2i(p[0], p[1])
		if not reachable(start, cell) or checkpoints.has(center(cell)):
			return tr("error.pad")
		checkpoints.append(center(cell))
	if data.has("archive"):
		var cell := Vector2i(data.archive[0], data.archive[1])
		archive = center(cell)
		if not reachable(start, cell) or archive in [spawn, goal] or checkpoints.has(archive):
			return tr("error.point") % cell
	if data.has("link"):
		if data.link.size() != 2:
			return tr("error.data")
		for p in data.link:
			var cell := Vector2i(p[0], p[1])
			var at := center(cell)
			if not reachable(start, cell) or links.has(at) or checkpoints.has(at) or at in [goal,spawn,archive]:
				return tr("error.point") % cell
			links.append(at)
	if data.guards.is_empty():
		return tr("error.guards")
	for entry in data.guards:
		var sentry: bool = entry.get("sentry", false)
		if sentry and entry.waypoints.size() != 1:
			return tr("error.sentry_count")
		if (not sentry and entry.waypoints.size() < 2) or entry.dwell.size() != entry.waypoints.size():
			return tr("error.path")
		if sentry:
			var post := Vector2i(entry.waypoints[0][0], entry.waypoints[0][1])
			if not entry.has("facing"):
				push_warning(tr("warning.sentry_facing") % str(post))
			if not grid.is_in_boundsv(post) or grid.is_point_solid(post):
				return tr("error.point") % str(post)
			var open_sides := 0
			for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var neighbor: Vector2i = post + direction
				if grid.is_in_boundsv(neighbor) and not grid.is_point_solid(neighbor):
					open_sides += 1
			if open_sides < C.SENTRY_OPEN_SIDES:
				return tr("error.sentry_sides") % str(post)
			continue
		var previous: Vector2
		for i in entry.waypoints.size():
			var point: Array = entry.waypoints[i]
			var cell := Vector2i(point[0], point[1])
			if not reachable(start, cell):
				return tr("error.point") % cell
			if i > 0 and crosses_wall(previous, center(cell)):
				return tr("error.wall") % cell
			previous = center(cell)
	return ""

func distance(from: Vector2, to: Vector2) -> float:
	var path := grid.get_point_path(Vector2i(from / C.CELL), Vector2i(to / C.CELL))
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length
