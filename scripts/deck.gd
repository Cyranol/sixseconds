extends Node2D

# 仅绘制关卡已有的地面和障碍，选关缩略图与实景共用此画布。
const C := preload("res://scripts/config.gd")
var walls: Array[Rect2]
var size: Vector2
var stage: int
var floor_ink: Color
var light: Color
var wall: Color
var accent: Color
var trim: Color

func _init(bounds: Vector2, areas: Array[Rect2], level: int) -> void:
	size = bounds
	walls = areas
	stage = level
	var room: Dictionary = C.ROOMS[level]
	floor_ink = room.floor
	light = room.light
	wall = room.wall
	accent = room.accent
	trim = room.trim

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),floor_ink)
	pool(size/2, size.x/2, Color(light,C.ROOM_GLOW))
	floor_detail()
	for area in walls:
		for i in C.SHADOW_LAYERS:
			var shade := area.grow(i * C.EDGE)
			shade.position.y += C.FRAME
			draw_rect(shade, C.DECK_SHADOW)
	for i in walls.size():
		bulkhead(walls[i], i)
	for i in range(0,walls.size(),C.LIGHT_PITCH):
		var area := walls[i]
		if area.size.x < size.x and area.size.y < size.y - C.CELL * 2:
			strip(Vector2(area.get_center().x,area.end.y-C.EDGE),Vector2.RIGHT,
				accent if i % (C.LIGHT_PITCH * 2) == 0 else trim)
	for side in [Vector2.RIGHT, Vector2.LEFT]:
		for i in C.SIDE_LIGHTS:
			var x := C.CELL if side == Vector2.RIGHT else size.x - C.CELL
			var y := size.y * (i + 0.5) / C.SIDE_LIGHTS
			strip(Vector2(x, y), Vector2.DOWN, accent if i % 2 == 0 else trim)

func pool(p: Vector2, radius: float, ink: Color) -> void:
	var colors := PackedColorArray([ink, Color(ink,0), Color(ink,0)])
	var edge := p + Vector2.RIGHT * radius
	for i in range(1, C.SEGMENTS + 1):
		var next := p + Vector2.from_angle(TAU * i / C.SEGMENTS) * radius
		draw_polygon([p, edge, next], colors)
		edge = next

func strip(p: Vector2, axis: Vector2, ink: Color) -> void:
	var half := axis * C.STRIP_LENGTH / 2
	draw_line(p - half, p + half, C.FRAME_INK, C.FRAME)
	pool(p, C.LIGHT_POOL, Color(ink,C.LIGHT_SPILL))
	draw_line(p - half, p + half, ink, C.EDGE)
	draw_line(p - half, p + half, C.PAPER, C.THIN)

