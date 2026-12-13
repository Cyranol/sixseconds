extends RefCounted

const C := preload("res://config.gd")
const AlertHistory := preload("res://backend/alert_history.gd")

var ticks := 0
var alarm := false
var level: int:
	get: return AlertHistory.ALARM if alarm else (AlertHistory.ALERT if ticks > 0 else AlertHistory.NORMAL)

func advance(units: Array) -> void:
	if ticks == 0:
		return
	ticks -= 1
	if ticks == 0:
		alarm = false
		for unit in units:
			unit.alerted = false

func detected(units: Array, point: Vector2) -> bool:
	if ticks == 0:
		ticks = C.ALERT_TICKS
		for unit in units:
			unit.alerted = true
		return false
	if alarm:
		return false
	alarm = true
	for unit in units:
		unit.investigate(point)
	return true
