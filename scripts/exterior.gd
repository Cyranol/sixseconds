extends Node2D

const C := preload("res://scripts/config.gd")
var left: bool
var night: float
var room: Dictionary
var width: float
var wide: bool
var rng := RandomNumberGenerator.new()

static func install(hud: Node2D, stage: int) -> void:
	for first in [true, false]:
		var mask := Control.new()
		mask.clip_contents = true
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(mask)
		var strip := new()
		strip.left = first
		strip.room = C.ROOMS[stage]
		strip.night = float(stage - C.FIRST_STAGE) / (C.STAGES - C.FIRST_STAGE)
		mask.add_child(strip)

func _enter_tree() -> void:
	get_viewport().size_changed.connect(fit)
	fit()

func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(fit)

func fit() -> void:
	var mask: Control = get_parent()
	var margin := get_viewport().global_canvas_transform.origin
	wide = margin.x > 0
	mask.visible = wide or margin.y > 0
	if not mask.visible:
		return
	# 两组画布裁到地图外，左侧以外墙为原点向左画。
	if wide:
		width = margin.x
		mask.size = Vector2(width, C.SCREEN.y)
		mask.position = Vector2(-width if left else C.SCREEN.x, 0)
		position = Vector2(width if left else 0.0, 0)
		scale = Vector2(-1 if left else 1, 1)
	else:
		width = C.SCREEN.x
		mask.size = Vector2(width, margin.y)
		mask.position = Vector2(0, -margin.y if left else C.SCREEN.y)
		scale = Vector2(1, maxf(1, margin.y / C.SCREEN.y))
		position = Vector2(0, 0 if left else margin.y - C.SCREEN.y * scale.y)
	queue_redraw()

func wash(y: float, end: float, top: Color, bottom: Color) -> void:
	draw_polygon([Vector2(0,y), Vector2(width,y), Vector2(width,end), Vector2(0,end)],
		[top, top, bottom, bottom])

func halo(center: Vector2, r: float, ink: Color) -> void:
	var edge := Color(ink, 0)
	var prev := center + Vector2.RIGHT * r
	for i in C.SEGMENTS:
		var next := center + Vector2.from_angle(TAU * (i+1) / C.SEGMENTS) * r
		draw_polygon([center, prev, next], [ink, edge, edge])
		prev = next

func dusk() -> void:
	var glow := (C.DUSK_EAST if left else C.DUSK_WEST).lerp(C.NIGHT_HAZE, night)
	var sky := C.DUSK_GLASS.lerp(C.NIGHT_SKY, night)
	wash(0, C.MAST_TIP, C.SKY_TOP, sky)
	wash(C.MAST_TIP, C.DUSK_LINE, sky, glow)
	wash(C.DUSK_LINE, C.SCREEN.y, glow, C.NIGHT_ROOF)
	for i in ceili(width / C.SKYLINE_LIMIT * C.SKY_SPECKS):
		var p := Vector2(rng.randf() * width, rng.randf_range(C.CELL, C.SUN_LEVEL))
		draw_circle(p, rng.randf_range(C.THIN/2, C.THIN), Color(C.PAPER, rng.randf_range(C.HAZE_ALPHA, C.WINDOW_LIT)))
	if not left and width > C.CELL:
		var r := minf(C.SUN_SIZE, width * C.SUN_SHARE)
		var sun := Vector2(minf(width, C.SKYLINE_LIMIT) * C.SUN_POSITION, C.SUN_LEVEL + C.SUN_FALL * night)
		halo(sun, r * 3, Color(C.SUN_LOW,C.SUN_HALO))
		var disc := PackedVector2Array()
		var colors := PackedColorArray()
		for i in C.DISC_SEGMENTS:
			var dir := Vector2.from_angle(TAU * i / C.DISC_SEGMENTS)
			disc.append(sun + r * dir)
			colors.append(C.SUN_HIGH.lerp(C.SUN_LOW,(dir.y + 1) / 2).lerp(glow,C.SUN_BLEND))
		draw_polygon(disc, colors)
		for i in C.SUN_BANDS:
			var y := r * i / C.SUN_BANDS
			var span := sqrt(r*r - y*y)
			draw_line(sun + Vector2(-span,y), sun + Vector2(span,y), Color(C.DUSK_GLASS, y/r), C.THIN + y/r)
		if night > C.MOON_IN:
			crescent(Vector2(sun.x, C.MAST_TIP), r / 2)
	for i in ceili(width / C.SKYLINE_LIMIT * C.SKY_CLOUDS):
		var p := Vector2(rng.randf() * width, rng.randf_range(C.MAST_TIP,C.DUSK_LINE))
		var length := rng.randf_range(C.CELL, C.SKYLINE_LIMIT)
		draw_colored_polygon([p - Vector2.RIGHT * length / 2, p + Vector2(length/2,-C.EDGE),
			p + Vector2(0, C.EDGE)], Color(C.SKY_TOP, C.HAZE_ALPHA))

