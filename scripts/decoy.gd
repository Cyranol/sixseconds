extends RefCounted

const C := preload("res://scripts/config.gd")

var used := false
var point: Vector2
var elapsed := 0
var remaining: int:
	get: return maxi(0, C.DECOY_TICKS - elapsed)
var ringing: bool:
	get: return elapsed >= C.DECOY_TICKS and elapsed < C.DECOY_TICKS + C.DECOY_STEPS * C.STEP_TICKS

func drop(at: Vector2) -> bool:
	if used:
		return false
	used = true
	point = at
	return true

func advance() -> bool:
	if not used or (remaining == 0 and not ringing):
		return false
	elapsed += 1
	return ringing and (elapsed - C.DECOY_TICKS) % C.STEP_TICKS == 0
