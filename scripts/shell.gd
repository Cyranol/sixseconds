extends Node2D

const C := preload("res://scripts/config.gd")
const Strings := preload("res://scripts/strings.gd")
const Settings := preload("res://scripts/settings.gd")
const Progress := preload("res://scripts/progress.gd")
const PanelView := preload("res://scripts/panel.gd")
const Game := preload("res://scripts/main.gd")

var settings: Settings
var progress: Progress
var game: Game
var stage: int
var overlay := CanvasLayer.new()
var panel: PanelView
var maps: Array[Dictionary] = []
var page := ""
var focus := 0
var slot := C.KEYBOARD
var device := C.KEYBOARD
var listening := false
var dragging := false
var stick := Vector2i.ZERO

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	Engine.physics_ticks_per_second = C.HZ
	Strings.install()
	get_window().title = tr("game.title")
	settings = Settings.new()
	progress = Progress.new()
	overlay.layer = C.MENU_LAYER
	add_child(overlay)
	for number in range(C.FIRST_STAGE, C.STAGES + 1):
		var path := C.MAP % number
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary or not parsed.has_all(["name", "walls", "spawn", "goal", "guards", "delay_ms"]):
			var error := path + " " + tr("error.data")
			push_error(error)
			get_tree().quit(FAILED)
			assert(false, error)
			return
		maps.append(parsed)
	open("home")

func render() -> void:
	if panel:
		panel.hide()
		panel.queue_free()
	panel = PanelView.new()
	overlay.add_child(panel)
	panel.frame(page, focus, device, listening)
	match page:
		"home": panel.home(progress)
		"stages": panel.stages(maps, progress.archives)
		"settings": panel.options(settings)
		"bind": panel.bindings(settings, slot, listening)
		"pause": panel.buttons(C.PAUSE_ROW, ["resume", "settings", "home"])
		"result": panel.result(stage, game.replay, tr(game.data.name), progress.archives.size())

func open(target: String, selected := 0) -> void:
	page = target
	focus = selected
	listening = false
	dragging = false
	if target == "home" and game:
		game.queue_free()
		game = null
	if target == "bind":
		slot = device
	get_tree().paused = game != null
	overlay.show()
	render()

func resume() -> void:
	page = ""
	overlay.hide()
	panel.queue_free()
	panel = null
	game.device = device
	game.apply_settings()
	get_tree().paused = false

func play(from_start := false) -> void:
	if game:
		remove_child(game)
		game.queue_free()
	page = ""
	overlay.hide()
	if panel:
		panel.queue_free()
		panel = null
	get_tree().paused = false
	stage = progress.stage
	game = Game.new(progress, settings, device, maps[stage - C.FIRST_STAGE])
	game.checkpoint = 0 if from_start else progress.checkpoint
	game.cleared.connect(open.bind("result"))
	add_child(game)

func back() -> void:
	match page:
		"bind": open("settings", C.OPTION_ROWS.find("bind"))
		"settings": open("pause" if game else "home")
		"stages", "result": open("home")
		"pause": resume()

func choose() -> void:
	var action := panel.actions[focus]
	match action:
		"start", "continue", "next": play()
		"again", "level":
			progress.select(stage if action == "again" else focus + C.FIRST_STAGE)
			play()
		"stages": open("stages", progress.stage - C.FIRST_STAGE)
		"home", "settings", "bind": open(action)
		"resume": resume()
		"exit": get_tree().quit()
		"back": back()
		"reset":
			settings.reset_keys()
			render()
		"assist", "vision_mode":
			if action == "assist":
				settings.assist = not settings.assist
			elif settings.vision_locked():
				return
			else:
				settings.vision_mode = C.FLASHLIGHT if settings.vision_mode == C.OCCLUSION_ONLY else C.OCCLUSION_ONLY
			settings.save()
			render()
		"volume", "opacity": adjust(1)
		_:
			listening = true
			render()

func slider(action: String, value: int) -> void:
	var floor_value := C.MIN_OPACITY if action == "opacity" else 0
	var next := clampi(value, floor_value, C.PERCENT)
	if next != settings.get(action):
		settings.set(action, next)
		settings.apply_audio()
		if not dragging:
			settings.save()
		render()

