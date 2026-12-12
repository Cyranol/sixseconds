extends AudioStreamPlayer2D

const C := preload("res://scripts/config.gd")
const State := preload("res://scripts/guard_state.gd")
const Bank := preload("res://scripts/sound_bank.gd")
var cadence := 0
var alternate := false
var cue: AudioStreamPlayer2D

func _init() -> void:
	max_distance = C.EAR_RANGE
	panning_strength = C.PAN

func strike(key: String) -> void:
	alternate = not alternate
	pitch_scale = 1.0 + (C.STEP_PITCH if alternate else -C.STEP_PITCH)
	stream = Bank.clip(key)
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
