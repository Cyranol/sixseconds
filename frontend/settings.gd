extends RefCounted

const C := preload("res://config.gd")
const MOVE_ACTIONS := ["up", "left", "down", "right"]
var volume := C.VOLUME
var music := C.MUSIC
var opacity := C.OPACITY
var assist := false
var vision_mode := C.VISION_MODE
var bindings := C.BINDINGS.duplicate(true)
var show_arrows := false

func _init() -> void:
	var web_keys := false
	if FileAccess.file_exists(C.SETTINGS):
		var data = JSON.parse_string(FileAccess.get_file_as_string(C.SETTINGS))
		if data is Dictionary:
			web_keys = data.get("web_keys", false) == true
			volume = clampi(int(data.get("volume", volume)), 0, C.PERCENT)
			music = clampi(int(data.get("music", music)), 0, C.PERCENT)
			opacity = clampi(int(data.get("opacity", opacity)), C.MIN_OPACITY, C.PERCENT)
			assist = data.get("assist", false) == true
			vision_mode = clampi(int(data.get("vision_mode", vision_mode)), C.OCCLUSION_ONLY, C.FLASHLIGHT)
			var saved = data.get("bindings", {})
			for action in bindings:
				var pair = saved.get(action)
				if pair is Array and pair.size() == bindings[action].size():
					bindings[action] = [int(pair[C.KEYBOARD]), int(pair[C.PAD])]
			# 旧存档可能已将新增动作的默认键分给其他动作。
			for device in [C.KEYBOARD, C.PAD]:
				var taken := []
				for action in bindings:
					if saved.has(action):
						taken.append(bindings[action][device])
				for action in bindings:
					if saved.has(action):
						continue
					if bindings[action][device] in taken:
						for pair in C.BINDINGS.values():
							if pair[device] not in taken:
								bindings[action][device] = pair[device]
								break
					taken.append(bindings[action][device])
	if OS.has_feature("web") and not web_keys:
		use_web_crouch()
	apply_audio()
	install()

func use_web_crouch() -> void:
	# Ctrl + W 会关闭浏览器标签页。旧版默认蹲行键迁移时避开玩家已有绑定。
	if bindings.crouch[C.KEYBOARD] != KEY_CTRL:
		return
	var used := []
	for pair in bindings.values():
		used.append(pair[C.KEYBOARD])
	for key in C.WEB_CROUCH_KEYS:
		if key not in used:
			bindings.crouch[C.KEYBOARD] = key
			return

func vision_locked() -> bool:
	return assist or C.VISION_MODE == C.OCCLUSION_ONLY

func effective_vision() -> int:
	return C.OCCLUSION_ONLY if vision_locked() else vision_mode

func apply_audio() -> void:
	AudioServer.set_bus_mute(C.MASTER_BUS, volume == 0)
	AudioServer.set_bus_volume_db(C.MASTER_BUS, linear_to_db(float(maxi(1, volume)) / C.PERCENT))

func save() -> void:
	var file := FileAccess.open(C.SETTINGS, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"volume": volume, "music": music, "opacity": opacity, "assist": assist,
			"vision_mode": vision_mode, "bindings": bindings, "web_keys": OS.has_feature("web")}))
	else:
		push_error(tr("error.save") % FileAccess.get_open_error())

func install() -> void:
	var actions := bindings.merged(C.MENU_KEYS)
	var assigned := []
	for pair in bindings.values():
		assigned.append(pair[C.KEYBOARD])
	for action in C.AXES:
		if not actions.has(action):
			actions[action] = []
	for action in actions:
		if not InputMap.has_action(action):
			InputMap.add_action(action, C.DEADZONE)
		else:
			Input.action_release(action)
			InputMap.action_erase_events(action)
		if not actions[action].is_empty():
			var key: int = actions[action][C.KEYBOARD]
			if key < 0:
				var mouse := InputEventMouseButton.new()
				mouse.button_index = -key
				InputMap.action_add_event(action, mouse)
			else:
				var keyboard := InputEventKey.new()
				keyboard.keycode = key
				InputMap.action_add_event(action, keyboard)
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = actions[action][C.PAD]
			InputMap.action_add_event(action, button)
		if C.AXES.has(action):
			var stick := InputEventJoypadMotion.new()
			stick.device = -1
			stick.axis = C.AXES[action][0]
			stick.axis_value = C.AXES[action][1]
			InputMap.action_add_event(action, stick)
	# 方向键是额外的移动键，显式改绑优先。
	show_arrows = true
	for action in MOVE_ACTIONS:
		var code: int = C.MENU_KEYS["nav_" + action][C.KEYBOARD]
		if code in assigned:
			show_arrows = false
			continue
		var arrow := InputEventKey.new()
		arrow.keycode = code
		InputMap.action_add_event(action, arrow)

func bind(action: String, device: int, code: int) -> void:
	for other in bindings:
		if bindings[other][device] == code:
			bindings[other][device] = bindings[action][device]
			break
	bindings[action][device] = code
	install()
	save()

func reset_keys() -> void:
	bindings = C.BINDINGS.duplicate(true)
	if OS.has_feature("web"):
		use_web_crouch()
	install()
	save()

func label(action: String, device: int) -> String:
	if device == C.TOUCH:
		match action:
			"tablet": return tr("input.tablet")
			"decoy": return "Q"
			"echo": return "E"
			_: return tr("touch.tap")
	var code: int = bindings[action][device]
	if device == C.PAD:
		var key := "pad.%d" % code
		return tr(key) if tr(key) != key else tr("input.button") % code
	if code < 0:
		if code == -MOUSE_BUTTON_LEFT:
			return tr("input.left_click")
		if code == -MOUSE_BUTTON_RIGHT:
			return tr("input.right_click")
		return tr("input.mouse") % -code
	var caption := OS.get_keycode_string(code).to_upper()
	return caption if caption.is_valid_ascii_identifier() or caption.is_valid_int() else tr("input.key") % code

func movement(device: int) -> String:
	if device == C.PAD:
		return tr("input.ls")
	var parts := PackedStringArray()
	for action in MOVE_ACTIONS:
		parts.append(label(action, device))
	var keys := "".join(parts)
	return tr("input.move_keys") % keys if show_arrows else keys