func floor_detail() -> void:
	var pitch := Vector2(C.DECK_PITCH, C.DECK_PITCH)
	match stage:
		C.Room.ARCHIVE: pitch = Vector2(C.BAY_LENGTH,C.CELL)
		C.Room.CANTEEN: pitch = Vector2.ONE*C.CELL
		C.Room.GARAGE, C.Room.CLOCK: pitch *= 2
	var pale := Color(C.PAPER,C.ROOM_GRID)
	for y in range(0,int(size.y),int(pitch.y)):
		var row := int(y / pitch.y)
		var offset := pitch.x / 2 if stage == C.Room.ARCHIVE and row % 2 else 0.0
		for x in range(-int(offset),int(size.x),int(pitch.x)):
			var tile := Rect2(Vector2(x,y),pitch)
			if (int(x/pitch.x) + row) % 2 == 0:
				draw_rect(tile,Color(C.PAINT,C.ROOM_TILE) if stage == C.Room.CANTEEN else C.DECK_STEEL)
			draw_rect(tile,Color(C.OUTLINE,C.ROOM_GRID) if stage in [C.Room.ARCHIVE,C.Room.CANTEEN] else pale,false,C.THIN)
			if stage in [C.Room.POWER,C.Room.ROOF,C.Room.SERVER]:
				draw_rect(Rect2(tile.position+Vector2.ONE*C.BEVEL,Vector2.ONE*C.EDGE),C.DECK_BOLT)
	match stage:
		C.Room.GARAGE:
			for y in range(int(C.CELL),int(size.y),int(C.BAY_LENGTH+C.BAY_GUTTER)):
				for x in range(int(C.CELL),int(size.x)-int(C.BAY_WIDTH),int(C.BAY_WIDTH)):
					var p := Vector2(x,y)
					var q := p + Vector2(C.BAY_WIDTH,C.BAY_LENGTH)
					draw_polyline([p+Vector2.DOWN*C.BAY_LENGTH,p,p+Vector2.RIGHT*C.BAY_WIDTH,q],Color(C.PAINT,C.ROOM_FOCUS),C.EDGE)
					draw_line(p+Vector2.DOWN*C.BAY_LENGTH,p+Vector2.DOWN*C.BAY_LENGTH+Vector2.RIGHT*C.CENTER.x,Color(accent,C.ROOM_SHINE),C.EDGE)
		C.Room.POWER, C.Room.SERVER:
			for x in range(int(C.CELL*3),int(size.x),int(C.CIRCUIT_STEP)):
				var bend := Vector2(x,C.CIRCUIT_STEP * (1 + (x / int(C.CIRCUIT_STEP)) % 4))
				for lane in [0.0,C.FRAME]:
					var a := bend + Vector2(lane,-lane)
					var b := a + Vector2.ONE * C.CELL
					draw_polyline([Vector2(a.x,0),a,b,Vector2(b.x,size.y)],Color(trim,C.ROOM_WASH),C.EDGE,true)
					draw_circle(b,C.BEVEL,Color(trim,C.ROOM_FOCUS))
		C.Room.CLOCK:
			var center := size / 2
			for i in C.CLOCK_STEPS:
				var axis := Vector2.from_angle(TAU*i/C.CLOCK_STEPS)
				var major := i % C.CLOCK_MAJOR == 0
				draw_line(center+axis*C.CLOCK_RADIUS,center+axis*(C.CLOCK_RADIUS-(C.CELL if major else C.FRAME)),
					C.DIAL_GLOW,C.BEVEL if major else C.EDGE,true)
			for arm in C.CLOCK_ARMS:
				draw_line(center,center+arm*C.CLOCK_RADIUS,C.DIAL_GLOW,C.BEVEL,true)
			draw_circle(center,C.ICON_SIZE,C.DIAL_GLOW)
		C.Room.SURGERY:
			for x in [C.CELL*3,size.x/2,size.x-C.CELL*3]:
				draw_rect(Rect2(x-C.CENTER.x,0,C.CELL,size.y),Color(trim,C.ROOM_GRID))
				for y in range(int(C.CELL*3),int(size.y),int(C.CIRCUIT_STEP)):
					var p := Vector2(x,y)
					for axis in [Vector2.RIGHT,Vector2.DOWN]:
						draw_line(p-axis*C.FRAME,p+axis*C.FRAME,Color(trim,C.ROOM_FOCUS),C.BEVEL)
	if stage not in [C.Room.CLOCK,C.Room.SERVER]:
		for x in [C.CELL,size.x/2]:
			for i in C.WINDOW_BANDS:
				var p := Vector2(x+i*C.WINDOW_GAP*2,0)
				var q := p + Vector2.RIGHT * C.ROOM_WINDOW
				var ray := C.DECK_SLOPE * size.y / 2
				var ink := Color(trim,C.ROOM_WASH) if stage == C.Room.SURGERY else C.ROOM_SUN
				draw_polygon([p,q,q+ray,p+ray],[ink,ink,Color(ink,0),Color(ink,0)])
	var shade := Color(C.OUTLINE,C.ROOM_SHADE)
	var clear := Color(C.OUTLINE,0)
	for corner in [Vector2.ZERO,size]:
		var sign_xy := 1.0 if corner == Vector2.ZERO else -1.0
		var edge: Vector2 = corner+Vector2.RIGHT*size.x*sign_xy
		var fall := Vector2.DOWN*C.CIRCUIT_STEP*sign_xy
		draw_polygon([corner,edge,edge+fall,corner+fall],[shade,shade,clear,clear])

