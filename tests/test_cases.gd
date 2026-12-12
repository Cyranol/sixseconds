extends RefCounted

const C := preload("res://scripts/config.gd")
const Delay := preload("res://scripts/delay_buffer.gd")
const State := preload("res://scripts/guard_state.gd")
const StepNoise := preload("res://scripts/noise.gd")
const Replay := preload("res://scripts/replay.gd")
const Game := preload("res://scripts/main.gd")
const Guard := preload("res://scripts/guard.gd")

class Campaign extends "res://scripts/progress.gd":
	func _init() -> void:
		super(true)
		practice = false

	func save() -> void:
		remember(checkpoint, carrying)

func test_unlock_only_on_clear() -> bool:
	var run := Campaign.new()
	if run.select(2) or run.restore(2, 0) or not run.select(1):
		return false
	for number in range(1, C.STAGES + 1):
		if run.stage != number or run.unlocked != number:
			return false
		run.next_stage()
	if run.stage != 1 or run.cleared.size() != C.STAGES:
		return false
	run.next_stage()
	return run.unlocked == C.STAGES and run.can_play(1) and run.cleared.size() == C.STAGES

func test_checkpoint_slots() -> bool:
	var run := Campaign.new()
	run.select(1)
	run.reach(2, true)
	if run.restore(1, 1):
		return false
	run.reach(1)
	if run.checkpoint != 2 or not run.carrying:
		return false
	run.next_stage()
	if not run.restore(1, 1) or run.carrying or run.unlocked != 2:
		return false
	return run.restore(1, 2) and run.carrying and run.has_slot(2, 0)

func test_practice_is_temporary() -> bool:
	var run := Game.Progress.new(true)
	if not run.select(C.STAGES):
		return false
	run.reach(C.CHECKPOINTS)
	run.next_stage()
	return run.slots.is_empty() and run.cleared.is_empty() and run.unlocked == C.FIRST_STAGE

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
	for tick in C.BLIND_TICKS:
		state.advance(false, false)
	return state.mode == State.LOST

func test_guard_chase_distance_and_recovery() -> bool:
	var state := State.new()
	state.sense(true, false)
	state.advance(false, false, C.CHASE_DISTANCE)
	if state.mode != State.CHASE:
		return false
	state.advance(false, false, C.CHASE_DISTANCE + 1)
	for tick in C.LOST_TICKS:
		if state.mode != State.LOST:
			return false
		state.advance(false, false)
	return state.mode == State.PATROL

func test_guard_continuous_blindness() -> bool:
	var state := State.new()
	state.sense(true, false)
	for tick in C.BLIND_TICKS - 1:
		state.advance(false, false)
	state.advance(false, true)
	if state.blind_ticks != 0:
		return false
	for tick in C.BLIND_TICKS - 1:
		state.advance(false, false)
	if state.mode != State.CHASE:
		return false
	state.advance(false, false)
	return state.mode == State.LOST

func test_guard_chase_max() -> bool:
	var state := State.new()
	state.sense(true, false)
	for tick in C.CHASE_MAX_TICKS - 1:
		state.advance(false, true)
	if state.mode != State.CHASE:
		return false
	state.advance(false, true)
	return state.mode == State.LOST

func test_stamina_exhaustion() -> bool:
	var stamina := Game.Stamina.new()
	for tick in roundi(C.STAMINA_MAX * C.HZ):
		if stamina.step(true, false, true, false) != C.RUN:
			return false
	if stamina.state != Game.Stamina.EXHAUSTED or stamina.seconds != 0:
		return false
	for tick in ceili(C.STAMINA_RESTART * C.HZ / C.STAMINA_REGEN):
		if stamina.step(true, false, true, false) != C.WALK:
			return false
	stamina.step(false, false, true, false)
	return stamina.state == Game.Stamina.READY and stamina.step(true, false, true, false) == C.RUN

func _guard() -> Guard:
	return Guard.new({"waypoints": [[0, 0], [1, 0]], "dwell": [0, 0], "speed": 1.0}, AStarGrid2D.new())

func test_alert_restores_parameters() -> bool:
	var alert := Game.Alert.new()
	var guard := _guard()
	var units := [guard]
	alert.detected(units, C.CENTER)
	for tick in C.ALERT_TICKS - 1:
		alert.advance(units)
	if guard.view_range != C.VIEW_RANGE * C.ALERT_VIEW or guard.speed != C.CELL * C.ALERT_SPEED or guard.chase_speed != C.CHASE * C.ALERT_SPEED:
		return false
	alert.advance(units)
	return alert.ticks == 0 and guard.speed == C.CELL and guard.view_range == C.VIEW_RANGE and guard.chase_speed == C.CHASE

