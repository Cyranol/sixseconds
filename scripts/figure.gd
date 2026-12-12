extends Node2D

const C := preload("res://scripts/config.gd")
enum { RUNNER, GUARD, DOG }

var kind: int
var ink: Color
var facing := 1.0
var phase := 0.0
var stride := 0.0
var low := false
var calling := false

func _init(role: int, color: Color) -> void:
	kind = role
	ink = color

# 身体保持直立，外层的光锥和方向标仍随真实朝向旋转。
func pose(transform_2d: Transform2D, distance: float, crouched := false, sound := false) -> void:
	rotation = -transform_2d.get_rotation()
	var side := signf(transform_2d.x.x) if absf(transform_2d.x.x) > C.FIGURE_FLIP else facing
	# 出生或载入检查点时的坐标跳变不算一步。
	var moving := distance > 0 and distance < C.CELL
	phase = fposmod(phase + distance / C.FIGURE_STRIDE, 1.0) if moving else 0.0
	var step := sin(phase * TAU)
	if side == facing and stride == step and low == crouched and calling == sound:
		return
	facing = side
	stride = step
	low = crouched
	calling = sound
	queue_redraw()

# 以一格为画布绘制剪影和亮面，局部坐标原点即原角色中心。
func patch(color: Color, xy: Array, outline := false) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	if outline:
		points.append(points[0])
		draw_polyline(points, C.OUTLINE, C.FIGURE_PEN * 2)
		points.resize(points.size() - 1)
	draw_colored_polygon(points, color)

func _draw() -> void:
	draw_set_transform(Vector2(0, 13), 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 14, C.FIGURE_SHADOW)
	draw_set_transform(Vector2.ZERO, 0, Vector2(facing, 1))
	if kind == DOG:
		hound()
	else:
		person()

func person() -> void:
	var hero := kind == RUNNER
	var cloth := C.HOOD if hero else C.UNIFORM
	var swing := stride * C.FIGURE_SWING
	var bend := 4.0 if low else 0.0
	var rise := bend - absf(stride)
	for leg in [-1, 1]:
		var x: float = leg * (5 + swing + bend * 0.5)
		var y := 15 - maxf(0, leg * swing)
		var knee: float = x + bend * 0.75
		patch(C.OUTLINE, [leg*3-4,5, leg*3+3,5, knee+3,10, x+3,y-2, x+5,y-1, x+5,y+2, x-4,y+2])
		patch(cloth, [leg*3-2,7, leg*3+2,8, knee+2,10, x+2,y-2, x-2,y-3])
		draw_line(Vector2(x-2,y), Vector2(x+3,y), ink, 2)
	draw_set_transform(Vector2(0, rise), 0, Vector2(facing, 1))
	patch(cloth, [-7,-1, 6,-1, 8,8, -1,9, -9,7], true)
	patch(ink, [1,0, 7,0, 8,7, 3,6])
	patch(C.VISOR, [-7,5, 6,7, 7,9, -8,8])
	patch(C.WALL_TOP, [-1,6, 2,6, 2,8, -1,8])
	patch(C.OUTLINE, [-10,-1, -4,0, -6+swing,8, -13+swing,7])
	patch(ink, [-10,0, -6,1, -7+swing,6, -11+swing,5])
	patch(C.OUTLINE, [5,1, 14,-2, 14,4, 7,6])
	patch(ink, [5,2, 11,0, 11,3, 7,5])
	if hero:
		draw_line(Vector2(13,-1), Vector2(13,3), C.PAPER, 3)
		patch(C.EMBER, [-4,1, -18,4+swing, -14,swing, -18,-3+swing, -5,-3])
	else:
		patch(ink, [-12,-2, -6,-2, -5,3, -12,4])
		draw_line(Vector2(-13,2), Vector2(-13,-12), C.OUTLINE, 4)
		draw_line(Vector2(-13,-9), Vector2(-13,-13), ink, 2)
		patch(C.VISOR, [-4,1, 4,1, 3,6, -3,6])
		patch(ink, [-3,2, 3,2, 0,5])
	var lean := (3.0 if low else 0.0) + absf(stride)
	draw_set_transform(Vector2(lean * facing, rise), 0, Vector2(facing, 1))
	if hero:
		patch(C.HOOD, [-10,-5, -8,-12, -3,-16, 4,-16, 10,-10, 9,-5, 6,-2, -7,-2], true)
		patch(ink, [-9,-8, -5,-15, 3,-16, 10,-10, 0,-12])
		patch(C.VISOR, [-5,-8, 2,-12, 10,-9, 8,-3, 1,-2, -5,-4])
		patch(ink, [-2,-8, 9,-9, 7,-6, 2,-5])
		patch(C.PAPER, [5,-8, 9,-9, 7,-6, 5,-6])
		patch(C.SCARF, [-9,-3, 0,-2, 7,-3, 5,1, -3,3, -9,1])
		patch(C.PULSE, [-9,-3, 0,-2, 7,-3, 4,-1, -3,0, -9,-1])
	else:
		patch(ink, [-9,-3, -10,-12, -6,-16, 6,-16, 10,-12, 10,-4, 6,-1, -6,-1], true)
		patch(ink.lightened(0.5), [-8,-12, -5,-16, 5,-16, 7,-14, -5,-14])
		patch(C.VISOR, [-5,-10, 11,-10, 10,-4, 0,-4, -4,-6])
		patch(C.PAPER, [0,-8, 9,-8, 8,-6, 2,-6])
		patch(cloth, [-10,-9, -6,-9, -6,-3, -10,-4])
		draw_line(Vector2(-7,-11), Vector2(12,-11), ink, 3)
		patch(C.VISOR, [-4,-16, 0,-16, 0,-12, -4,-12])
		patch(C.PAPER, [-3,-15, -1,-15, -2,-13])

