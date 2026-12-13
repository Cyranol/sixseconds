extends RefCounted

const C := preload("res://config.gd")
const AlertHistory := preload("res://backend/alert_history.gd")
var stage := C.FIRST_STAGE
var checkpoint := 0
var cleared: Array[int] = []
var unlocked := C.FIRST_STAGE
var practice: bool
var slots := {}
var save_error := ""
var archives: Array[int] = []
var records := {}
var hell_ticks := 0
var carrying := false
var snapshot: Array[Transform2D] = []
var snapshot_alert := AlertHistory.NORMAL

func _init(trial := false) -> void:
	practice = trial
	if not practice and FileAccess.file_exists(C.HELL_SAVE):
		var best = JSON.parse_string(FileAccess.get_file_as_string(C.HELL_SAVE))
		if best is Dictionary and valid_index(best.get("ticks"), 1, C.HELL_SECONDS*C.HZ):
			hell_ticks = int(best.ticks)
	if practice or not FileAccess.file_exists(C.SAVE):
		return
	var parser := JSON.new()
	var data = parser.data if parser.parse(FileAccess.get_file_as_string(C.SAVE)) == OK else null
	load_progress(data)

func load_progress(data) -> void:
	if not data is Dictionary or not valid_index(data.get("stage"), C.FIRST_STAGE, C.STAGES) \
			or not valid_index(data.get("checkpoint"), 0, C.CHECKPOINTS) or not data.get("slots", {}) is Dictionary:
		save_error = "menu.bad_save"
		return
	stage = int(data.stage)
	checkpoint = int(data.checkpoint)
	# 旧单槽允许直接选关，保留可玩范围，但不把该关记作通关。
	unlocked = stage
	if valid_index(data.get("unlocked"), C.FIRST_STAGE, C.STAGES):
		unlocked = maxi(unlocked, int(data.unlocked))
	for field in ["cleared", "archives"]:
		var levels: Array = get(field)
		if data.get(field) is Array:
			for number in data[field]:
				if valid_index(number, C.FIRST_STAGE, C.STAGES) and int(number) not in levels:
					levels.append(int(number))
	if data.get("records") is Dictionary:
		for id in data.records:
			if valid_record(data.records[id]):
				records[id] = data.records[id]
	slots = data.get("slots", {})
	if not data.has("slots"):
		slots[key(stage, checkpoint)] = data
	if not restore(stage, checkpoint):
		save_error = "menu.bad_save"
		stage = C.FIRST_STAGE
		checkpoint = 0

static func valid_index(value, low: int, high: int) -> bool:
	return (value is float or value is int) and value >= low and value <= high and int(value) == value

static func valid_record(entry) -> bool:
	if not entry is Dictionary or not valid_index(entry.get("score"), 0, C.PERCENT):
		return false
	var ticks = entry.get("time")
	if not (ticks is int or ticks is float) or ticks < 1 or int(ticks) != ticks:
		return false
	if not entry.get("clean", false) is bool or not entry.get("linked", false) is bool:
		return false
	var route = entry.get("route")
	if not route is Array or route.size() < 2 * C.LOG_ROUTE_POINTS or route.size() % C.LOG_ROUTE_POINTS != 0:
		return false
	for i in range(0, route.size(), C.LOG_ROUTE_POINTS):
		if not valid_index(route[i], 0, C.SCREEN.x) or not valid_index(route[i+1], 0, C.SCREEN.y):
			return false
	return true

static func key(number: int, point: int) -> String:
	return "%d/%d" % [number, point]

func can_play(number: int) -> bool:
	return number >= C.FIRST_STAGE and number <= (C.STAGES if practice else unlocked)

func has_slot(number: int, point: int) -> bool:
	return can_play(number) and point >= 0 and point <= C.CHECKPOINTS and slots.get(key(number, point)) is Dictionary

func preferred(number: int) -> int:
	if number == stage:
		return checkpoint
	for point in range(C.CHECKPOINTS, 0, -1):
		if has_slot(number, point):
			return point
	return 0

