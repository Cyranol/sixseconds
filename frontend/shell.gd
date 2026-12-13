extends Node2D

const C := preload("res://config.gd")
const Strings := preload("res://frontend/strings.gd")
const Settings := preload("res://frontend/settings.gd")
const Progress := preload("res://backend/progress.gd")
const Forecast := preload("res://frontend/forecast.gd")
var forecast: Forecast
const Journal := preload("res://frontend/journal.gd")
const PanelView := preload("res://frontend/panel.gd")
const Game := preload("res://frontend/main.gd")
const ThemeMusic := preload("res://frontend/theme_music.gd")

var music := ThemeMusic.new()

var settings: Settings
var progress: Progress
var campaign: Progress
var save_point := 0
var game: Game
var stage: int
var hell := false
var failure := ""
var overlay := CanvasLayer.new()
var panel: PanelView
var maps: Array[Dictionary] = []
var page := ""
var focus := 0
var home_row := 0
var slot := C.KEYBOARD
var device := C.KEYBOARD
var listening := false
var dragging := false
var stick := Vector2i.ZERO
var pointer_finger := -1
var last_touch := 0

func layout() -> void:
	get_window().content_scale_size = Game.Touch.LAYOUT if device == C.TOUCH and game else Vector2i(C.SCREEN)

func center_board() -> void:
	# 所有画布一起平移。Godot 在分发输入前做逆变换，物理坐标保持原样。
	var margin := (get_viewport_rect().size - C.SCREEN) / 2
	get_viewport().global_canvas_transform = Transform2D(0, margin)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		device = C.TOUCH
	get_viewport().size_changed.connect(center_board)
	get_window().focus_exited.connect(pause_play)
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(shutdown)
	center_board()
	Engine.physics_ticks_per_second = C.HZ
	Strings.install()
	get_window().title = tr("game.title")
	settings = Settings.new()
	add_child(music)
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
	var prepared := await PanelView.Text.prepare(self)
	if prepared and page == "home":
		render()

func render() -> void:
	var previous := panel
	if panel:
		panel.hide()
		panel.queue_free()
	panel = Journal.new() if page == "journal" else PanelView.new()
	overlay.add_child(panel)
	panel.frame(page, focus, device, listening, previous)
	match page:
		"home":
			panel.home(progress, tr(maps[progress.stage - C.FIRST_STAGE].name))
			if panel.actions[focus] != "hell":
				home_row = focus
		"stages", "saves", "practice": panel.stages(maps, progress, page, save_point)
		"journal": (panel as Journal).display(maps, progress)
		"hell", "fail", "win":
			panel.contract(maps.back(), campaign if campaign else progress, page, game, failure)
		"settings": panel.options(settings)
		"guide": panel.guide(settings, device, game)
		"bind": panel.bindings(settings, slot, listening)
		"pause":
			panel.buttons(C.PAUSE_ROW, ["resume", "settings", "guide", "home"])
			panel.pace_table(game.posture, game.floor_speed, game.restricted_assist)
			if progress.practice:
				panel.label(tr("hell.try" if hell else "menu.trial"), C.TRIAL_NOTE, C.SMALL, C.PULSE, true)
		"result":
			panel.result(stage, game.replay, tr(game.data.name), progress.archives.size())
			panel.unlock_status(stage, progress, maps)
			var badges := PackedStringArray()
			if game.personal_best:
				badges.append(tr("record.new"))
			if game.replay.sightings == 0:
				badges.append(tr("score.clean"))
			if game.synced:
				badges.append(tr("score.sync"))
			panel.label("   /   ".join(badges), C.LOG_CENTER, C.SMALL, C.ACCENT, true)

func open(target: String, selected := 0) -> void:
	if game and game.touch:
		game.touch.reset()
		game.touch.hide()
	page = target
	focus = selected
	listening = false
	finish_drag()
	if target == "home":
		hell = false
	if target == "home" and game:
		game.queue_free()
		game = null
		layout()
		if campaign:
			progress = campaign
			campaign = null
	if target == "saves":
		save_point = progress.checkpoint
	if target == "bind":
		slot = C.PAD if device == C.PAD else C.KEYBOARD
	get_tree().paused = game != null
	overlay.show()
	render()

func pause_play() -> void:
	pointer_finger = -1
	finish_drag()
	if game and not panel and not game.verdict and game.captor == C.NO_GUARD:
		game.set_tablet(false)
		open("pause")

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
	layout()
	game.checkpoint = 0 if from_start else progress.checkpoint
	game.hell = hell
	if hell:
		game.failed.connect(contract_failed)
		game.cleared.connect(contract_complete)
	else:
		game.cleared.connect(open.bind("result"))
	add_child(game)

