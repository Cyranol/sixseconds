extends RefCounted

const C := preload("res://scripts/config.gd")
enum { NORMAL, ALERT, ALARM }
var frames: Array[int] = []
var head := 0
var ticks := 0
var lag: int
var value := NORMAL

func _init(delay_ms: int) -> void:
	lag = delay_ms / C.SAMPLE_MS
	frames.resize(C.CAPACITY)

func record(level: int) -> void:
	if ticks % C.SAMPLE_TICKS == 0:
		value = level if lag == 0 else frames[posmod(head - lag, C.CAPACITY)]
		frames[head] = level
		head = (head + 1) % C.CAPACITY
	ticks += 1

func delayed() -> int:
	return value
