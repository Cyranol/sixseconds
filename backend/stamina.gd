extends RefCounted

const C := preload("res://config.gd")

enum { READY, SPRINTING, EXHAUSTED }
var state := READY
# 用物理帧计量，避免连续减去 1/60 后残留一帧体力。
var reserve := C.STAMINA_MAX * C.HZ
var seconds: float:
	get: return reserve / C.HZ

func step(run: bool, crouch: bool, moving: bool, assist: bool) -> float:
	if assist:
		state = READY
		reserve = C.STAMINA_MAX * C.HZ
		return C.CROUCH if crouch else (C.RUN if run else C.WALK)
	if run and moving and not crouch and state != EXHAUSTED and reserve > 0:
		reserve = maxf(0, reserve - 1)
		state = EXHAUSTED if reserve == 0 else SPRINTING
		return C.RUN
	var regen := C.STAMINA_REGEN * (C.CROUCH_REGEN if crouch else 1.0)
	reserve = minf(C.STAMINA_MAX * C.HZ, reserve + regen)
	if state != EXHAUSTED or (not run and seconds >= C.STAMINA_RESTART):
		state = READY
	return C.CROUCH if crouch else C.WALK