func test_alarm_once_per_alert() -> bool:
	var alert := Game.Alert.new()
	var guard := _guard()
	var units := [guard]
	if alert.detected(units, C.CENTER) or not alert.detected(units, C.CENTER):
		return false
	if not guard.state.alarm_search or alert.detected(units, Vector2.ZERO) or guard.last_target != C.CENTER:
		return false
	for tick in C.ALERT_TICKS:
		alert.advance(units)
	return not alert.detected(units, C.CENTER) and alert.detected(units, C.CENTER)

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
	replay.predict(Vector2.ZERO)
	return replay.total == 0 and replay.deadline == C.PREDICTION_TICKS

func test_replay_seen_midway() -> bool:
	var replay := Replay.new()
	replay.predict(Vector2.ZERO)
	for tick in C.PREDICTION_TICKS / 2:
		replay.advance(Vector2.ZERO, [], false, false)
	replay.advance(Vector2.ZERO, [], true, false)
	replay.finish()
	return replay.total == 1 and replay.correct == 0 and replay.accuracy() == 0.0

func test_replay_safe_finish() -> bool:
	var replay := Replay.new()
	replay.predict(Vector2.ZERO)
	var units := [_guard()]
	for tick in C.PREDICTION_TICKS:
		replay.advance(Vector2.RIGHT * C.CELL, units, false, false)
	replay.finish()
	replay.finish()
	return replay.total == 1 and replay.correct == 1 and replay.accuracy() == C.PERCENT

func test_replay_mixed_accuracy() -> bool:
	var replay := Replay.new()
	replay.predict(Vector2.ZERO)
	var units := [_guard()]
	for tick in C.PREDICTION_TICKS:
		if replay.correct != 0:
			return false
		replay.advance(Vector2.RIGHT * C.CELL, units, false, false)
	replay.predict(Vector2.ZERO)
	replay.advance(Vector2.ZERO, [], true, false)
	replay.finish()
	return replay.total == 2 and replay.correct == 1 and replay.accuracy() == C.PERCENT / 2.0

func test_sentry_sweep_is_not_a_detection_turn() -> bool:
	var guard := Guard.new({"sentry": true, "waypoints": [[0, 0]], "dwell": [0], "speed": 0}, AStarGrid2D.new())
	var replay := Replay.new()
	var before := guard.pose()
	guard.patrol()
	replay.observe(0, State.PATROL, before, guard, Vector2.RIGHT)
	if replay.turns.has(0):
		return false
	before = guard.pose()
	guard.step(guard.position + Vector2.RIGHT * C.CELL, false, C.SOUND[C.WALK])
	replay.observe(0, State.PATROL, before, guard, Vector2.RIGHT)
	return replay.turns.has(0)

class InMemoryProgress extends "res://scripts/progress.gd":
	var writes := 0

	func save() -> void:
		writes += 1

func test_old_freeze_rebuilt_once() -> bool:
	var progress := InMemoryProgress.new()
	progress.stage = C.STAGES
	progress.checkpoint = C.CHECKPOINTS
	progress.snapshot = [_pose(0), _pose(1)]
	var histories := []
	var alert := Game.AlertHistory.new(0)
	alert.record(Game.AlertHistory.ALARM)
	for i in 4:
		var history := Delay.new(0)
		history.record(_pose(i + 2))
		histories.append(history)
	progress.freeze(histories, alert)
	if progress.snapshot != [_pose(2), _pose(3), _pose(4), _pose(5)]:
		return false
	for history in histories:
		for tick in C.SAMPLE_TICKS:
			history.record(_pose(6))
	for tick in C.SAMPLE_TICKS:
		alert.record(Game.AlertHistory.NORMAL)
	progress.freeze(histories, alert)
	return (progress.stage == C.STAGES and progress.checkpoint == C.CHECKPOINTS
		and progress.writes == 1 and progress.snapshot_alert == Game.AlertHistory.ALARM
		and progress.snapshot == [_pose(2), _pose(3), _pose(4), _pose(5)])

func test_idle_remote_and_exit_do_not_earn_predictions() -> bool:
	var replay := Replay.new()
	var units := [_guard()]
	for point in [Vector2.ZERO, C.SCREEN]:
		replay.predict(Vector2.ZERO)
		for tick in C.PREDICTION_TICKS:
			replay.advance(point, units, false, false)
	replay.predict(Vector2.ZERO)
	replay.advance(C.CENTER * 2, units, false, false)
	replay.finish()
	return replay.total == 0 and replay.correct == 0

