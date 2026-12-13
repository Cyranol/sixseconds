extends RefCounted

const C := preload("res://config.gd")

var nodes: Array[Vector2]
var barriers: Array[Rect2] = []
var offsets: Array[int] = []
var tripped := -1
var linked := false
var mute := 0
var visited := -1
var last_visit := 0
var contact := -1
var ticks := 0

func _init(points: Array[Vector2], gates: Array) -> void:
	nodes = points
	for g in gates:
		barriers.append(Rect2(g[0],g[1],g[2],g[3]))
		offsets.append(roundi(g[4]*C.HZ))

func step(here: Vector2, ghost: Vector2, elapsed := 1) -> bool:
	ticks += elapsed
	mute = maxi(0, mute - elapsed)
	contact = -1
	if linked:
		return false
	for i in nodes.size():
		if here.distance_to(nodes[i]) > C.LINK_RANGE:
			continue
		contact = i
		if ghost != Vector2.ZERO and ghost.distance_to(nodes[1-i]) <= C.LINK_RANGE:
			linked = true
			mute = C.LINK_MUTE
			return true
		if visited < 0 or ticks - last_visit > C.ECHO_TICKS or visited == i:
			visited = i
			last_visit = ticks
	return false

func phase(i: int) -> int:
	return (ticks + offsets[i]) % C.PULSE_PERIOD

func crossed(before: Vector2, here: Vector2) -> bool:
	tripped = -1
	if before == here:
		return false
	for i in barriers.size():
		if phase(i) >= C.PULSE_DANGER:
			continue
		var zone := barriers[i]
		var axis := Vector2.DOWN if zone.size.y > zone.size.x else Vector2.RIGHT
		var center := zone.get_center() * C.CELL
		var half := axis * zone.size * C.CELL / 2
		if Geometry2D.segment_intersects_segment(before,here,center-half,center+half) != null:
			tripped = i
			return true
	return false
