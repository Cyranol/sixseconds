extends "res://frontend/view.gd"

# 加宽游戏画布，两手的操作区始终在 40 × 30 格地图之外。
const LAYOUT := Vector2i(1792, 1060)
const BUTTON := Vector2(198, 108)
const RADIUS := 110.0
const ROWS := {"decoy": 237, "echo": 375, "pause": 110, "tablet": 405, "run": 610, "crouch": 748}

var buttons := {}
var stick := Vector2.ZERO
var motion := Vector2.ZERO
var aim := Vector2.INF
var moving := -1
var aiming := -1
var gait := ""

func _ready() -> void:
	var names := {"decoy": "Q  " + tr("input.decoy"), "echo": "E  " + tr("input.echo"),
		"pause": tr("touch.pause"), "tablet": tr("input.tablet"), "run": tr("hud.run"), "crouch": tr("hud.crouch")}
	for id in ROWS:
		var ink := C.PULSE if id == "decoy" else (C.ECHO_INK if id == "echo" else C.ACCENT)
		var face := plate(Rect2(-BUTTON/2, BUTTON), C.HUD_PANEL, ink)
		Text.write(face, names[id], Vector2.UP * C.SUBTITLE / 2, C.SUBTITLE, C.PAPER, true, BUTTON.x - C.CELL)
		buttons[id] = face
	get_viewport().size_changed.connect(fit)
	fit()

func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(fit)

func fit() -> void:
	var side := minf(get_viewport().global_canvas_transform.origin.x / 2, 310.0)
	stick = Vector2(-side, 690)
	for id in buttons:
		var x := -side if id in ["decoy", "echo"] else C.SCREEN.x + side
		buttons[id].position = Vector2(x, ROWS[id])
	reset()

func reset() -> void:
	moving = -1
	aiming = -1
	motion = Vector2.ZERO
	aim = Vector2.INF
	gait = ""
	buttons.run.color = C.HUD_PANEL
	buttons.crouch.color = C.HUD_PANEL
	queue_redraw()

func _draw() -> void:
	draw_circle(stick, RADIUS, C.HUD_PANEL)
	draw_circle(stick, RADIUS, C.ACCENT, false, C.BEVEL, true)
	for axis: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var at := stick + axis * (RADIUS - C.FRAME)
		var wing := axis.orthogonal() * C.ICON_SIZE
		draw_polyline([at - axis * C.ICON_SIZE - wing, at, at - axis * C.ICON_SIZE + wing], C.SOFT_INK, C.BEVEL, true)
	var knob := stick + motion * RADIUS / 2
	draw_circle(knob, C.CELL + C.FRAME, C.ACCENT if moving >= 0 else C.SOFT_INK)
	draw_circle(knob, C.CELL, C.RADAR)

func move_to(point: Vector2) -> void:
	var delta := point - stick
	# 窄走廊优先正交移动，靠近四条轴时吸附方向。
	if absf(delta.x) < absf(delta.y) * C.DEADZONE:
		delta.x = 0
	if absf(delta.y) < absf(delta.x) * C.DEADZONE:
		delta.y = 0
	motion = delta.normalized() if delta.length() > RADIUS * C.DEADZONE else Vector2.ZERO
	queue_redraw()

func control(event: InputEvent, game) -> void:
	var p: Vector2 = event.position
	var finger: int = event.index
	if event is InputEventScreenDrag:
		if finger == moving:
			move_to(p)
		elif finger == aiming:
			aim = p
		return
	if not event.pressed or event.canceled:
		if finger == moving:
			moving = -1
			move_to(stick)
		if finger == aiming:
			aiming = -1
			aim = Vector2.INF
		return
	if moving < 0 and p.distance_to(stick) <= RADIUS + C.FRAME * 2:
		moving = finger
		move_to(p)
		return
	for id in buttons:
		if not Rect2(buttons[id].position - BUTTON/2, BUTTON).has_point(p):
			continue
		match id:
			"pause": game.get_parent().pause_play()
			"run", "crouch":
				gait = "" if gait == id else id
				for mode in ["run", "crouch"]:
					buttons[mode].color = C.RADAR if gait == mode else C.HUD_PANEL
			"tablet":
				game.set_tablet(not game.layer.visible)
			"decoy": game.drop_decoy()
			"echo": game.trigger_echo()
		return
	if game.layer.visible:
		if game.tablet.visible:
			var pin := InputEventAction.new()
			pin.action = "pin"
			pin.pressed = true
			game.mark_bar.handle(pin, game.tablet.get_global_transform_with_canvas().affine_inverse() * p)
	elif aiming < 0 and Rect2(Vector2.ZERO, C.SCREEN).has_point(p):
		aiming = finger
		aim = p
		game.facing = game.player.position.direction_to(p) if p != game.player.position else game.facing