func bulkhead(area: Rect2, index: int) -> void:
	var face := Rect2(area.position, area.size - Vector2.DOWN*C.BEVEL)
	var perimeter := area.size.x == size.x or area.size.y == size.y-C.CELL*2
	var base := wall.lerp(floor_ink,C.ROOM_BAND) if perimeter else wall
	var fill := wall.darkened(C.RECESS)
	draw_rect(area,wall.darkened(C.ROOM_SIDE))
	draw_polygon([face.position, Vector2(face.end.x,face.position.y),face.end,Vector2(face.position.x,face.end.y)],
		[base.lightened(C.ROOM_RIM),base,base.darkened(C.ROOM_SHADE),base])
	draw_rect(face.grow(-C.THIN),base.lightened(C.ROOM_SHINE),false,C.THIN)
	draw_line(face.position,Vector2(face.end.x,face.position.y),C.PAPER,C.THIN)
	# 所有装置都在障碍的局部坐标内绘制，转向不改变碰撞范围。
	var turn := face.size.y > face.size.x
	var origin := Vector2(face.end.x,face.position.y) if turn else face.position
	var angle := PI/2 if turn else 0.0
	var span := Vector2(face.size.y,face.size.x) if turn else face.size
	draw_set_transform(origin,angle)
	var box := Rect2(Vector2.ZERO,span).grow(-C.PANEL_INSET)
	if span.y < C.DECK_PITCH-C.BEVEL:
		partition(span,box,fill,index,perimeter)
	else:
		draw_rect(box,fill)
		match stage:
			C.Room.POWER: transformer(box)
			C.Room.ARCHIVE: shelves(box)
			C.Room.GARAGE:
				if span.x >= C.PANEL_PITCH-C.BEVEL:
					draw_set_transform_matrix(Transform2D(angle,origin).scaled_local(span/C.VEHICLE_GRID))
					car(C.CARS[index % C.CARS.size()])
				else:
					hatching(box)
			C.Room.CANTEEN: table_top(box)
			C.Room.SERVER:
				if box.size.x < C.ROOM_COUNTER: cooling(box)
				else: servers(box)
			C.Room.SURGERY: bed(box)
			C.Room.ROOF: cooling(box)
			C.Room.CLOCK: prism(box)
	draw_set_transform(Vector2.ZERO,0)

func partition(span: Vector2, inner: Rect2, dark: Color, index: int, perimeter: bool) -> void:
	var center := inner.get_center()
	for x in range(int(C.DECK_PITCH),int(span.x-C.FRAME),int(C.DECK_PITCH)):
		draw_line(Vector2(x,0),Vector2(x,span.y),dark,C.THIN)
		draw_line(Vector2(x+C.THIN,0),Vector2(x+C.THIN,span.y),wall.lightened(C.ROOM_SHINE),C.THIN)
	if perimeter:
		for x in range(int(C.CELL),int(span.x-C.CELL),int(C.CIRCUIT_STEP)):
			vent(Vector2(x,center.y),dark)
		return
	if span.x < C.DECK_PITCH:
		return
	match stage:
		C.Room.ARCHIVE:
			shelves(inner)
		C.Room.GARAGE, C.Room.POWER:
			var end := inner.position if index%2 == 0 else Vector2(inner.end.x-C.CABINET_STEP,inner.position.y)
			hatching(Rect2(end,Vector2(C.CABINET_STEP,inner.size.y)))
			if inner.size.x > C.PANEL_PITCH:
				vent(center,dark)
		C.Room.CANTEEN:
			draw_rect(inner,C.ROOM_SERVICE)
			for x in range(int(inner.position.x),int(inner.end.x-C.FRAME),int(C.CABINET_STEP)):
				draw_rect(Rect2(x+C.EDGE,inner.position.y+C.EDGE,minf(C.CABINET_STEP-C.BEVEL,inner.end.x-x-C.EDGE),inner.size.y-C.BEVEL),C.ROOM_TABLE)
		C.Room.SERVER, C.Room.CLOCK:
			draw_rect(inner,wall.darkened(C.ROOM_WASH))
			for side in [-1,1]:
				var line_y: float = center.y + side * C.BEVEL
				draw_rect(Rect2(inner.position.x,line_y-C.EDGE,inner.size.x,C.BEVEL),dark)
				draw_line(Vector2(inner.position.x,line_y),Vector2(inner.end.x,line_y),trim if side > 0 else accent,C.THIN)
			for x in range(int(C.CELL),int(span.x-C.CENTER.x),int(C.DECK_PITCH)):
				draw_rect(Rect2(x,inner.position.y,C.BEVEL,inner.size.y),wall.lightened(C.ROOM_RIM))
		C.Room.SURGERY, C.Room.ROOF:
			vent(center,dark)
			draw_rect(Rect2(inner.end-Vector2(C.FRAME,C.EDGE),Vector2(C.FRAME,C.EDGE)),trim)