func crescent(center: Vector2, r: float) -> void:
	var fade := smoothstep(C.MOON_IN, 1.0, night)
	halo(center, r * 3, Color(C.MOON_LIGHT, C.HAZE_ALPHA * fade))
	var shape := PackedVector2Array()
	for i in C.SEGMENTS + 1:
		var p := Vector2.from_angle(PI * (float(i) / C.SEGMENTS - 0.5)) * r
		shape.append(center + p.rotated(C.MOON_TILT))
	for i in range(C.SEGMENTS-1, 0, -1):
		var p := Vector2.from_angle(PI * (float(i) / C.SEGMENTS - 0.5)) * r
		p.x *= C.MOON_PHASE
		shape.append(center + p.rotated(C.MOON_TILT))
	draw_colored_polygon(shape, Color(C.MOON_LIGHT, fade))

func beacon(at: Vector2) -> void:
	halo(at, C.FACADE_WIDTH, Color(C.EMBER, C.SUN_HALO))
	draw_circle(at, C.EDGE, Color(C.EMBER, C.WINDOW_DIM))
	draw_circle(at, C.EDGE / 2, C.DECK_LIGHT)

func buildings(band: Array) -> void:
	rng.seed = C.SKY_SEED + int(band[0]) + int(left)
	var x := -int(C.FRAME)
	var ink: Color = band[4].lerp(C.NIGHT_ROOF, night / 2)
	while x < width:
		var span := rng.randi_range(band[2], band[3])
		var roof: int = band[0] - rng.randi_range(0, band[1])
		var h := C.SCREEN.y - roof
		var setback := span / 4.0
		var middle := Vector2(x + span / 2.0, roof)
		draw_rect(Rect2(x,roof,span,h), ink)
		draw_rect(Rect2(x+setback,roof-setback/2,span/2.0,setback), ink)
		draw_rect(Rect2(x,roof,setback,h), ink.lightened(C.THIN / C.CELL))
		draw_line(Vector2(x,roof),Vector2(x+span,roof),Color(C.SKY_HORIZON,C.HAZE_ALPHA))
		if rng.randf() < C.SPIRE_CHANCE:
			var top := middle - Vector2.DOWN * rng.randf_range(C.CENTER.y, C.SPIRE_TOP)
			draw_line(middle,top,ink,C.THIN * 2)
			if span >= C.CELL:
				beacon(top)
		var lamp: Color = C.SKY_LIGHTS[rng.randi() % C.SKY_LIGHTS.size()]
		for y in range(roof+C.WINDOW_STEP.y, mini(int(C.SCREEN.y), roof + band[1] * 2), C.WINDOW_STEP.y):
			for col in range(x+C.WINDOW_STEP.x, x+span-C.WINDOW_STEP.x, C.WINDOW_STEP.x):
				if rng.randf() < C.WINDOW_CHANCE:
					draw_rect(Rect2(Vector2(col,y),C.WINDOW_SIZE), Color(lamp,rng.randf_range(C.WINDOW_DIM, C.WINDOW_LIT)))
		x += span - rng.randi_range(0,int(C.EDGE))