func back() -> void:
	music.click()
	match page:
		"bind": open("settings", C.OPTION_ROWS.find("bind"))
		"settings": open("pause" if game else "home")
		"practice": open("stages", progress.stage - C.FIRST_STAGE)
		"stages", "saves", "result", "journal", "hell", "win", "fail": open("home")
		"pause": resume()
		"guide": open("pause", 2)

func choose() -> void:
	var action := panel.actions[focus]
	if action != "back":
		music.click(true)
	match action:
		"continue", "next": play()
		"hell": open("hell")
		"strike", "repeat":
			if not hell:
				campaign = progress
				progress = Progress.new(true)
			hell = true
			progress.select(C.STAGES)
			play(true)
		"start":
			progress.select(C.FIRST_STAGE)
			play()
		"again", "level":
			if page == "practice" and OS.is_debug_build():
				campaign = progress
				progress = Progress.new(true)
			if progress.select(stage if action == "again" else focus + C.FIRST_STAGE):
				play()
		"restore":
			if progress.restore(focus + C.FIRST_STAGE, save_point):
				progress.save()
				play()
		"stages", "saves": open(action, progress.stage - C.FIRST_STAGE)
		"practice":
			if OS.is_debug_build():
				open("practice", progress.stage - C.FIRST_STAGE)
		"forecast":
			page = action
			panel.hide()
			panel.queue_free()
			panel = null
			forecast = Forecast.new()
			overlay.add_child(forecast)
			forecast.closed.connect(close_forecast)
		"journal": open(action, progress.stage - C.FIRST_STAGE)
		"tape": (panel as Journal).restart_trace()
		"home", "settings", "bind", "guide": open(action)
		"resume": resume()
		"exit": shutdown()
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
		"volume", "music", "opacity": adjust(1)
		_:
			listening = true
			render()

func finish_drag() -> void:
	if dragging:
		dragging = false
		settings.save()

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
	if page == "home":
		var target := panel.actions.find("hell") if direction > 0 else home_row
		if target != focus:
			focus = target
			music.click()
			render()
	elif action in C.SLIDERS:
		slider(action, settings.get(action) + direction * C.SLIDER_STEP)
	elif action in ["assist", "vision_mode"]:
		choose()
	elif page == "bind" and settings.bindings.has(action):
		slot = C.KEYBOARD if direction < 0 else C.PAD
		render()
	elif action == "restore":
		save_point = posmod(save_point + direction, C.CHECKPOINTS + 1)
		render()

