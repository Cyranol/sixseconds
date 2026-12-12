extends RefCounted

const C := preload("res://scripts/config.gd")
const Nav := preload("res://scripts/nav.gd")
const Guard := preload("res://scripts/guard.gd")

var day: String
var scores: Array[int] = []
var total := 0
var best := 0
var stage: int
var guard: Guard
var nav: Nav
var poses: Array[Transform2D] = []
var error: float
var top := false
var save_failed := false

func _init(date: String) -> void:
	day = date
	if FileAccess.file_exists(C.FORECAST_SAVE):
		var data = JSON.parse_string(FileAccess.get_file_as_string(C.FORECAST_SAVE))
		if data is Dictionary and data.get("date") == day and data.get("best") is float:
			best = clampi(int(data.best), 0, maximum())

func maximum() -> int:
	return C.FORECAST_ROUTES.size() * C.PERCENT

func prepare() -> void:
	var id := scores.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = day.hash() + id
	var options: Array = C.FORECAST_ROUTES[id]
	var choice: Array = options[rng.randi_range(0, options.size() - 1)]
	stage = choice.front()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(C.MAP % stage))
	nav = Nav.new()
	var problem := nav.build(data)
	assert(problem.is_empty(), problem)
	guard = Guard.new(data.guards[choice.back()], nav.grid, nav.glare)
	# 第一轮直行，第二轮过直角，第三轮含停顿及折返。
	var first := ceili(guard.points[0].distance_to(guard.points[1]) / guard.speed * C.HZ)
	var ticks: int
	if id == 0:
		ticks = rng.randi_range(0, first - C.FORECAST_WATCH - C.FORECAST_GAP - 1)
	else:
		var gap := C.FORECAST_FIRST_TURN if id == 1 else C.FORECAST_FINAL_TURN
		# 手术层短巷来回各走一次，从归途拍摄，确保预览里能看到一个完整拐角。
		if stage == C.Room.SURGERY:
			var second := ceili(guard.points[1].distance_to(guard.points[2]) / guard.speed * C.HZ)
			first += second * 2 + roundi((guard.dwell[1] + guard.dwell[2]) * C.HZ)
		ticks = first - C.FORECAST_WATCH - roundi(rng.randf_range(gap.x, gap.y) * C.HZ)
	for t in ticks:
		guard.patrol()
	poses.clear()
	poses.append(guard.pose())
	for t in C.FORECAST_WATCH + C.FORECAST_GAP:
		guard.patrol()
		poses.append(guard.pose())

func resolve(point: Vector2) -> void:
	error = point.distance_to(poses.back().origin) / C.CELL
	var fraction := clampf(inverse_lerp(C.FORECAST_MISS, C.FORECAST_HIT, error), 0, 1)
	var points := floori(fraction * C.PERCENT)
	scores.append(points)
	total += points
	top = scores.size() == C.FORECAST_ROUTES.size() and total > best
	if not top:
		return
	best = total
	save_best()

func save_best() -> void:
	var file := FileAccess.open(C.FORECAST_SAVE, FileAccess.WRITE)
	if not file:
		save_failed = true
		return
	file.store_string(JSON.stringify({"date": day, "best": total}))
	file.flush()
	save_failed = file.get_error() != OK