func vent(at: Vector2, ink: Color) -> void:
	for i in range(-C.VENT_SLOTS,C.VENT_SLOTS+1):
		var p := at + Vector2(i*C.VENT_PITCH,-C.VENT_LENGTH/2.0)
		draw_line(p,p+Vector2(-C.EDGE,C.VENT_LENGTH),ink,C.EDGE,true)

func hatching(box: Rect2) -> void:
	draw_rect(box,C.GLASS)
	for x in range(int(box.position.x),int(box.end.x-C.BEVEL),int(C.FRAME)):
		var p := Vector2(x,box.end.y)
		draw_line(p,p+Vector2(C.BEVEL,-box.size.y),accent,C.BEVEL,true)

func transformer(box: Rect2) -> void:
	var half := box.size.y / 2
	var n := maxi(1, int((box.size.x - box.size.y) / C.CABINET_STEP))
	var pitch := (box.size.x-box.size.y)/n
	for y in [box.position.y+C.BEVEL,box.end.y-C.BEVEL]:
		draw_line(Vector2(box.position.x,y),Vector2(box.end.x,y),C.COIL,C.EDGE)
	for i in n:
		var p := box.position + Vector2(pitch*(i+0.5),half)
		draw_circle(p,C.CENTER.x,C.FRAME_INK)
		draw_circle(p,C.ICON_SIZE,C.COIL)
		draw_circle(p,C.FRAME,C.GLASS)
		draw_circle(p,C.BEVEL,trim)
		pool(p,half,Color(trim,C.ROOM_HUD))
	var center := box.end - Vector2.ONE*half
	draw_rect(Rect2(center-Vector2.ONE*C.CENTER.x,Vector2.ONE*C.CELL),accent)
	draw_colored_polygon([center+Vector2(-2,-12),center+Vector2(8,-12),center+Vector2(1,-2),
		center+Vector2(8,-2),center+Vector2(-6,12),center+Vector2(-2,2),center+Vector2(-8,2)],C.GLASS)

func shelves(box: Rect2) -> void:
	draw_rect(box,C.ROOM_SHELF)
	var rows := maxi(1,roundi(box.size.y/C.CELL))
	var step := box.size.y / rows
	for row in rows:
		for i in int(box.size.x / C.BOOK_STEP):
			var tab := i % C.RACK_BARS == 0
			var p := box.position+Vector2(i*C.BOOK_STEP,row*step)+Vector2.ONE*C.THIN
			var ink: Color = C.BINDERS[(i*i+row+i/2+int(box.size.x)) % C.BINDERS.size()]
			if tab:
				p.y += C.EDGE
			draw_rect(Rect2(p,Vector2(C.BOOK_STEP-C.THIN*2,step-C.EDGE-(C.EDGE if tab else 0.0))),ink)
			draw_rect(Rect2(p+Vector2.ONE*C.THIN,Vector2(C.FOLDER_TAB,C.EDGE if tab else C.THIN)),C.PAINT)

