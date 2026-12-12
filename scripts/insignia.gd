extends Node2D

const C := preload("res://scripts/config.gd")
var room: int
var ink: Color

func _init(stage: int, diameter: float) -> void:
	room = stage
	ink = C.ROOMS[stage].accent
	scale = Vector2.ONE * diameter / 24.0

# 共用 24 × 24 的局部画布，中心为原点。
func face(color: Color, xy: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	draw_colored_polygon(points, color)

func _draw() -> void:
	match room:
		C.Room.POWER:
			face(ink, [-1,-11, 8,-11, 2,-2, 9,-2, -6,11, -2,2, -9,2])
			face(C.PAPER, [-1,-11, 8,-11, 2,-2])
		C.Room.ARCHIVE:
			face(ink, [-11,-8, -4,-8, -1,-5, 9,-5, 9,8, -11,8])
			draw_rect(Rect2(-9,-3, 16,5), C.PAPER)
			face(C.FRAME_INK, [-8,-1, 9,-1, 9,8, -11,8])
			face(ink, [-6,1, 11,1, 8,8, -10,8])
		C.Room.GARAGE:
			face(ink, [-11,-1, -8,-3, -6,-8, 6,-8, 8,-3, 11,-1, 11,6, -11,6])
			face(C.FRAME_INK, [-5,-6, 5,-6, 6,-2, -6,-2])
			draw_rect(Rect2(-3,2, 6,2), C.FRAME_INK)
			for x in [-7, 7]:
				draw_rect(Rect2(x-2,6, 4,3), ink)
				draw_circle(Vector2(x,2), 1.6, C.PAPER)
		C.Room.CANTEEN:
			face(ink, [-10,-10, -8,-10, -8,-4, -6,-4, -6,-10, -4,-10, -4,-4,
				-2,-4, -2,-10, 0,-10, 0,-2, -3,1, -3,10, -7,10, -7,1, -10,-2])
			face(C.PAPER, [3,-4, 5,-8, 9,-11, 9,2, 3,2])
			draw_rect(Rect2(5,2, 4,8), ink)
		C.Room.SERVER:
			for y in [-11, -3, 5]:
				face(ink, [-10,y+2, -8,y, 10,y, 10,y+4, 8,y+6, -10,y+6])
				draw_rect(Rect2(-7,y+2, 8,2), C.FRAME_INK)
				draw_circle(Vector2(6,y+3), 1.5, C.PAPER)
		C.Room.SURGERY:
			draw_rect(Rect2(-4,-10, 8,20), ink)
			draw_rect(Rect2(-10,-4, 20,8), ink)
			draw_polyline(PackedVector2Array([Vector2(-10,0), Vector2(-4,0), Vector2(-1,-3),
				Vector2(1,3), Vector2(4,0), Vector2(10,0)]), C.FRAME_INK, 2, true)
		C.Room.ROOF:
			var tip := Vector2(0,-3)
			for side in [0.0, PI]:
				for r in [5, 9]:
					draw_arc(tip, r, side - PI/4, side + PI/4, 10, ink, 2.3, true)
			face(ink, [-6,11, -1,-3, 1,-3, 6,11, 3,11, 2,8, -2,8, -3,11])
			draw_circle(tip, 2.1, C.PAPER)
		C.Room.CLOCK:
			face(ink, [-8,-10, 8,-10, 8,-6, 2,0, 8,6, 8,10, -8,10, -8,6, -2,0, -8,-6])
			face(C.FRAME_INK, [-5,-7, 5,-7, 0,-2])
			face(C.PAPER, [-5,7, 0,3, 5,7])
