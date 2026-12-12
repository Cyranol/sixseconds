extends Node2D

const C := preload("res://scripts/config.gd")
const Echo := preload("res://scripts/echo.gd")
const Figure := preload("res://scripts/figure.gd")

var tape: Echo
var at := 0
var guide := false
var copies: Array[Figure] = []

func _init() -> void:
	hide()
	for opacity in C.ECHO_TRAIL:
		var image := Figure.new(Figure.RUNNER, C.PAPER)
		image.modulate = Color(C.ECHO_INK, opacity)
		add_child(image)
		copies.append(image)

func display(record: Echo, tick: int, preview := false) -> void:
	visible = tick >= 0 and tick <= C.ECHO_TICKS
	if not visible:
		return
	tape = record
	at = tick
	guide = preview
	for i in copies.size():
		var past := at - C.ECHO_SKIP * i
		var copy := copies[i]
		copy.visible = not guide and past >= 0 and (i == 0 or tape.point(past) != tape.point(at))
		if not copy.visible:
			continue
		copy.position = tape.point(past)
		var step := copy.position - tape.point(maxi(0, past - 1))
		copy.stride = 0.0 if step.is_zero_approx() else sin(PI * past / C.STEP_TICKS)
		copy.facing = -1.0 if step.x < 0 else 1.0
		copy.queue_redraw()
		if i and past % C.ECHO_SCAN == 0:
			copy.position.x += C.BEVEL * copy.facing
	queue_redraw()

func _draw() -> void:
	var origin := tape.point(at)
	var r := C.FIGURE_RING
	if guide:
		# 有效时仅标出回声将从哪出现，不把未启动的幻影当成一个角色。
		var ink := Color(C.ECHO_INK, C.ECHO_SOURCE_ALPHA)
		for side in [-1, 1]:
			var angle: float = side * PI / 2
			draw_arc(origin, r, angle - PI / 4, angle + PI / 4, C.SEGMENTS, ink, C.NOISE_WIDTH, true)
		draw_circle(origin, C.EDGE, ink)
		return
	# 虚线显示接下来的短路径，横向扫描线和脚步脉冲均取自回放时钟。
	for i in range(at, mini(at + C.ECHO_PREVIEW, C.ECHO_TICKS), C.ECHO_SKIP):
		var a := tape.point(i)
		var b := tape.point(mini(i + C.ECHO_SKIP, C.ECHO_TICKS))
		if a != b:
			var alpha := 1.0 - float(i - at) / C.ECHO_PREVIEW
			draw_line(a, a.lerp(b, C.DASH_FRACTION), Color(C.ECHO_INK, alpha), C.NOISE_WIDTH, true)
	var phase := float(at % C.ECHO_SCAN) / C.ECHO_SCAN
	for j in C.ECHO_STRIPS:
		var f := fposmod(phase + float(j) / C.ECHO_STRIPS, 1.0)
		var center := origin + Vector2(r * sin(TAU * f) * C.ECHO_SHEAR, r * (2 * f - 1))
		var half := Vector2.RIGHT * r * sin(PI * f)
		draw_line(center - half, center + half, Color(C.ECHO_INK, C.ECHO_SOURCE_ALPHA), C.NOISE_WIDTH)
	for i in range(at, maxi(0, at - C.STEP_TICKS), -1):
		if tape.footfall(i):
			var age := float(at - i) / C.STEP_TICKS
			draw_arc(tape.point(i), lerpf(r, C.ECHO_WAVE, age), 0, TAU, C.SEGMENTS,
				Color(C.ECHO_INK, (1.0 - age) * C.ECHO_SOURCE_ALPHA), C.NOISE_WIDTH, true)
			break
