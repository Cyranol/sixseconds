extends Node2D

# 标题插画。静态远景只绘制一次，时标与围巾使用单独的画布。
const C := preload("res://scripts/config.gd")
var hand: Node2D
var scarf: Polygon2D
var cover: bool
var bounds: Rect2

func _init(is_home: bool) -> void:
	cover = is_home

func _ready() -> void:
	get_viewport().size_changed.connect(queue_redraw)
	if not cover:
		set_process(false)
		return
	hand = Node2D.new()
	hand.position = C.DISC_CENTER
	add_child(hand)
	hand.draw.connect(draw_hand)
	scarf = Polygon2D.new()
	scarf.position = Vector2(927, 358)
	scarf.polygon = PackedVector2Array([Vector2.ZERO, Vector2(71,-14), Vector2(122,-4),
		Vector2(185,-24), Vector2(249,-15), Vector2(194,-10), Vector2(140,13),
		Vector2(80,4), Vector2(41,18), Vector2(0,14)])
	scarf.vertex_colors = PackedColorArray([C.SCARF,C.EMBER,C.SCARF,C.EMBER,C.PULSE,
		C.SCARF,C.SCARF,C.SCARF,C.SCARF,C.SCARF])
	add_child(scarf)

func _process(_delta: float) -> void:
	var seconds := Time.get_ticks_msec() / float(C.MS_PER_SECOND)
	hand.rotation = TAU * fmod(seconds, C.HAND_SECONDS) / C.HAND_SECONDS
	hand.modulate.a = smoothstep(-C.WASH_ALPHA,C.WASH_ALPHA,cos(hand.rotation))
	scarf.rotation = sin(TAU * seconds / C.WIND_SECONDS) * C.SCARF_SWAY

func draw_hand() -> void:
	var tip := Vector2.UP * (C.DISC_RADIUS + C.FRAME)
	hand.draw_arc(Vector2.ZERO, tip.length(), -PI / 2 - TAU / C.BRAND_BARS, -PI / 2, C.SEGMENTS, C.PULSE, C.EDGE, true)
	hand.draw_circle(tip, C.BEVEL + C.EDGE, Color(C.PULSE, C.HALO_ALPHA))
	hand.draw_circle(tip, C.BEVEL, C.SUN_HIGH)

