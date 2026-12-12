extends RefCounted

const C := preload("res://scripts/config.gd")
const AlertHistory := preload("res://scripts/alert_history.gd")
var stage := C.FIRST_STAGE
var checkpoint := 0
var snapshot: Array[Transform2D] = []
var snapshot_alert := AlertHistory.NORMAL

func _init() -> void:
	if not FileAccess.file_exists(C.SAVE):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(C.SAVE))
	if not data is Dictionary:
		return
	stage = clampi(int(data.get("stage", C.FIRST_STAGE)), C.FIRST_STAGE, C.STAGES)
	checkpoint = clampi(int(data.get("checkpoint", 0)), 0, C.CHECKPOINTS)
	snapshot_alert = int(data.get("snapshot_alert", AlertHistory.NORMAL))
	for pose in data.get("snapshot", []):
		snapshot.append(Transform2D(pose[2], Vector2(pose[0], pose[1])))

func save() -> void:
	var poses := []
	for pose in snapshot:
		poses.append([pose.origin.x, pose.origin.y, pose.get_rotation()])
	var file := FileAccess.open(C.SAVE, FileAccess.WRITE)
	if not file:
		push_error(tr("error.save") % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"stage": stage, "checkpoint": checkpoint, "snapshot": poses,
		"snapshot_alert": snapshot_alert}))

func freeze(histories: Array, alert_history: AlertHistory) -> void:
	if snapshot.size() != histories.size():
		snapshot.clear()
		snapshot_alert = alert_history.delayed()
		for history in histories:
			snapshot.append(history.delayed())
		save()

func select(number: int) -> void:
	stage = number
	checkpoint = 0
	snapshot.clear()
	snapshot_alert = AlertHistory.NORMAL
	save()

func next_stage() -> void:
	select(stage + 1 if stage < C.STAGES else C.FIRST_STAGE)
