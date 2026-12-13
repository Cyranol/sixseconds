extends "res://frontend/relay_view.gd"

# 失败页只读最后六秒的实况采样。封锁线用单独的时钟，不能回拨本局机关。
var frames: Array
var route := PackedVector2Array()
var guard_id: int
var sight := PackedVector2Array()
var discovery: Transform2D
var start_tick: int
var duration: float
var elapsed := 0.0

func _init(game, sighted: bool) -> void:
	relay = Relay.new([], game.data.pulses)
	guard_id = game.replay.detections.keys().front() if sighted else C.NO_GUARD
	if sighted:
		discovery = game.replay.detections[guard_id].pose
		sight.append(discovery.origin)
		for ray in C.RAYS + 1:
			var angle := C.VIEW_ANGLE * (float(ray) / C.RAYS - 0.5)
			sight.append(game.world.ray(discovery.origin, discovery * (Vector2.from_angle(angle) * C.VIEW_RANGE)))
	var tape: Array = game.replay.frames
	start_tick = maxi(tape.front().tick, game.replay.ticks - roundi(C.PLAY_SECONDS * C.HZ))
	var first := tape.size() - 1
	while first > 0 and tape[first].tick > start_tick:
		first -= 1
	frames = tape.slice(first)
	# 两次采样之间的起点用相邻帧插值，避免丢掉开头的不足 0.1 秒。
	var offset := inverse_lerp(frames[0].tick, frames[1].tick, start_tick)
	route.append(frames[0].player.lerp(frames[1].player, offset))
	for i in range(1, frames.size()):
		if route[-1] != frames[i].player:
			route.append(frames[i].player)
	duration = (game.replay.ticks - start_tick) * C.DT
	elapsed = duration
	position = C.HELL_PREVIEW
	scale = Vector2.ONE * C.HELL_SCALE

func _process(delta: float) -> void:
	# 先停在事发点，再按原速回放，留足时间看清最后的视线。
	elapsed = fmod(elapsed + delta, duration + 1.5)
	queue_redraw()

func _draw() -> void:
	var tick: float = frames.back().tick if elapsed >= duration else start_tick + elapsed * C.HZ
	relay.ticks = floori(tick)
	super()
	if route.size() > 1:
		draw_polyline(route, Color(C.PLAYER_TRACK, 0.65), C.BEVEL, true)
	var i := mini(floori((tick - frames.front().tick) / C.SAMPLE_TICKS), frames.size() - 2)
	var a = frames[i]
	var b = frames[i+1]
	var mix := clampf((tick - a.tick) / maxf(1, b.tick - a.tick), 0, 1)
	var player: Vector2 = a.player.lerp(b.player, mix)
	var r := C.CELL / 2
	if guard_id != C.NO_GUARD:
		var last: Transform2D = discovery if i == frames.size() - 2 else b.live[guard_id]
		var guard: Transform2D = a.live[guard_id].interpolate_with(last, mix)
		var at := guard.origin
		if elapsed >= duration:
			draw_colored_polygon(sight, C.ALERT)
			draw_polyline(sight, C.HELL_ALERT, C.EDGE, true)
			draw_line(at, player, C.FRAME_INK, C.FRAME, true)
			draw_dashed_line(at, player, C.GUARD_TRACK, C.BEVEL, r, true, true)
		var tip := at + guard.x * r * 2
		draw_colored_polygon(PackedVector2Array([at + guard.y*r, tip, at - guard.y*r]), C.GUARD_TRACK)
		draw_circle(at, r + C.BEVEL, C.FRAME_INK)
		draw_circle(at, r, C.GUARD_TRACK)
		draw_circle(at, C.BEVEL, C.PAPER)
	draw_circle(player, r + C.BEVEL, C.FRAME_INK)
	draw_circle(player, r, C.PLAYER_TRACK)
	draw_circle(player, r * 2, C.PLAYER_TRACK, false, C.EDGE, true)
	var bar := Vector2(0, C.SCREEN.y + C.CELL)
	draw_line(bar, bar + Vector2.RIGHT*C.SCREEN.x, C.RULE, C.BEVEL)
	var end := bar + Vector2.RIGHT*C.SCREEN.x * minf(1, elapsed / maxf(duration, C.DT))
	draw_line(bar, end, C.PLAYER_TRACK, C.BEVEL)
	draw_circle(end, C.FRAME, C.PLAYER_TRACK)
