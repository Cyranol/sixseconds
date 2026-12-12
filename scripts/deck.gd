extends Node2D

# 静态地面和墙面在同一画布绘制，不参与碰撞或视野计算。
const C := preload("res://scripts/config.gd")
var walls: Array[Rect2]
var size: Vector2

func _init(bounds: Vector2, areas: Array[Rect2]) -> void:
	size = bounds
	walls = areas

func _draw() -> void:
	var pitch := int(C.DECK_PITCH)
	for y in range(0, int(size.y), pitch):
		for x in range(0, int(size.x), pitch):
			var tile := Rect2(x, y, pitch, pitch)
			if (x + y) % (pitch * 2) == 0:
				draw_rect(tile, C.DECK_STEEL)
			draw_rect(tile, C.GRID, false, C.THIN)
			draw_rect(Rect2(tile.position + Vector2.ONE * C.BEVEL, Vector2.ONE * C.EDGE), C.DECK_BOLT)
	# 高窗在地面留下斜向的余晖。
	for origin in [C.CENTER, Vector2(size.x / 2, C.CENTER.y)]:
		for i in C.WINDOW_BANDS:
			var p: Vector2 = origin + Vector2.RIGHT * i * C.WINDOW_GAP
			var q := p + Vector2.RIGHT * C.FRAME
			var ray := C.DECK_SLOPE * size.y / 2
			draw_polygon([p, q, q + ray, p + ray], [C.WINDOW_LIGHT, C.WINDOW_LIGHT, Color.TRANSPARENT, Color.TRANSPARENT])
	for wall in walls:
		for i in C.SHADOW_LAYERS:
			var shade := wall.grow(i * C.EDGE)
			shade.position.y += C.FRAME
			draw_rect(shade, C.DECK_SHADOW)
	for i in walls.size():
		bulkhead(walls[i], i)
	for i in range(0, walls.size(), C.LIGHT_PITCH):
		var wall := walls[i]
		if wall.size.x >= size.x or wall.size.y >= size.y - C.CELL * 2:
			continue
		var lamp := Vector2(wall.get_center().x, wall.end.y - C.EDGE)
		var warm := i % (C.LIGHT_PITCH * 2) == 0
		strip(lamp, Vector2.RIGHT, C.DECK_LIGHT if warm else C.DECK_ICE)
	for side in [Vector2.RIGHT, Vector2.LEFT]:
		for i in C.SIDE_LIGHTS:
			var x := C.CELL if side == Vector2.RIGHT else size.x - C.CELL
			var y := size.y * (i + 0.5) / C.SIDE_LIGHTS
			strip(Vector2(x, y), Vector2.DOWN, C.DECK_LIGHT if i % 2 == 0 else C.DECK_ICE)

func strip(p: Vector2, axis: Vector2, ink: Color) -> void:
	var half := axis * C.STRIP_LENGTH / 2
	draw_line(p - half, p + half, C.FRAME_INK, C.FRAME)
	var colors := PackedColorArray([Color(ink, C.LIGHT_SPILL), Color(ink, 0), Color(ink, 0)])
	var edge := p + Vector2.RIGHT * C.LIGHT_POOL
	for i in range(1, C.SEGMENTS + 1):
		var next := p + Vector2.from_angle(TAU * i / C.SEGMENTS) * C.LIGHT_POOL
		draw_polygon([p, edge, next], colors)
		edge = next
	draw_line(p - half, p + half, ink, C.EDGE)
	draw_line(p - half, p + half, C.PAPER, C.THIN)

func bulkhead(area: Rect2, index: int) -> void:
	var face := Rect2(area.position, area.size - Vector2.DOWN * C.BEVEL)
	draw_rect(area, C.WALL_SIDE)
	draw_rect(face, C.WALL)
	draw_rect(face.grow(-C.THIN), C.METAL, false, C.THIN)
	draw_line(face.position, Vector2(face.end.x, face.position.y), C.WALL_TOP)
	var along := Vector2.RIGHT if face.size.x > face.size.y else Vector2.DOWN
	var across := Vector2.ONE - along
	var span := face.size.dot(along)
	var width := face.size.dot(across)
	for i in range(int(C.DECK_PITCH), int(span) - int(C.FRAME), int(C.DECK_PITCH)):
		var p := face.position + along * i
		draw_line(p, p + across * width, C.SEAM, C.THIN)
		draw_line(p + along, p + along + across * width, C.METAL, C.THIN)
	if span >= C.CELL * 2:
		var vent := face.position + Vector2.ONE * C.BEVEL
		for i in C.VENT_SLOTS:
			var p := vent + Vector2.RIGHT * C.VENT_PITCH * i
			draw_line(p + Vector2.RIGHT * C.BEVEL, p + Vector2.DOWN * C.VENT_LENGTH, C.SEAM, C.EDGE, true)
		var tail := face.end - Vector2.ONE * C.BEVEL
		draw_line(tail, tail - along * C.ICON_SIZE, C.WALL_TOP, C.EDGE)
	if width >= C.CELL and index % 2 == 0:
		var center := face.get_center()
		for i in range(-C.VENT_SLOTS, C.VENT_SLOTS + 1):
			var p := center + along * i * C.VENT_PITCH
			draw_line(p - across * C.FRAME, p + across * C.FRAME, C.SEAM, C.EDGE)
