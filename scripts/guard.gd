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
var speed: float
var index := 1
var stride := 1
var wait := 0
var turn := 0.0
var dog: bool
var glare: Array[Rect2]
var last_target: Vector2

func _init(data: Dictionary, navigation: AStarGrid2D, zones: Array[Rect2] = []) -> void:
	grid = navigation
	dog = data.get("dog", false)
	glare = zones
	for point in data.waypoints:
		points.append(Vector2(point[0], point[1]) * C.CELL + C.CENTER)
	dwell = data.dwell
	speed = data.speed * C.CELL
	position = points.front()
	facing = position.direction_to(points[index])

func pose() -> Transform2D:
	return Transform2D(facing.angle(), position)

func walk_to(goal: Vector2, pace: float) -> void:
	var path := grid.get_point_path(Vector2i(position / C.CELL), Vector2i(goal / C.CELL))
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
	if wait > 0:
		wait -= 1
		return
	walk_to(points[index], speed)
	if position == points[index]:
		wait = roundi(dwell[index] * C.HZ)
		if index == 0 or index == points.size() - 1:
			stride = -stride
		index += stride

func has_sight(at: Vector2) -> bool:
	if dog:
		return false
	for zone in glare:
		if zone.has_point(at):
			return false
	return true

func in_cone(offset: Vector2) -> bool:
	return has_sight(position) and offset.length() <= C.VIEW_RANGE and absf(facing.angle_to(offset)) <= C.VIEW_ANGLE / 2

func step(player: Vector2, clear: bool, sound: float) -> bool:
	var offset := player - position
	var sees := clear and in_cone(offset)
	var hears := StepNoise.heard(offset.length(), sound, dog)
	if hears or sees:
		last_target = player
	state.sense(sees, hears)
	match state.mode:
		State.PATROL:
			patrol()
		State.SUSPICIOUS:
			if state.ticks == 0:
				turn = facing.angle_to(offset) / C.TURN_TICKS
			facing = facing.rotated(turn)
			sees = clear and in_cone(offset)
		State.CHASE:
			wait = 0
			if has_sight(position):
				last_target = player
			walk_to(last_target, C.CHASE)
	# 犬只能追到最后一次听见脚步的位置。
	state.advance(clear and position.distance_to(player) <= C.CONTACT, sees or dog)
	return sees
