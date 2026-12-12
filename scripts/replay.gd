extends RefCounted

const C := preload("res://scripts/config.gd")
const State := preload("res://scripts/guard_state.gd")

var ticks := 0
var frames: Array[PackedVector2Array] = []
var turns := {}
var detections := {}
var pending: Array[int] = []
var correct := 0
var total := 0

func sample(player: Vector2, guards: Array) -> void:
	if ticks % C.SAMPLE_TICKS != 0:
		return
	var frame := PackedVector2Array([player])
	for guard in guards:
		frame.append(guard.position)
	if frames.size() == C.REPLAY_FRAMES:
		frames.pop_front()
	frames.append(frame)

func predict() -> void:
	total += 1
	pending.append(ticks + C.PREDICTION_TICKS)

func finish() -> void:
	# 安全抵达出口时，余下的预测窗口随本局结束。
	correct += pending.size()
	pending.clear()

func accuracy() -> float:
	return float(correct * C.PERCENT) / total if total else 0.0

func rank_key() -> String:
	for threshold in C.RANKS:
		if accuracy() >= threshold:
			return C.RANKS[threshold]
	return C.RANKS[0]

func observe(id: int, previous: int, pose: Transform2D, guard, player: Vector2) -> void:
	var mode: int = guard.state.mode
	if previous == State.PATROL and (mode == State.SUSPICIOUS or (mode == State.PATROL and not guard.sentry)):
		if not pose.x.is_equal_approx(guard.facing):
			turns[id] = {"tick": ticks, "point": pose.origin}
	if guard.sentry and mode == State.PATROL:
		turns.erase(id)
	if previous in [State.PATROL, State.SUSPICIOUS] and mode in [State.CHASE, State.ARREST]:
		# 直接发现发生在步首，听声转身结束时的发现发生在步末。
		var at := ticks + int(previous == State.SUSPICIOUS)
		detections[id] = {"tick": at, "point": player}

func advance(player: Vector2, guards: Array, exposed: bool, caught: bool) -> void:
	ticks += 1
	if exposed or caught:
		pending.clear()
	while not pending.is_empty() and pending.front() <= ticks:
		pending.pop_front()
		correct += 1
	sample(player, guards)
