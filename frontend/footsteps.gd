extends AudioStreamPlayer2D

const C := preload("res://config.gd")
const State := preload("res://backend/guard_state.gd")
const Bank := preload("res://frontend/sound_bank.gd")
var cadence := 0
var step_index := 0
var stage: int
var cue: AudioStreamPlayer2D

func _init(room := 0, start := 0) -> void:
	stage = room
	step_index = start % C.STEP_ORDER.size()
	max_distance = C.EAR_RANGE
	panning_strength = C.PAN

func strike(key: String) -> void:
	stream = Bank.clip(key, C.STEP_ORDER[step_index], stage)
	step_index = (step_index + 1) % C.STEP_ORDER.size()
	play()

func follow(before: Vector2, guard, previous: int) -> void:
	position = guard.position
	var mode: int = guard.state.mode
	if mode != previous and mode == State.SUSPICIOUS:
		if not cue:
			cue = AudioStreamPlayer2D.new()
			cue.max_distance = max_distance
			cue.panning_strength = panning_strength
			add_child(cue)
		cue.stream = Bank.clip("sniff" if guard.dog else "radio")
		cue.play()
	var chasing := mode == State.CHASE
	var interval := C.CHASE_STEP if chasing else C.STEP_TICKS
	if guard.dog:
		interval = C.PAW_CHASE if chasing else C.PAW_STEP
	cadence = 0 if before.is_equal_approx(position) else cadence + 1
	if cadence >= interval:
		cadence = 0
		strike("paw" if guard.dog else ("rush" if chasing else "boot"))
