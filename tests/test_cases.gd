extends RefCounted

const C := preload("res://scripts/config.gd")
const Delay := preload("res://scripts/delay_buffer.gd")
const State := preload("res://scripts/guard_state.gd")
const StepNoise := preload("res://scripts/noise.gd")
const Replay := preload("res://scripts/replay.gd")

func _pose(tick: int) -> Transform2D:
	return Transform2D(float(tick), Vector2(tick + 1, -tick))

func _check_delay(lag: int) -> bool:
	var buffer := Delay.new(lag * C.SAMPLE_MS)
	for tick in (lag + C.CAPACITY + 1) * C.SAMPLE_TICKS:
		buffer.record(_pose(tick))
		var source := tick - tick % C.SAMPLE_TICKS - lag * C.SAMPLE_TICKS
		if source >= 0 and buffer.delayed() != _pose(source):
			return false
	return true

func test_delay_n_frames() -> bool:
	return _check_delay(C.CAPACITY / 2)

func test_delay_zero() -> bool:
	return _check_delay(0)

func test_delay_full_ring_wrap() -> bool:
	return _check_delay(C.CAPACITY)

func test_guard_patrol_to_lost() -> bool:
	var state := State.new()
	if state.mode != State.PATROL:
		return false
	state.sense(false, true)
	for tick in C.TURN_TICKS:
		if state.mode != State.SUSPICIOUS:
			return false
		state.advance(false, true)
	if state.mode != State.CHASE:
		return false
	for tick in C.CHASE_TICKS:
		state.advance(false, false)
	return state.mode == State.LOST

func test_guard_chase_timeout_and_recovery() -> bool:
	var state := State.new()
	state.sense(true, false)
	for tick in C.CHASE_TICKS:
		if state.mode != State.CHASE:
			return false
		state.advance(false, true)
	for tick in C.LOST_TICKS:
		if state.mode != State.LOST:
			return false
		state.advance(false, false)
	return state.mode == State.PATROL

func test_guard_arrest_uninterruptible() -> bool:
	var state := State.new()
	var events := []
	state.arrested.connect(func(): events.append(true))
	state.sense(true, false)
	state.advance(true, true)
	for tick in C.ARREST_TICKS:
		state.sense(true, true)
		if state.mode != State.ARREST or not events.is_empty():
			return false
		state.advance(false, false)
	if events.size() != 1:
		return false
	state.advance(false, false)
	return state.mode == State.ARREST and events.size() == 1

func _limit(radius: float, edge: float, dog := false) -> bool:
	return StepNoise.heard(edge, radius, dog) and not StepNoise.heard(edge + 1, radius, dog)

func test_noise_crouch_and_walk() -> bool:
	for pace in [C.CROUCH, C.WALK]:
		if not _limit(C.SOUND[pace], C.SOUND[pace]):
			return false
	return true

func test_noise_run_hearing_cap() -> bool:
	return _limit(C.SOUND[C.RUN], C.HEARING) and not StepNoise.heard(0, 0)

func test_noise_dog_double_range() -> bool:
	for pace in [C.CROUCH, C.WALK, C.RUN]:
		var radius: float = C.SOUND[pace]
		if not _limit(radius, 2 * minf(radius, C.HEARING), true):
			return false
	return true

func test_replay_predict() -> bool:
	var replay := Replay.new()
	if replay.accuracy() != 0.0:
		return false
	replay.predict()
	return replay.total == 1 and replay.correct == 0 and replay.pending.size() == 1

func test_replay_seen_midway() -> bool:
	var replay := Replay.new()
	replay.predict()
	for tick in C.PREDICTION_TICKS / 2:
		replay.advance(Vector2.ZERO, [], false, false)
	replay.advance(Vector2.ZERO, [], true, false)
	replay.finish()
	return replay.total == 1 and replay.correct == 0 and replay.accuracy() == 0.0

func test_replay_safe_finish() -> bool:
	var replay := Replay.new()
	replay.predict()
	replay.advance(Vector2.ZERO, [], false, false)
	replay.finish()
	replay.finish()
	return replay.total == 1 and replay.correct == 1 and replay.accuracy() == C.PERCENT

func test_replay_mixed_accuracy() -> bool:
	var replay := Replay.new()
	replay.predict()
	for tick in C.PREDICTION_TICKS:
		if replay.correct != 0:
			return false
		replay.advance(Vector2.ZERO, [], false, false)
	replay.predict()
	replay.advance(Vector2.ZERO, [], true, false)
	replay.finish()
	return replay.total == 2 and replay.correct == 1 and replay.accuracy() == C.PERCENT / 2.0
