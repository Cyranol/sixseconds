extends RefCounted

const C := preload("res://scripts/config.gd")
var stage := C.FIRST_STAGE
var checkpoint := 0
var snapshot: Array[Transform2D] = []

func _init() -> void:
	if not FileAccess.file_exists(C.SAVE):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(C.SAVE))
	if not data is Dictionary:
		return
	stage = clampi(int(data.get("stage", C.FIRST_STAGE)), C.FIRST_STAGE, C.STAGES)
	checkpoint = clampi(int(data.get("checkpoint", 0)), 0, C.CHECKPOINTS)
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
	file.store_string(JSON.stringify({"stage": stage, "checkpoint": checkpoint, "snapshot": poses}))

func freeze(histories: Array) -> void:
	if snapshot.is_empty():
		for history in histories:
			snapshot.append(history.delayed())
		save()

func select(number: int) -> void:
	stage = number
	checkpoint = 0
	snapshot.clear()
	save()

func next_stage() -> void:
	select(stage + 1 if stage < C.STAGES else C.FIRST_STAGE)