func hound() -> void:
	var wag := stride * C.FIGURE_SWING
	patch(ink, [-8,6, -15,4, -18,-2+wag, -17,-7+wag, -13,-5+wag, -12,-1+wag, -7,1], true)
	patch(C.DOG_CHEST, [-18,-2+wag, -17,-7+wag, -13,-5+wag, -13,-3+wag])
	for x in [-8, 5]:
		patch(C.DOG_COAT, [x,5, x+5,5, x+5-wag,12, x+1-wag,12], true)
	patch(C.DOG_COAT, [-12,6, -11,1, -7,-1, 0,-1, 5,-7, 10,-1, 8,8, -6,8], true)
	patch(ink, [-12,6, -11,1, -7,-1, 2,-2, -1,3, -7,3])
	patch(C.DOG_CHEST, [1,0, 10,-1, 7,10, 4,6])
	for x in [-9, 4]:
		var foot: float = x + wag - 1
		patch(ink, [x-2,5, x+2,5, foot+2,11, foot+3,12, foot+3,14, foot-2,14], true)
		patch(C.DOG_CHEST, [foot-2,11, foot+2,11, foot+3,14, foot-2,14])
	patch(ink, [-2,-4, -3,-11, 0,-14, 5,-12, 9,-12, 12,-15, 13,-8, 16,-5, 15,-1, 10,1, 3,0], true)
	patch(C.DOG_COAT, [0,-14, 4,-11, 1,-5, -4,-5, -5,-10], true)
	patch(ink, [-5,-10, 0,-14, 3,-12, -1,-11, -4,-6])
	patch(C.DOG_CHEST, [1,-4, 6,-6, 9,-11, 11,-6, 15,-6, 16,-3, 12,1, 6,1])
	draw_circle(Vector2(6,-7), 1.9, C.VISOR)
	draw_circle(Vector2(12,-8), 1.4, C.VISOR)
	draw_circle(Vector2(6.5,-7.5), 0.65, C.PAPER)
	patch(C.VISOR, [10,-5, 16,-5, 15,-2, 12,-2])
	patch(C.EMBER, [-2,-3, 4,0, 10,1, 9,4, 3,3, -3,0])
	draw_circle(Vector2(4,3), 2.1, C.PULSE)
	if calling:
		for r in [C.FRAME, C.FRAME + C.BEVEL]:
			draw_arc(Vector2(13,-4), r, -PI/4, PI/4, C.SEGMENTS, ink, C.EDGE)
