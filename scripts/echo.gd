extends RefCounted

const C := preload("res://scripts/config.gd")

# 两端都保留，索引 0 是六秒前的原点，最后一帧就是按键位置。
var path := PackedVector2Array()
var steps := PackedByteArray()
var head := 0
var distance := 0.0
var used := false
var tick := 0
var ready: bool:
	get: return not used and path.size() > C.ECHO_TICKS and distance >= C.ECHO_DISTANCE
var active: bool:
	get: return used and tick <= C.ECHO_TICKS
var position: Vector2:
	get: return point(tick) if active else Vector2.ZERO

func point(at: int) -> Vector2:
	return path[(head + at) % path.size()]

func footfall(at: int) -> bool:
	return steps[(head + at) % path.size()] != 0

func record(here: Vector2, stepped: bool) -> void:
	if used:
		return
	if not path.is_empty():
		distance += point(path.size() - 1).distance_to(here)
	if path.size() <= C.ECHO_TICKS:
		path.append(here)
		steps.append(int(stepped))
	else:
		distance -= point(0).distance_to(point(1))
		path[head] = here
		steps[head] = int(stepped)
		head = (head + 1) % path.size()

func start() -> bool:
	if not ready:
		return false
	used = true
	return true

func advance() -> bool:
	if not active:
		return false
	tick += 1
	return active and footfall(tick)
