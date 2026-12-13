extends RefCounted

const C := preload("res://config.gd")
const State := preload("res://backend/guard_state.gd")
const Echo := preload("res://backend/echo.gd")

var ticks := 0
class Frame:
	var tick: int
	var player: Vector2
	var live: Array[Transform2D] = []
	var feed: Array[Transform2D] = []
	var level: int
	var history_level: int
	var blackout: bool
	var viewed := false
	var frozen := false
	var pins: Dictionary[int, Vector2]

var frames: Array[Frame] = []
var pins: Dictionary[int, Vector2] = {}
var lure := {}
var echo: Echo
var echo_tick := 0
var turns := {}
var detections := {}
var deadline := 0
var start: Vector2
var moved := false
var risk := false
var sightings := 0
var target_ticks := 0
var correct := 0
var total := 0

func sample(player: Vector2, guards: Array, histories: Array, level: int, history_level: int, blackout: bool, snapshot: Array, final := false) -> void:
	if ticks % C.SAMPLE_TICKS != 0 and not final:
		return
	var frame := Frame.new()
	frame.tick = ticks
	# 编辑时整份替换，旧帧保留当时的路标，倒放时也能还原。
	frame.pins = pins
	frame.player = player
	frame.level = level
	frame.history_level = history_level
	frame.blackout = blackout
	frame.frozen = not snapshot.is_empty()
	for i in guards.size():
		frame.live.append(guards[i].pose())
		frame.feed.append(snapshot[i] if frame.frozen else histories[i].delayed())
	if frames.size() == C.REPLAY_FRAMES:
		frames.pop_front()
	frames.append(frame)

func viewed(snapshot: Array, history_level: int) -> void:
	var frame: Frame = frames.back()
	frame.viewed = true
	frame.blackout = false
	if not snapshot.is_empty():
		frame.frozen = true
		frame.feed.assign(snapshot)
		frame.history_level = history_level

func predict(player: Vector2) -> void:
	if deadline > ticks:
		return
	start = player
	moved = false
	risk = false
	deadline = ticks + C.PREDICTION_TICKS

func finish() -> void:
	# 没有走完整个判断窗口的安全抵达不送分。
	deadline = 0

func accuracy() -> float:
	return float(correct * C.PERCENT) / total if total else 0.0

func score() -> int:
	var stealth := maxf(0.0, 1.0 - sightings * C.DETECTION_PENALTY)
	var pace := minf(1.0, float(target_ticks) / maxi(ticks, 1))
	var points := C.PERCENT * (stealth * C.STEALTH_WEIGHT + pace * C.TIME_WEIGHT)
	if total > 0:
		return roundi(points + accuracy() * C.JUDGMENT_WEIGHT)
	return roundi(points / (C.STEALTH_WEIGHT + C.TIME_WEIGHT))

func rank_key() -> String:
	var points := score()
	for threshold in C.RANKS:
		if points >= threshold:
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
		detections[id] = {"tick": at, "point": player, "pose": guard.pose() if previous == State.SUSPICIOUS else pose}

func advance(player: Vector2, guards: Array, exposed: bool, caught: bool) -> void:
	ticks += 1
	if deadline:
		moved = moved or player.distance_to(start) >= C.PREDICTION_MOVE
		if not risk:
			for guard in guards:
				var reach: float = C.HEARING * C.DOG_HEARING_MULTIPLIER if guard.dog else guard.view_range
				if guard.position.distance_to(player) <= reach:
					risk = true
					break
		if exposed or caught:
			total += 1
			deadline = 0
		elif ticks >= deadline:
			if moved and risk:
				total += 1
				correct += 1
			deadline = 0
