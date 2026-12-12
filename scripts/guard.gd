extends RefCounted

const C := preload("res://scripts/config.gd")
const State := preload("res://scripts/guard_state.gd")
const StepNoise := preload("res://scripts/noise.gd")

var state := State.new()
var position: Vector2
var facing: Vector2
var grid: AStarGrid2D
var points: Array[Vector2] = []
var dwell: Array
var base_speed: float
var alerted := false
var speed: float:
	get: return base_speed * C.ALERT_SPEED if alerted else base_speed
var chase_speed: float:
	get: return C.CHASE * C.ALERT_SPEED if alerted else C.CHASE
var view_range: float:
	get: return C.VIEW_RANGE * C.ALERT_VIEW if alerted else C.VIEW_RANGE
var index := 1
var stride := 1
var wait := 0
var turn := 0.0
var dog: bool
var sentry: bool
var base_facing: float
var sweep: float
var _sweep_phase := 0.0
var glare: Array[Rect2]
var last_target: Vector2
var scan_facing: Vector2
var lured := false
var following_echo := false

func _init(data: Dictionary, navigation: AStarGrid2D, zones: Array[Rect2] = []) -> void:
	grid = navigation
	dog = data.get("dog", false)
	sentry = data.get("sentry", false)
	glare = zones
	for point in data.waypoints:
		points.append(Vector2(point[0], point[1]) * C.CELL + C.CENTER)
	dwell = data.dwell
	base_speed = data.speed * C.CELL
	position = points.front()
	if sentry:
		index = 0
		stride = 0
		base_facing = data.get("facing", C.SENTRY_FACING)
		sweep = data.get("sweep", C.SENTRY_SWEEP)
		facing = Vector2.from_angle(deg_to_rad(base_facing)).normalized()
	else:
		facing = position.direction_to(points[index])

func pose() -> Transform2D:
	return Transform2D(facing.angle(), position)

func walk_to(goal: Vector2, pace: float) -> void:
	var path := grid.get_point_path(Vector2i(position / C.CELL), Vector2i(goal / C.CELL))
	if path.is_empty():
		return
	var target := path[1] if path.size() > 2 else goal
	var offset := position - path[0]
	var route := target - path[0]
	# 入格转弯时先到格心，给身体留出墙角间距。
	if offset.dot(route) <= 0 and not is_zero_approx(offset.cross(route)):
		target = path[0]
	if position != target:
		facing = position.direction_to(target)
		position = position.move_toward(target, pace * C.DT)
		if position.is_equal_approx(target):
			position = target

func patrol() -> void:
	if sentry:
		_sweep_phase += C.DT * deg_to_rad(sweep)
		facing = Vector2.from_angle(deg_to_rad(base_facing) + sin(_sweep_phase) * deg_to_rad(C.SENTRY_SWING))
		return
	if wait > 0:
		wait -= 1
		return
	walk_to(points[index], speed)
	if position == points[index]:
		wait = roundi(dwell[index] * C.HZ)
		if index == 0:
			stride = 1
		elif index == points.size() - 1:
			stride = -1
		index += stride

func has_sight(at: Vector2) -> bool:
	if dog:
		return false
	for zone in glare:
		if zone.has_point(at):
			return false
	return true

func in_cone(offset: Vector2) -> bool:
	return has_sight(position) and offset.length() <= view_range and absf(facing.angle_to(offset)) <= C.VIEW_ANGLE / 2

func valid_target() -> bool:
	var cell := Vector2i(last_target / C.CELL)
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)

func lure(point: Vector2, moving := false) -> void:
	if not StepNoise.heard(position.distance_to(point), C.SOUND[C.RUN], dog):
		return
	# 后续脚步只更新已经在追随回声的调查目标，不能拖延初次转身或抢走真目标。
	if moving and following_echo and state.mode == State.SUSPICIOUS:
		last_target = point
		turn = facing.angle_to(point - position) / (C.TURN_TICKS - state.ticks)
		return
	if moving and following_echo and state.mode == State.LOST and not state.alarm_search:
		last_target = point
		state.ticks = 0
		return
	if state.mode not in [State.PATROL, State.RETURN]:
		return
	following_echo = moving
	wait = 0
	last_target = point
	lured = true
	state.enter(State.SUSPICIOUS)

func investigate(point: Vector2) -> void:
	if state.mode in [State.CHASE, State.ARREST]:
		return
	lured = false
	following_echo = false
	wait = 0
	last_target = point
	state.enter(State.LOST)
	state.alarm_search = true

func _resume_post() -> void:
	if position.distance_to(points[0]) > C.SENTRY_SNAP:
		state.enter(State.RETURN)
		return
	position = points[0]
	_sweep_phase = 0.0
	facing = Vector2.from_angle(deg_to_rad(base_facing))
	state.enter(State.PATROL)

func search() -> void:
	# 赶路不计入原地扫视时间。目标不可达时在当前位置搜索。
	if state.ticks == 0 and position != last_target and valid_target():
		var before := position
		walk_to(last_target, C.SENTRY_LEAVE_SPEED if sentry else speed)
		if before != position:
			return
	if state.ticks == 0:
		scan_facing = facing
	var alarm := state.alarm_search
	var duration := C.SEARCH_TICKS if alarm else C.LOST_TICKS
	facing = scan_facing.rotated(C.SWEEP_ANGLE * sin(TAU * (state.ticks + 1) / duration))
	state.advance(false, false)
	if state.mode == State.PATROL:
		following_echo = false
	if sentry and state.mode == State.PATROL:
		_resume_post()
	elif alarm and state.mode == State.PATROL:
		for i in points.size():
			if position.distance_squared_to(points[i]) < position.distance_squared_to(points[index]):
				index = i

func step(player: Vector2, clear: bool, sound: float) -> bool:
	var offset := player - position
	var sees := clear and in_cone(offset)
	var hears := StepNoise.heard(offset.length(), sound, dog)
	if sees or (hears and not state.alarm_search and (state.mode != State.LOST or state.ticks == 0)):
		last_target = player
	if (lured or following_echo) and (sees or hears):
		last_target = player
		lured = false
		following_echo = false
		if sees:
			state.enter(State.CHASE)
		else:
			state.enter(State.SUSPICIOUS)
	state.sense(sees, hears)
	match state.mode:
		State.PATROL:
			patrol()
		State.SUSPICIOUS:
			if state.ticks == 0:
				turn = facing.angle_to(last_target - position) / C.TURN_TICKS
			facing = facing.rotated(turn)
			sees = clear and in_cone(offset)
			if sees:
				lured = false
				following_echo = false
				last_target = player
		State.CHASE:
			wait = 0
			if offset.length() <= C.CHASE_DISTANCE and valid_target():
				walk_to(last_target, chase_speed)
		State.LOST:
			search()
			return sees
		State.RETURN:
			walk_to(points[0], C.SENTRY_RETURN_SPEED)
			if position.distance_to(points[0]) <= C.SENTRY_SNAP:
				_resume_post()
			return sees
	# 犬可循声开始追击，听觉不重置断视计时。
	var turning := state.mode == State.SUSPICIOUS
	var confirmed := sees or (dog and turning and not lured)
	state.advance(clear and position.distance_to(player) <= C.CONTACT, confirmed, offset.length())
	if lured and state.mode == State.PATROL:
		lured = false
		state.enter(State.LOST)
	elif sentry and turning and state.mode == State.PATROL:
		_resume_post()
	return sees
