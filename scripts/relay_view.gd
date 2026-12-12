extends Node2D

const C := preload("res://scripts/config.gd")
const Relay := preload("res://scripts/relay.gd")
var relay: Relay
var here: Vector2
var ghost: Vector2

func refresh(player: Vector2, echo: Vector2) -> void:
	here = player
	ghost = echo
	queue_redraw()

func _draw() -> void:
	for i in relay.nodes.size():
		rune(relay.nodes[i], i)
	if relay.mute:
		var alpha := float(relay.mute)/C.LINK_MUTE
		draw_arc(here,C.MUTE_RING,-PI/2,TAU*alpha-PI/2,C.SEGMENTS,C.LINK_TINT,C.EDGE,true)
	for i in relay.barriers.size():
		barrier(i)

func rune(center: Vector2, i: int) -> void:
	var lit := relay.contact == i or (ghost != Vector2.ZERO and ghost.distance_to(center) <= C.LINK_RANGE)
	var phase := relay.ticks / C.LINK_SWING
	var width := C.LINK_RANGE
	var ink := C.LINK_TINT if not relay.linked else C.ACCENT
	var glow := C.LINK_GLOW if lit or relay.mute else C.LINK_WAIT
	if relay.linked and relay.mute == 0:
		glow = C.LINK_FADE
		ink.a = C.LINK_WAIT
	draw_circle(center,width,Color(C.PULSE_DARK,glow))
	draw_circle(center,width,Color(ink,glow),false,C.THIN,true)
	var tri := PackedVector2Array(C.LINK_RUNE)
	if lit or relay.mute:
		draw_colored_polygon(Transform2D(0,center)*tri,Color(ink,C.LINK_FADE))
	tri.append(tri[0])
	draw_polyline(Transform2D(0,center)*tri,ink,C.EDGE,true)
	for j in C.LINK_PIPS:
		var angle := phase + C.LINK_ANGLE*j
		var dir := Vector2.from_angle(angle)
		draw_line(center+dir*width,center+dir*(width+C.BEVEL),ink,C.NOISE_WIDTH,true)
	if relay.mute:
		var age := float(C.LINK_MUTE - relay.mute) / C.HZ
		if age < 1:
			draw_circle(center,lerpf(width,C.HEARING,age),Color(ink,1-age),false,C.EDGE,true)

func barrier(i: int) -> void:
	var zone := relay.barriers[i]
	var dir := Vector2.DOWN if zone.size.y > zone.size.x else Vector2.RIGHT
	var span := dir * zone.size * C.CELL
	var start := zone.get_center()*C.CELL - span/2
	var t := relay.phase(i)
	var locked := t < C.PULSE_DANGER
	var ink := C.PULSE_LOCK if locked else C.PULSE_CLEAR
	var remaining := C.PULSE_DANGER-t if locked else C.PULSE_PERIOD-t
	var ratio := float(remaining) / (C.PULSE_DANGER if locked else C.PULSE_PERIOD-C.PULSE_DANGER)
	var side := dir.orthogonal()
	var offset := side*C.PULSE_END
	draw_line(start,start+span,Color(ink,C.LINK_FADE),C.PULSE_CROSS*2)
	if locked:
		draw_line(start,start+span,ink,C.EDGE,true)
	else:
		draw_dashed_line(start,start+span,ink,C.THIN,C.PULSE_END)
	draw_line(start+offset,start+span+offset,C.PULSE_DARK,C.EDGE)
	draw_line(start+offset,start+span*ratio+offset,ink,C.EDGE)
	for p in [start,start+span]:
		draw_circle(p,C.PULSE_END,C.PULSE_DARK)
		draw_circle(p,C.BEVEL,ink)
	if locked:
		var mid := start+span/2
		draw_circle(mid,C.BRACKET_SIZE,C.PULSE_DARK)
		for a in [Vector2.ONE,Vector2(-1,1)]:
			draw_line(mid-a*C.BEVEL,mid+a*C.BEVEL,ink,C.EDGE,true)
