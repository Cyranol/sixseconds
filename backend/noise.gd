extends RefCounted

const C := preload("res://config.gd")
var ticks := 0

func step(moving: bool) -> bool:
	if not moving:
		return false
	ticks += 1
	if ticks < C.STEP_TICKS:
		return false
	ticks = 0
	return true

static func reach(radius: float, dog := false) -> float:
	return minf(radius, C.HEARING) * (C.DOG_HEARING_MULTIPLIER if dog else 1.0)

static func heard(distance: float, radius: float, dog := false) -> bool:
	return radius > 0 and distance <= reach(radius, dog)