# 插画路径采用 1280 × 960 画布坐标。
func shape(ink: Color, xy: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		points.append(Vector2(xy[i], xy[i + 1]))
	draw_colored_polygon(points, ink)

func wash(area: Rect2, a: Color, b: Color, vertical := true) -> void:
	draw_polygon(PackedVector2Array([area.position, Vector2(area.end.x,area.position.y),
		area.end, Vector2(area.position.x,area.end.y)]),
		PackedColorArray([a,a,b,b] if vertical else [a,b,b,a]))

func sky(rng: RandomNumberGenerator) -> void:
	draw_rect(bounds, C.SKY_TOP)
	wash(Rect2(bounds.position.x,0,bounds.size.x,374), C.SKY_TOP, C.SKY_MIDDLE)
	wash(Rect2(bounds.position.x,374,bounds.size.x,330), C.SKY_MIDDLE, C.SKY_HORIZON)
	for i in 145:
		var star := Vector2(rng.randf_range(380,bounds.end.x), rng.randf_range(bounds.position.y,415))
		draw_circle(star, rng.randf_range(0.4,1.4), Color(C.PAPER, rng.randf_range(0.12,0.6)))
	if not cover:
		return
	var center := C.DISC_CENTER
	var r := C.DISC_RADIUS
	for i in range(36,0,-1):
		draw_circle(center, r + i * 4, Color(C.EMBER, 0.006))
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in C.DISC_SEGMENTS:
		var dir := Vector2.from_angle(TAU * i / C.DISC_SEGMENTS)
		points.append(center + dir * r)
		colors.append(C.SUN_HIGH.lerp(C.SUN_LOW, (dir.y + 1.0) / 2))
	draw_polygon(points, colors)
	for i in range(0, int(r), 7):
		var span := sqrt(r*r - i*i)
		draw_line(center + Vector2(-span,i), center + Vector2(span,i), Color(C.SKY_TOP,i / (r*2)), 1+i/r*3)
	draw_arc(center,r + C.FRAME,0,TAU,C.DISC_SEGMENTS,Color(C.SUN_HIGH,0.38),C.THIN,true)
	for i in C.DIAL_MARKS:
		var axis := Vector2.from_angle(TAU * i / C.DIAL_MARKS)
		var major := i % C.DIAL_MAJOR == 0
		var p := center + axis * (r + 18)
		draw_line(p, p + axis * (13 if major else 4), Color(C.SUN_HIGH,0.9 if major else 0.48), 2 if major else 1, true)
	for i in 30:
		var x := rng.randf_range(415,1280)
		var y := rng.randf_range(240,535)
		var w := rng.randf_range(36,229)
		shape(Color(C.SKY_TOP, rng.randf_range(0.04,0.18)), [x,y,x+w,y-3,x+w*0.56,y+3,x-15,y+3])

func city(rng: RandomNumberGenerator) -> void:
	for layer in C.SKY_LAYERS:
		var x := 300 if bounds.position.x == 0 else int(bounds.position.x) - int(C.CELL)
		var ink: Color = layer[4]
		while x < bounds.end.x:
			var w := rng.randi_range(layer[2],layer[3])
			var y: int = layer[0] - rng.randi_range(0,layer[1])
			draw_rect(Rect2(x,y,w,bounds.end.y-y),ink)
			draw_rect(Rect2(x,y,w/5,bounds.end.y-y),ink.lightened(0.045))
			draw_rect(Rect2(x+w/4,y-w/5,w/2,w/5),ink)
			if rng.randf() < 0.48:
				var tip := Vector2(x+w/2,y-rng.randi_range(28,85))
				draw_line(tip,Vector2(tip.x,y),ink,2)
				draw_circle(tip,2,C.EMBER)
			for sy in range(y+9,y+148,11):
				for sx in range(x+4,x+w-5,9):
					if rng.randf() < 0.19:
						var light: Color = C.SKY_LIGHTS[rng.randi() % C.SKY_LIGHTS.size()]
						draw_rect(Rect2(sx,sy,4,2),Color(light,rng.randf_range(0.23,0.85)))
			x += w + rng.randi_range(-4,5)
	# 前景电塔和悬索。
	for mast in [Vector2(618,367),Vector2(1222,256)]:
		draw_line(mast,mast+Vector2.DOWN*400,C.OUTLINE,5)
		for i in 5:
			var cross: Vector2 = mast + Vector2.DOWN * (38+i*27)
			draw_line(cross-Vector2.RIGHT*25,cross+Vector2.RIGHT*25,C.OUTLINE,4)
		draw_circle(mast,6,Color(C.EMBER,0.25))
		draw_circle(mast,2.5,C.EMBER)
	for cable in [0,1,2]:
		var path := PackedVector2Array()
		for i in C.SEGMENTS+1:
			var t := float(i)/C.SEGMENTS
			path.append(Vector2(618+604*t,430-110*t+sin(PI*t)*(160+cable*42)+cable*18))
		draw_polyline(path,C.OUTLINE,2,true)
		draw_line(path[0],Vector2(314,303+cable*56),C.OUTLINE,2,true)

func rooftop() -> void:
	var end := bounds.end
	var rise := (end.x - C.SCREEN.x) * C.ROOF_SLOPE
	shape(C.OUTLINE,[776,722,end.x,666-rise,end.x,end.y,796,end.y,796,765,776,764])
	shape(C.FOLD,[776,722,1034,689,end.x,665-rise,end.x,714-rise,776,749])
	shape(C.JACKET,[776,749,end.x,714-rise,end.x,732-rise,776,764])
	shape(C.ROOF_LIP,[776,722,1034,689,1136,682,817,721])
	shape(C.RIDGE,[776,749,end.x,714-rise,end.x,716-rise,776,752])
	for x in range(820,int(end.x),83):
		draw_line(Vector2(x,770), Vector2(x,end.y),C.JACKET,3)
	for i in 3:
		draw_line(Vector2(734,839+i*14),Vector2(1024,803+i*14),C.OUTLINE,8,true)
	shape(C.OUTLINE,[821,728,982,705,1252,709,1024,721,894,732])

func figure() -> void:
	# 双腿、重靴和外套下摆。
	shape(C.OUTLINE,[902,489,979,481,1012,557,1007,601,1044,674,1064,689,1062,702,1006,709,994,696,971,634,951,595,936,563,907,610,873,702,884,720,873,728,815,729,817,717,844,705,859,605,879,554])
	shape(C.FOLD,[904,530,886,600,865,615,847,701,856,601,881,532])
	shape(C.JACKET,[958,548,996,563,998,605,1028,672,998,648,976,594])
	shape(C.RIDGE,[988,606,1007,601,1044,674,1028,660])
	shape(C.SKY_MIDDLE,[850,685,876,676,874,684,849,692])
	shape(C.OUTLINE,[896,335,933,327,978,362,988,428,1003,493,1060,554,978,549,935,531,876,564,891,458,868,405,875,368])
	shape(C.JACKET,[918,357,949,352,974,376,978,434,1002,505,1037,541,965,513,932,462,903,469,917,414])
	shape(C.FOLD,[950,368,972,373,985,422,972,408,967,434,948,411])
	shape(C.FOLD,[955,452,1003,523,970,505])
	shape(C.RIDGE,[921,354,951,346,979,370,991,428,972,382])
	shape(C.OUTLINE,[919,402,964,468,960,477,916,416])
	shape(C.RIDGE,[953,454,962,463,956,467,948,458])
	shape(C.JACKET,[904,493,974,471,984,490,954,510,923,513])
	shape(C.FOLD,[897,499,924,493,923,507,894,514])
	shape(C.OUTLINE,[892,482,941,492,982,481,985,490,938,504,891,494])
	shape(C.RIDGE,[939,492,955,489,958,499,940,501])
	shape(C.SKY_TOP,[908,516,897,567,894,551,874,565])
	shape(C.JACKET,[865,605,894,580,910,588,898,610,867,623])
	shape(C.FOLD,[862,622,895,614,892,622,861,629])
	shape(C.FOLD,[974,599,994,588,1004,591,990,598])
	shape(C.JACKET,[844,706,864,698,878,708,856,710,838,722,816,721])
	shape(C.JACKET,[1002,684,1038,677,1050,688,1019,689,1005,699])
	shape(C.OUTLINE,[941,388,954,387,962,432,949,454,919,463,929,433])
	# 遮光兜帽、面罩、衣领及轮廓光。
	shape(C.OUTLINE,[865,313,875,280,899,262,928,268,944,290,947,322,961,348,923,373,883,343,883,330])
	shape(C.FOLD,[865,313,875,280,899,262,928,268,938,283,902,277])
	shape(C.JACKET,[874,306,902,277,931,282,944,314,937,331,925,303,913,293])
	shape(C.RIDGE,[900,262,928,268,944,290,947,322,940,305,926,274])
	shape(C.SKY_TOP,[874,311,907,299,914,320,891,344,878,325])
	shape(C.ACCENT,[876,314,899,311,891,316,879,318])
	shape(C.RIDGE,[880,322,896,320,906,323,888,333])
	shape(C.SKY_TOP,[905,304,917,308,918,329,911,332])
	shape(C.RIDGE,[906,307,911,312,911,324,905,320])
	shape(C.EMBER,[886,340,916,340,944,328,960,341,947,358,912,362,886,349])
	shape(C.SCARF,[886,345,910,352,958,337,949,354,917,373,898,364])
	shape(C.SCARF.darkened(0.4),[942,345,994,371,1056,374,1117,408,1064,391,1012,397,948,359])
	# 前臂托住发光的平板，外沿留出冷色反光。
	shape(C.OUTLINE,[903,373,931,384,929,449,906,472,821,448,812,427,844,419,882,431])
	shape(C.FOLD,[909,373,930,392,924,434,909,450,893,443,898,401])
	shape(C.JACKET,[872,436,902,447,913,461,897,465,846,444])
	shape(C.RIDGE,[842,420,882,431,890,437,864,434])
	shape(C.OUTLINE,[782,397,845,411,861,438,807,427])
	shape(C.ACCENT,[783,396,846,408,852,415,786,401])
	shape(Color(C.CYAN,0.12),[786,396,868,317,899,332,845,410])
	shape(C.CYAN,[872,373,883,364,874,400,879,416,867,398])
	shape(C.OUTLINE,[803,425,816,418,825,420,835,433,827,448,816,443])
	shape(C.FOLD,[804,425,813,415,829,421,813,421,818,437])
	shape(C.CYAN,[808,422,811,414,821,416,815,417])
	shape(C.RIDGE,[893,411,920,420,919,424,892,415])
	shape(C.SKY_TOP,[888,419,914,427,908,444,882,434])

func _draw() -> void:
	bounds = Rect2(-get_viewport().global_canvas_transform.origin, get_viewport_rect().size)
	var rng := RandomNumberGenerator.new()
	rng.seed = C.SKY_SEED
	sky(rng)
	city(rng)
	if cover:
		rooftop()
		figure()
	var shade := C.SKY_SHADE
	if bounds.position.x < 0:
		shade.a = C.TITLE_SHADE
		wash(Rect2(bounds.position, Vector2(-bounds.position.x,bounds.size.y)), Color(shade,C.SIDE_SHADE), shade, false)
	draw_rect(Rect2(0,bounds.position.y,375,bounds.size.y),shade)
	wash(Rect2(375,bounds.position.y,410,bounds.size.y),shade,Color(shade,0.0),false)
	wash(Rect2(bounds.position.x,710,bounds.size.x,bounds.end.y-710),Color(C.SKY_SHADE,0.0),C.SKY_SHADE)
	wash(Rect2(bounds.position.x,bounds.position.y,bounds.size.x,135-bounds.position.y),C.SKY_SHADE,Color(C.SKY_SHADE,0.0))
	if not cover:
		draw_rect(bounds, C.VEIL)