func mast() -> void:
	var x := minf(width,C.SKYLINE_LIMIT) * C.MAST_POSITION
	var tip := Vector2(x,C.MAST_TIP)
	var base := Vector2(x,C.MAST_BASE)
	draw_line(tip,base,C.MAST_COLOR,C.EDGE)
	var prev := tip + Vector2.DOWN * C.CELL * 2
	var spread := Vector2.RIGHT * C.EDGE
	for i in C.MAST_GIRDERS:
		var t := float(i+1) / C.MAST_GIRDERS
		var p := (tip + Vector2.DOWN * C.CELL * 2).lerp(base,t)
		var foot := Vector2.RIGHT * (C.EDGE + C.CELL * t * t)
		for sign_x in [-1,1]:
			draw_line(prev + spread * sign_x,p + foot * sign_x,C.MAST_COLOR,C.EDGE,true)
			draw_line(prev + spread * sign_x,p - foot * sign_x,C.MAST_COLOR,C.THIN,true)
		draw_line(p - foot,p + foot,C.MAST_COLOR,C.EDGE)
		prev = p
		spread = foot
	for i in C.SIDE_LIGHTS:
		var point := tip + Vector2.DOWN * (C.CELL + i * C.WIRE_GAP)
		draw_line(point - Vector2.RIGHT*C.FRAME,point + Vector2.RIGHT*C.FRAME,C.MAST_COLOR,C.EDGE)
	beacon(tip)
	# 塔脚始终落在同一座楼的屋顶上。
	var roof := base - Vector2.RIGHT * (spread.x + C.FRAME)
	var span := (spread.x + C.FRAME) * 2
	draw_rect(Rect2(roof,Vector2(span,C.SCREEN.y-base.y)), C.MAST_COLOR)
	draw_rect(Rect2(roof,Vector2(span,C.BEVEL)), C.FACADE_INSET)
	for i in C.BRAND_BARS:
		var p := roof + Vector2(C.FRAME+i*C.BRAND_STEP, C.CENTER.y)
		draw_rect(Rect2(p,C.WINDOW_SIZE),C.RULE)

func cables() -> void:
	var y := C.DUSK_LINE if left else C.MAST_BASE
	for i in C.SIDE_LIGHTS:
		var points := PackedVector2Array()
		for j in C.SEGMENTS + 1:
			var t := float(j) / C.SEGMENTS
			var sag := sin(t * PI) * (C.WIRE_SAG + C.WIRE_GAP * i)
			points.append(Vector2(t * width, y + i*C.BEVEL + sag - t*C.LIGHT_POOL))
		draw_polyline(points,C.OUTLINE,C.THIN if i else C.EDGE,true)

func facade() -> void:
	var h := C.SCREEN.y
	draw_polygon([Vector2.ZERO,Vector2(C.CELL*2,0),Vector2(C.CELL*2,h),Vector2(0,h)],
		[C.FACADE_CAST,Color(C.OUTLINE,0),Color(C.OUTLINE,0),C.FACADE_CAST])
	draw_rect(Rect2(0,0,C.FACADE_WIDTH,h),C.FACADE_INSET)
	draw_rect(Rect2(C.BEVEL,0,C.BEVEL,h),C.OUTLINE)
	draw_rect(Rect2(C.FACADE_WIDTH,0,C.THIN,h),C.METAL)
	for i in C.SIDE_LIGHTS:
		var y := h * (i + 0.5) / C.SIDE_LIGHTS
		var p := Vector2(C.FACADE_LIP, y)
		draw_colored_polygon([Vector2(0,y-C.CELL), p-Vector2.DOWN*C.CENTER.y,
			p+Vector2.DOWN*C.CENTER.y,Vector2(0,y+C.CELL)],C.OUTLINE)
		var ink: Color = room.accent if i % 2 == 0 else room.trim
		halo(p, C.CELL, Color(ink,C.LIGHT_SPILL))
		draw_line(p-Vector2.DOWN*C.FRAME,p+Vector2.DOWN*C.FRAME,ink,C.THIN)
	for y in [0.0, h-C.CELL]:
		draw_rect(Rect2(0,y,width,C.CELL), C.FRAME_INK.lerp(room.floor,C.ROOM_HUD))
		draw_rect(Rect2(0,C.CELL-C.THIN if y == 0 else y,width,C.THIN), C.RULE.lerp(room.accent,C.ROOM_HUD))
		if width > C.CELL * 2:
			for i in C.BRAND_BARS:
				var p := Vector2(width - C.CENTER.x - i*C.BRAND_STEP, y + C.BEVEL)
				draw_line(p,p+Vector2(-C.BEVEL,C.SMALL),room.accent if i == 0 else C.METAL,C.EDGE,true)

func _draw() -> void:
	rng.seed = C.SKY_SEED + int(left)
	dusk()
	for band in C.FAR_TOWERS:
		buildings(band)
	if left and width >= C.CELL * 2:
		mast()
	buildings(C.NEAR_TOWERS)
	if width >= C.CELL * 2:
		cables()
	buildings(C.ROOFTOPS)
	wash(C.MAST_BASE,C.SCREEN.y,Color(C.OUTLINE,0),C.OUTLINE)
	if wide:
		facade()
