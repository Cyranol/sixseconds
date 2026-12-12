extends RefCounted

signal arrested

const C := preload("res://scripts/config.gd")
enum { PATROL, SUSPICIOUS, CHASE, LOST, ARREST }
var mode := PATROL
var ticks := 0

func enter(next: int) -> void:
	mode = next
	ticks = 0

func sense(sees: bool, hears: bool) -> void:
	if mode == PATROL:
		if sees:
			enter(CHASE)
		elif hears:
			enter(SUSPICIOUS)

func advance(caught: bool, sees: bool) -> void:
	ticks += 1
	match mode:
		SUSPICIOUS:
			if ticks == C.TURN_TICKS:
				enter(CHASE if sees else PATROL)
		CHASE:
			if caught:
				enter(ARREST)
			elif ticks == C.CHASE_TICKS:
				enter(LOST)
		LOST:
			if ticks == C.LOST_TICKS:
				enter(PATROL)
		ARREST:
			if ticks == C.ARREST_TICKS:
				arrested.emit()
