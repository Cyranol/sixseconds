extends RefCounted

signal arrested

const C := preload("res://scripts/config.gd")
enum { PATROL, SUSPICIOUS, CHASE, LOST, ARREST, RETURN }
var mode := PATROL
var ticks := 0
var blind_ticks := 0
var alarm_search := false

func enter(next: int) -> void:
	mode = next
	ticks = 0
	blind_ticks = 0
	alarm_search = false

func sense(sees: bool, hears: bool) -> void:
	if mode in [PATROL, LOST, RETURN]:
		if sees:
			enter(CHASE)
		elif mode != LOST and hears:
			enter(SUSPICIOUS)

func advance(caught: bool, sees: bool, distance := 0.0) -> void:
	ticks += 1
	match mode:
		SUSPICIOUS:
			if ticks == C.TURN_TICKS:
				enter(CHASE if sees else PATROL)
		CHASE:
			blind_ticks = 0 if sees else blind_ticks + 1
			if caught:
				enter(ARREST)
			elif blind_ticks >= C.BLIND_TICKS or distance > C.CHASE_DISTANCE or ticks >= C.CHASE_MAX_TICKS:
				enter(LOST)
		LOST:
			if ticks >= (C.SEARCH_TICKS if alarm_search else C.LOST_TICKS):
				enter(PATROL)
		ARREST:
			if ticks == C.ARREST_TICKS:
				arrested.emit()