# 车身轮廓在同一个局部画布内，最外侧轮胎也在障碍范围内。
func car(ink: Color) -> void:
	draw_rect(Rect2(1,1,98,48),wall.darkened(C.RECESS))
	draw_colored_polygon([Vector2(6,8),Vector2(16,4),Vector2(86,4),Vector2(95,10),
		Vector2(95,40),Vector2(86,46),Vector2(16,46),Vector2(6,42)],ink)
	draw_colored_polygon([Vector2(18,9),Vector2(60,7),Vector2(77,11),Vector2(77,39),
		Vector2(60,43),Vector2(18,41),Vector2(23,25)],C.GLASS)
	draw_colored_polygon([Vector2(60,8),Vector2(77,12),Vector2(77,17),Vector2(64,26)],C.WALL_TOP)
	draw_rect(Rect2(31,10,28,30),ink)
	draw_rect(Rect2(33,14,24,22),ink.lightened(C.ROOM_RIM))
	draw_line(Vector2(69,13),Vector2(73,25),C.ROOM_TINT,C.BEVEL)
	for y in [4,43]:
		for x in [16,74]:
			draw_rect(Rect2(x,y,12,3),C.FRAME_INK)
	draw_rect(Rect2(33,10,24,2),ink.lightened(C.ROOM_SHINE))
	for y in [9,35]:
		draw_rect(Rect2(90,y,4,6),C.PAINT)
		draw_rect(Rect2(7,y,3,6),C.DECK_LIGHT)
		draw_line(Vector2(80,y+3),Vector2(88,y+3),ink.darkened(C.ROOM_FOCUS),C.THIN)
	draw_rect(Rect2(92,19,2,12),C.GLASS)

func table_top(box: Rect2) -> void:
	draw_rect(box,C.ROOM_TABLE)
	draw_rect(box.grow(-C.EDGE),C.PAINT,false,C.THIN)
	var count := maxi(1,roundi(box.size.x / C.DECK_PITCH))
	var step := box.size.x / count
	for i in count:
		var p := Vector2(box.position.x+(i+0.5)*step,box.get_center().y)
		if box.size.y > C.DECK_PITCH:
			# 方形备餐台的托盘与窄餐桌用不同的陈设。
			draw_rect(Rect2(p-Vector2(C.CENTER.x+C.EDGE,C.CELL),Vector2(C.CELL+C.BEVEL,C.DECK_PITCH)),C.ROOM_TRAY)
			for side in [-1,1]:
				var pan := p + Vector2.DOWN*C.CENTER.y*float(side)
				draw_rect(Rect2(pan-C.CENTER+Vector2.ONE*C.EDGE, C.CENTER*2-Vector2.ONE*C.BEVEL),C.PAINT)
				draw_circle(pan,C.FRAME,C.ROOM_LEAF if side == 1 else accent)
				draw_circle(pan+Vector2.UP*C.EDGE,C.BEVEL,C.PAINT)
			continue
		var mat := Rect2(p-Vector2(C.CENTER.x+C.BEVEL,C.CENTER.y),Vector2(C.CABINET_STEP+C.BEVEL,C.CELL))
		draw_rect(mat,C.ROOM_TRAY)
		draw_circle(p+Vector2.DOWN*C.EDGE,C.PLATE_RADIUS,C.ROOM_SERVICE)
		draw_circle(p,C.PLATE_RADIUS,C.ROOM_PLATE)
		draw_circle(p,C.FRAME,C.ROOM_TEAL)
		draw_circle(p,C.FRAME-C.THIN,C.PAPER)
		for side in [-1,1]:
			var a: Vector2 = p+Vector2.RIGHT*(C.CENTER.x+C.THIN)*side
			draw_line(a-Vector2.DOWN*C.FRAME,a+Vector2.DOWN*C.FRAME,C.PAPER,C.THIN*2)
		draw_circle(p+Vector2(C.CENTER.x,-C.FRAME),C.EDGE,C.PAPER)

func servers(box: Rect2) -> void:
	var count := maxi(1,int(box.size.x/C.CABINET_STEP))
	var pitch := box.size.x/count
	for i in count:
		var p := box.position + Vector2.RIGHT*pitch*i
		var width := pitch-C.EDGE
		draw_rect(Rect2(p,Vector2(width,box.size.y)),C.ROOM_RACK)
		draw_rect(Rect2(p,Vector2(width,C.EDGE)),trim if i % 2 else C.SERVER_LED)
		for j in C.RACK_BARS:
			var at := p+Vector2(C.EDGE,(box.size.y-C.BEVEL)*(j+1)/(C.RACK_BARS+1))
			draw_rect(Rect2(at,Vector2(width-C.BEVEL,C.BEVEL)),C.GLASS)
			draw_rect(Rect2(at+Vector2.RIGHT*C.RACK_STEP,Vector2(width/2,C.THIN)),C.ROOM_DISK)
			draw_rect(Rect2(at,Vector2.ONE*C.EDGE),accent if (i+j)%2 else C.SERVER_LED)

