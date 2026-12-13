extends RefCounted

const C := preload("res://config.gd")
var frames: Array[Transform2D] = []
var head := 0
var ticks := 0
var lag: int
var picture: Transform2D
var trail := PackedVector2Array()

func _init(delay_ms: int) -> void:
	lag = delay_ms / C.SAMPLE_MS
	frames.resize(C.CAPACITY)

func record(pose: Transform2D) -> void:
	if ticks % C.SAMPLE_TICKS == 0:
		# 延迟满 120 帧时，先取出即将被覆盖的最旧帧。
		picture = pose if lag == 0 else frames[posmod(head - lag, C.CAPACITY)]
		# 只积累监控已经播出的采样，避免用实况轨迹泄露延迟期间的动向。
		if ticks >= lag * C.SAMPLE_TICKS:
			trail.append(picture.origin)
			if trail.size() > C.TABLET_TRAIL_SECONDS * C.SAMPLE_HZ + 1:
				trail.remove_at(0)
		frames[head] = pose
		head = (head + 1) % C.CAPACITY
	ticks += 1

func delayed() -> Transform2D:
	return picture
