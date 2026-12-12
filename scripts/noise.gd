extends RefCounted

const C := preload("res://scripts/config.gd")
var ticks := 0

func step(moving: bool) -> bool:
	ticks = ticks + 1 if moving else 0
	if ticks < C.STEP_TICKS:
		return false
	ticks = 0
	return true

static func heard(distance: float, radius: float, dog := false) -> bool:
	var reach := minf(radius, C.HEARING)
	return radius > 0 and distance <= (reach * C.DOG_HEARING_MULTIPLIER if dog else reach)