func bed(box: Rect2) -> void:
	var pad := box.grow(-C.BEVEL)
	var mid := box.get_center()
	draw_rect(box,C.ROOM_CABINET)
	if box.size.x < C.PANEL_PITCH:
		draw_rect(pad,C.MEDICAL_GREEN)
		var seal := Vector2(pad.position.x+C.CENTER.x,mid.y)
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(seal-axis*C.FRAME,seal+axis*C.FRAME,trim,C.BEVEL)
		for x in [pad.end.x-C.FRAME,pad.end.x-C.BEVEL]:
			draw_rect(Rect2(x,mid.y-C.FRAME,C.EDGE,C.FRAME*2),floor_ink)
		return
	draw_rect(pad,C.MEDICAL_GREEN)
	draw_rect(Rect2(pad.position+Vector2.ONE*C.EDGE,Vector2(C.CENTER.x,pad.size.y-C.EDGE*2)),C.PAPER)
	for x in [pad.position.x+C.CELL,pad.end.x-C.CELL]:
		draw_line(Vector2(x,pad.position.y),Vector2(x,pad.end.y),floor_ink,C.EDGE)
		draw_line(Vector2(x+C.EDGE,pad.position.y),Vector2(x+C.EDGE,pad.end.y),accent,C.THIN)
	var monitor := Vector2(mid.x,box.position.y+C.BEVEL)
	draw_rect(Rect2(monitor-Vector2(22,10),Vector2(44,20)),C.GLASS)
	draw_polyline([monitor+Vector2(-18,0),monitor+Vector2(-7,0),monitor+Vector2(-3,-6),
		monitor+Vector2(2,6),monitor+Vector2(6,0),monitor+Vector2(18,0)],accent,C.THIN*2,true)

func cooling(box: Rect2) -> void:
	var count := maxi(1, int(box.size.x / box.size.y))
	var step := box.size.x / count
	var r := minf(step,box.size.y)/2-C.EDGE
	for i in count:
		var p := Vector2(box.position.x+step*(i+0.5),box.get_center().y)
		draw_circle(p,r,C.FRAME_INK)
		draw_arc(p,r,0,TAU,C.SEGMENTS,wall,C.THIN,true)
		for blade in C.FAN_BLADES:
			var v := Vector2.from_angle(TAU*blade/C.FAN_BLADES)*(r-C.EDGE)
			draw_colored_polygon([p,p+v,p+v.rotated(PI/C.FAN_BLADES),p+v.rotated(TAU/C.FAN_BLADES)/2],C.VANE_COLOR)
		draw_circle(p,r*C.FAN_HUB,C.GLASS)
		draw_circle(p,C.EDGE,trim)

func prism(box: Rect2) -> void:
	if box.size.x < C.PANEL_PITCH:
		var middle := box.get_center()
		draw_circle(middle,C.CENTER.x,wall.darkened(C.ROOM_BAND))
		draw_arc(middle,C.CENTER.x,0,TAU,C.SEGMENTS,wall.lightened(C.ROOM_RIM),C.EDGE,true)
		for arm in C.CLOCK_ARMS:
			draw_line(middle,middle+arm*C.ICON_SIZE,trim,C.EDGE,true)
		draw_circle(middle,C.EDGE,accent)
		return
	var a := box.position
	var b := box.end
	var skew := Vector2.RIGHT*box.size.y/2
	var top := Vector2(b.x,a.y)
	var low := Vector2(a.x,b.y)
	draw_polygon([a,top,b,low],[wall,trim,wall,accent])
	draw_colored_polygon([a+skew,top,b-skew,low],wall.darkened(C.ROOM_HUD))
	draw_line(a+skew,low,accent,C.EDGE,true)
	draw_line(b-skew,top,trim,C.EDGE,true)
	for i in C.BRAND_BARS:
		var p := box.get_center() + Vector2.RIGHT * (i-(C.BRAND_BARS-1)/2.0)*C.BRAND_STEP
		draw_line(p+Vector2(-C.BEVEL,C.FRAME),p+Vector2(C.BEVEL,-C.FRAME),Color(C.PAPER,C.ROOM_TRIM),C.EDGE,true)