func adjust(direction: int) -> void:
	var action := panel.actions[focus]
	if action in ["volume", "opacity"]:
		slider(action, settings.get(action) + direction * C.SLIDER_STEP)
	elif action in ["assist", "vision_mode"]:
		choose()
	elif page == "bind" and settings.bindings.has(action):
		slot = C.KEYBOARD if direction < 0 else C.PAD
		render()

func capture(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("pause"):
		listening = false
	elif slot == C.KEYBOARD and event is InputEventKey and event.keycode != KEY_NONE:
		settings.bind(panel.actions[focus], slot, event.keycode)
		listening = false
	elif slot == C.KEYBOARD and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		settings.bind(panel.actions[focus], slot, -event.button_index)
		listening = false
	elif slot == C.PAD and event is InputEventJoypadButton:
		settings.bind(panel.actions[focus], slot, event.button_index)
		listening = false
	if not listening:
		render()

func pointer(event: InputEventMouse) -> void:
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if click and not event.pressed:
		if dragging:
			settings.save()
		dragging = false
		return
	if not dragging:
		for i in panel.areas.size():
			if not panel.areas[i].has_point(event.position):
				continue
			var side := slot
			if page == "bind" and settings.bindings.has(panel.actions[i]):
				side = C.PAD if event.position.x > C.BIND_FIRST + C.BIND_GAP / 2 else C.KEYBOARD
			if i != focus or side != slot:
				focus = i
				slot = side
				render()
			if not click:
				return
			if panel.actions[i] in ["volume", "opacity"]:
				if event.position.x < C.TRACK_X - C.CELL or event.position.x > C.TRACK_X + C.TRACK_WIDTH + C.CELL:
					return
				dragging = true
				break
			choose()
			return
	if dragging:
		var action := panel.actions[focus]
		var low := C.MIN_OPACITY if action == "opacity" else 0
		var fraction := clampf((event.position.x - C.TRACK_X) / C.TRACK_WIDTH, 0, 1)
		slider(action, roundi(lerpf(low, C.PERCENT, fraction)))

func menu_input(event: InputEvent) -> void:
	if listening:
		capture(event)
		return
	if event is InputEventMouse:
		pointer(event)
		return
	var dir := Vector2i.ZERO
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var axis: int = event.axis
		var value := signi(roundi(event.axis_value)) if absf(event.axis_value) > C.NAV_THRESHOLD else 0
		if stick[axis] == value:
			return
		stick[axis] = value
		dir[axis] = value
	elif event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("back") or event.is_action_pressed("pause"):
			back()
			return
		if event.is_action_pressed("confirm"):
			choose()
			return
		dir.x = int(event.is_action_pressed("nav_right")) - int(event.is_action_pressed("nav_left"))
		dir.y = int(event.is_action_pressed("nav_down")) - int(event.is_action_pressed("nav_up"))
	if dir.y:
		focus = posmod(focus + dir.y, panel.actions.size())
		render()
	elif dir.x:
		adjust(dir.x)

func _input(event: InputEvent) -> void:
	var source := device
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > C.DEADZONE):
		source = C.PAD
	elif event is InputEventKey or event is InputEventMouse:
		source = C.KEYBOARD
	if device != source:
		device = source
		if panel:
			render()
		elif game and not game.verdict:
			game.device = device
			game.apply_settings()
	if panel:
		menu_input(event)
		return
	if game.verdict:
		if event.is_action_pressed("retry"):
			play(true)
		elif event.is_action_pressed("pause"):
			open("home")
		else:
			game.verdict.control(event)
		return
	if game.captor != C.NO_GUARD:
		return
	if event.is_action_pressed("pause"):
		game.set_tablet(false)
		open("pause")
	elif event.is_action_pressed("tablet"):
		game.set_tablet(true)
	elif event.is_action_released("tablet"):
		game.set_tablet(false)
	elif event.is_action_pressed("decoy"):
		game.drop_decoy()
	elif event.is_action_pressed("pin"):
		game.mark(event)

func _process(delta: float) -> void:
	if game and not panel:
		game.move_cursor(delta)