func restore(number: int, point: int) -> bool:
	if not has_slot(number, point):
		return false
	stage = number
	checkpoint = point
	var entry: Dictionary = slots[key(number, point)]
	carrying = point > 0 and entry.get("carrying", false) == true
	snapshot.clear()
	snapshot_alert = AlertHistory.NORMAL
	if entry.get("snapshot") is Array:
		for pose in entry.snapshot:
			if not pose is Array or pose.size() != 3 or not (pose[0] is float and pose[1] is float and pose[2] is float):
				snapshot.clear()
				break
			snapshot.append(Transform2D(pose[2], Vector2(pose[0], pose[1])))
	if not snapshot.is_empty() and valid_index(entry.get("snapshot_alert"), AlertHistory.NORMAL, AlertHistory.ALARM):
		snapshot_alert = int(entry.snapshot_alert)
	return true

func remember(point: int, held: bool) -> void:
	var poses := []
	for pose in snapshot:
		poses.append([pose.origin.x, pose.origin.y, pose.get_rotation()])
	slots[key(stage, point)] = {"snapshot": poses, "snapshot_alert": snapshot_alert, "carrying": held}

func save() -> void:
	if practice:
		return
	remember(checkpoint, carrying)
	if save_error == "menu.bad_save":
		if DirAccess.copy_absolute(C.SAVE, C.SAVE_DAMAGED) != OK:
			return
	save_error = "menu.save_error"
	var file := FileAccess.open(C.SAVE_TEMP, FileAccess.WRITE)
	if not file:
		push_error(tr("error.save") % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"stage": stage, "checkpoint": checkpoint, "cleared": cleared,
		"unlocked": unlocked, "slots": slots, "archives": archives,
		"records": records}))
	file.flush()
	var status := file.get_error()
	file.close()
	if status == OK:
		status = DirAccess.rename_absolute(C.SAVE_TEMP, C.SAVE)
	if status != OK:
		push_error(tr("error.save") % status)
		return
	save_error = ""

func reach(point: int, held := false) -> void:
	# 重开后可以补录跳过的点，继续游戏仍指向更远的存档。
	if point > checkpoint or (point == checkpoint and held and not carrying):
		checkpoint = point
		carrying = held
	elif not has_slot(stage, point) or (held and not slots[key(stage, point)].get("carrying", false)):
		remember(point, held)
	else:
		return
	save()

func freeze(histories: Array, alert_history: AlertHistory) -> void:
	if snapshot.size() != histories.size():
		snapshot.clear()
		snapshot_alert = alert_history.delayed()
		for history in histories:
			snapshot.append(history.delayed())
		save()

func select(number: int) -> bool:
	if not can_play(number):
		return false
	stage = number
	checkpoint = 0
	carrying = false
	snapshot.clear()
	snapshot_alert = AlertHistory.NORMAL
	save()
	return true

func next_stage(delivered := false) -> void:
	if delivered and stage not in archives:
		archives.append(stage)
	if not practice and stage not in cleared:
		cleared.append(stage)
		unlocked = maxi(unlocked, mini(stage + 1, C.STAGES))
	select(stage + 1 if stage < C.STAGES else C.FIRST_STAGE)

# 起点出发才更新个人纪录。路线复用回放的末段，不写入守卫位置。
func record_run(replay, linked: bool) -> bool:
	if practice or replay.ticks <= 0:
		return false
	var key_name := str(stage)
	var best: Dictionary = records.get(key_name, {})
	best.clean = best.get("clean", false) or replay.sightings == 0
	best.linked = best.get("linked", false) or linked
	best.score = maxi(int(best.get("score", 0)), replay.score())
	var faster: bool = not best.has("time") or replay.ticks < best.time
	if faster:
		best.time = replay.ticks
		var points := PackedInt32Array()
		for frame in replay.frames:
			points.append(roundi(frame.player.x))
			points.append(roundi(frame.player.y))
		best.route = points
	records[key_name] = best
	return faster

func record_hell(ticks: int) -> bool:
	if practice or (hell_ticks > 0 and ticks >= hell_ticks):
		return false
	var file := FileAccess.open(C.HELL_SAVE, FileAccess.WRITE)
	if file == null:
		save_error = "menu.save_error"
		return false
	file.store_string(JSON.stringify({"ticks":ticks}))
	hell_ticks = ticks
	return true