func capture(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	# 先处理底部取消，避免将这次点击录入为新键。
	if event.is_action_pressed("pause") or clicked(event, panel.areas[panel.actions.find("back")]):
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
		finish_drag()
		return
	if not dragging:
		for p in panel.load_spots:
			if panel.load_spots[p].distance_to(event.position) <= C.PREVIEW_PIN:
				if p != save_point:
					save_point = p
					render()
				if click:
					choose()
				return
		for i in panel.areas.size():
			if not panel.areas[i].has_point(event.position):
				continue
			var side := slot
			var point := save_point
			if panel.actions[i] == "restore":
				point = progress.preferred(i + C.FIRST_STAGE)
				if event.position.x >= panel.slot_rect(panel.areas[i], 0).position.x:
					point = -1
					for p in C.CHECKPOINTS + 1:
						if panel.slot_rect(panel.areas[i], p).has_point(event.position):
							point = p
							break
					if point < 0:
						return
			if page == "bind" and settings.bindings.has(panel.actions[i]):
				side = C.PAD if event.position.x > C.BIND_FIRST + C.BIND_GAP / 2 else C.KEYBOARD
			if i != focus or side != slot or point != save_point:
				if not click:
					music.click()
				focus = i
				slot = side
				save_point = point
				render()
			if not click:
				return
			if panel.actions[i] in C.SLIDERS:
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

func clicked(event: InputEvent, area: Rect2) -> bool:
	return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and area.has_point(event.position)

func menu_input(event: InputEvent) -> void:
	if listening:
		capture(event)
		return
	if event is InputEventMouse:
		pointer(event)
		return
	if event.is_pressed():
		finish_drag()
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
		music.click()
		focus = posmod(focus + dir.y, panel.actions.size())
		if page == "saves":
			save_point = progress.preferred(focus + C.FIRST_STAGE)
		render()
	elif dir.x:
		adjust(dir.x)

func close_forecast() -> void:
	forecast.hide()
	forecast.queue_free()
	forecast = null
	open("home")
	focus = panel.actions.find("forecast")
	render()

func _input(event: InputEvent) -> void:
	var source := device
	var finger := event is InputEventScreenTouch or event is InputEventScreenDrag
	if finger:
		source = C.TOUCH
		last_touch = Time.get_ticks_msec()
	elif device == C.TOUCH and event is InputEventMouse and (event.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - last_touch < 500):
		# 浏览器可能在触摸后继续派发一次兼容性鼠标点击。
		return
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > C.DEADZONE):
		source = C.PAD
	elif event is InputEventKey or event is InputEventMouse:
		source = C.KEYBOARD
	if device != source:
		pointer_finger = -1
		device = source
		layout()
		if panel:
			render()
		elif game and not game.verdict:
			game.set_tablet(false)
			game.device = device
			game.apply_settings()
	if finger:
		if game and not panel and not game.verdict:
			pointer_finger = -1
			if game.captor == C.NO_GUARD:
				if event is InputEventScreenTouch and event.pressed and C.PAUSE_HIT.has_point(event.position):
					pause_play()
				else:
					game.touch.control(event, game)
			return
		# 菜单和回放共用既有点击、滑动区域。游戏中的多指输入单独处理。
		if pointer_finger == -1 and event is InputEventScreenTouch and event.pressed:
			pointer_finger = event.index
		if event.index != pointer_finger:
			return
		if event is InputEventScreenTouch:
			var click := InputEventMouseButton.new()
			click.position = event.position
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = event.pressed and not event.canceled
			if not click.pressed:
				pointer_finger = -1
			if listening and not clicked(click, panel.areas[panel.actions.find("back")]):
				return
			event = click
		else:
			var drag := InputEventMouseMotion.new()
			drag.position = event.position
			event = drag
	if forecast:
		forecast.control(event)
		return
	if panel:
		if page in ["fail","win"] and event.is_action_pressed("retry") and not event is InputEventMouseButton:
			focus = panel.actions.find("repeat")
			choose()
			return
		menu_input(event)
		return
	if game.verdict:
		if finger and clicked(event, Rect2(0, 0, C.SCREEN.x, C.SCRUB.position.y - C.CELL)):
			var toggle := InputEventAction.new()
			toggle.action = "confirm"
			toggle.pressed = true
			game.verdict.control(toggle)
		elif clicked(event, C.REPLAY_HOME_HIT) or event.is_action_pressed("pause"):
			open("home")
		elif clicked(event, C.SCRUB.grow(C.BAR_TYPE)):
			game.verdict.control(event)
		elif clicked(event, C.RETRY_HIT) or (not finger and event.is_action_pressed("retry")):
			play(true)
		else:
			game.verdict.control(event)
		return
	if game.captor != C.NO_GUARD:
		return
	if event.is_action_pressed("pause") or clicked(event, C.PAUSE_HIT):
		pause_play()
	elif event.is_action_pressed("tablet"):
		game.set_tablet(true)
	elif event.is_action_released("tablet"):
		game.set_tablet(false)
	elif event.is_action_pressed("decoy"):
		game.drop_decoy()
	elif event.is_action_pressed("echo"):
		game.trigger_echo()
	elif event.is_action_pressed("pin") or event is InputEventMouse:
		game.mark(event)

func _process(delta: float) -> void:
	if DisplayServer.get_name() != "headless":
		music.advance(delta, settings.music, page, game)
	if game:
		game.hud.pause_hover.visible = not panel and not game.verdict and game.captor == C.NO_GUARD
	if game and not panel:
		game.move_cursor(delta)

func contract_failed(reason: String) -> void:
	failure = reason
	game.play_cue("power_off", true)
	open("fail")

func contract_complete() -> void:
	game.personal_best = campaign.record_hell(game.replay.ticks)
	game.play_cue("power_on", true)
	open("win")

func shutdown() -> void:
	if not is_processing():
		return
	finish_drag()
	set_process(false)
	set_process_input(false)
	get_tree().paused = true
	for type in ["AudioStreamPlayer", "AudioStreamPlayer2D"]:
		for voice in find_children("*", type, true, false):
			voice.stop()
	# 等待混音线程完成本轮回收，避免关闭窗口时截断音频对象的释放。
	await get_tree().create_timer(C.AUDIO_DRAIN, true, false, true).timeout
	get_tree().quit()
