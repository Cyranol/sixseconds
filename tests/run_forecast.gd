extends SceneTree

const C := preload("res://scripts/config.gd")
const Forecast := preload("res://scripts/forecast.gd")
const Strings := preload("res://scripts/strings.gd")
const Settings := preload("res://scripts/settings.gd")
var failures := 0
var exited := false

class Trial extends "res://scripts/forecast_run.gd":
	func save_best() -> void:
		pass

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, note: String) -> void:
	if not condition:
		printerr("[FAIL] ", note)
		failures += 1

func click(at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	return event

func press(action: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event

func run() -> void:
	Strings.install()
	Settings.new()
	for i in 14:
		var day := "2026-04-%02d" % (i + 1)
		var trial := Trial.new(day)
		for j in C.FORECAST_ROUTES.size():
			trial.prepare()
			var steps := trial.poses.duplicate()
			var turns := 0
			for t in range(C.FORECAST_WATCH + 1, steps.size()):
				if not steps[t].x.is_equal_approx(steps[t - 1].x):
					turns += 1
			check(turns == j, "turns %s stage %d expected %d actual %d" % [day, trial.stage, j, turns])
			trial.prepare()
			check(trial.poses == steps, "same day")
			trial.resolve(trial.poses.back().origin + Vector2.ONE * C.SCREEN.x)
		check(trial.total == 0, "far away")
	var lab := Forecast.new()
	root.add_child(lab)
	lab.closed.connect(func(): exited = true)
	lab.set_process(false)
	lab.run = Trial.new(lab.run.day)
	lab.advance()
	for i in C.FORECAST_ROUTES.size():
		lab._process(C.FORECAST_WATCH * C.DT)
		check(lab.mode == Forecast.AIM, "freeze")
		lab.control(press("confirm"))
		check(lab.mode == Forecast.AIM, "no empty answer")
		lab.control(press("nav_right"))
		check(lab.picked, "keyboard marker")
		lab.control(click(C.FORECAST_AGAIN.get_center()))
		check(not lab.picked and lab.mode == Forecast.WATCH, "rewatch")
		lab._process(C.FORECAST_WATCH * C.DT)
		lab.control(click(C.FORECAST_MAP.position + lab.run.poses.back().origin * lab.map.scale))
		lab.control(click(C.FORECAST_ACTION.get_center()))
		lab._process(C.FORECAST_GAP * C.DT)
		check(lab.mode == Forecast.RESULT and lab.run.scores.back() == C.PERCENT, "bullseye")
		lab.control(click(C.FORECAST_AGAIN.get_center()))
		lab._process(C.FORECAST_GAP * C.DT)
		check(lab.run.scores.size() == i + 1, "reveal scores once")
		lab.control(press("confirm"))
		await process_frame
	check(lab.mode == Forecast.WATCH and lab.run.total == 0, "fresh play")
	lab.control(press("back"))
	check(exited, "exit")
	await create_timer(C.DT * C.STEP_TICKS).timeout
	print("Forecast checks: ", "PASS" if failures == 0 else "FAILED")
	quit(1 if failures else 0)