func test_rank_uses_stealth_time_and_judgment() -> bool:
	var replay := Replay.new()
	replay.ticks = C.HZ
	replay.target_ticks = C.HZ
	if replay.score() != 100 or replay.rank_key() != "rank.s":
		return false
	replay.sightings = 1
	if replay.score() != 70:
		return false
	replay.ticks *= 2
	replay.total = 2
	replay.correct = 1
	return replay.score() == 50 and replay.rank_key() == "rank.c"

func test_open_spam_and_capture() -> bool:
	var replay := Replay.new()
	replay.predict(Vector2.ZERO)
	replay.advance(Vector2.ZERO, [], false, false)
	replay.predict(Vector2.ZERO)
	if replay.deadline != C.PREDICTION_TICKS:
		return false
	replay.advance(Vector2.ZERO, [], false, true)
	return replay.deadline == 0 and replay.total == 1 and replay.correct == 0

func test_two_clocks_and_ring_limit() -> bool:
	var replay := Replay.new()
	var guard := _guard()
	var history := Delay.new(C.SAMPLE_MS)
	history.record(_pose(0))
	for i in range(1, C.REPLAY_FRAMES + 2):
		for tick in C.SAMPLE_TICKS:
			history.record(_pose(i))
		replay.ticks = i * C.SAMPLE_TICKS
		guard.position = _pose(i).origin
		replay.sample(Vector2.ZERO, [guard], [history], 1, 0, false, [])
	var last: Replay.Frame = replay.frames.back()
	if last.live[0].origin != _pose(C.REPLAY_FRAMES + 1).origin or last.feed[0] != _pose(C.REPLAY_FRAMES):
		return false
	replay.viewed([_pose(1)], 2)
	return (replay.frames.size() == C.REPLAY_FRAMES and replay.frames.front().tick == 2 * C.SAMPLE_TICKS
		and last.viewed and last.frozen and last.feed[0] == _pose(1) and last.history_level == 2 and last.level == 1)

func test_decoy_steps_and_limit() -> bool:
	var lure := Game.Decoy.new()
	if lure.advance() or not lure.drop(C.CENTER) or lure.drop(Vector2.ZERO):
		return false
	var pulses := []
	for tick in C.DECOY_TICKS + C.STEP_TICKS * (C.DECOY_STEPS + 1):
		if lure.advance():
			pulses.append(tick + 1)
	return (pulses == [C.DECOY_TICKS, C.DECOY_TICKS + C.STEP_TICKS, C.DECOY_TICKS + 2 * C.STEP_TICKS]
		and not lure.ringing and lure.point == C.CENTER and not lure.drop(C.CENTER))

func test_decoy_attracts_dog_and_guard_without_alert() -> bool:
	for dog in [false, true]:
		var guard := _guard()
		guard.dog = dog
		var reach := C.HEARING * (C.DOG_HEARING_MULTIPLIER if dog else 1.0)
		var destination := guard.position + Vector2.DOWN * reach
		guard.lure(destination + Vector2.DOWN)
		if guard.state.mode != State.PATROL:
			return false
		guard.lure(destination)
		for tick in C.TURN_TICKS:
			guard.step(C.SCREEN, false, 0.0)
		if guard.last_target != destination or guard.state.mode != State.LOST or not guard.facing.is_equal_approx(Vector2.DOWN):
			return false
	return true

func test_decoy_respects_active_chase_and_alarm() -> bool:
	var guard := _guard()
	guard.state.enter(State.CHASE)
	guard.lure(C.CENTER)
	if guard.state.mode != State.CHASE:
		return false
	guard.state.enter(State.PATROL)
	guard.investigate(C.SCREEN)
	guard.lure(C.CENTER)
	return guard.state.alarm_search and guard.last_target == C.SCREEN

func test_synthesized_voices() -> bool:
	var samples := {}
	for key in C.VOICES:
		var stream := Game.Bank.clip(key)
		var data := stream.data
		if stream != Game.Bank.clip(key) or stream.mix_rate != C.AUDIO_RATE or data.is_empty():
			return false
		var peak := 0
		for i in range(0, data.size(), C.SAMPLE_BYTES):
			peak = maxi(peak, absi(data.decode_s16(i)))
		if peak == 0 or peak >= C.PCM_PEAK:
			return false
		samples[hash(data)] = peak
	return samples.size() == C.VOICES.size()

func test_player_noise_cadence_unchanged() -> bool:
	var rhythm := StepNoise.new()
	for tick in C.STEP_TICKS - 1:
		if rhythm.step(true):
			return false
	return rhythm.step(true) and not rhythm.step(false)
