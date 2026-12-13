extends "res://frontend/view.gd"

const Skyline := preload("res://frontend/skyline.gd")
const Field := preload("res://frontend/view.gd")
var canvas: SubViewport
var art: Field
var png := PackedByteArray()
var filename: String
var caption: Node2D
var area: Rect2

# 在结算时只渲染一次。提前准备字节，浏览器下载直接响应点击手势。
func compose(rect: Rect2, day: String, daily_run: bool) -> void:
	area = rect
	filename = "sixseconds-%s-%s-%d.png" % ["daily" if daily_run else "hell", day, int(Time.get_unix_time_from_system())]
	process_mode = Node.PROCESS_MODE_ALWAYS
	action_plate(area, C.ROW_FOCUS, C.ACCENT).gui_input.connect(on_button)
	feedback("card.download" if OS.has_feature("web") else "card.save")
	canvas = SubViewport.new()
	canvas.size = C.CARD_SIZE
	canvas.size_2d_override = C.CARD_CANVAS
	canvas.size_2d_override_stretch = true
	canvas.disable_3d = true
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(canvas)
	art = Field.new()
	canvas.add_child(art)
	art.box(C.CARD_FIELD, C.MENU_BG)
	var sky := Skyline.new(true)
	sky.position = C.CARD_SKY
	art.add_child(sky)
	art.box(C.CARD_FIELD, C.CARD_SHADE)
	var accent := C.ACCENT if daily_run else C.PULSE
	art.corners(C.CARD_EDGE, accent, C.CELL)
	for i in C.BRAND_BARS:
		var pt := C.CARD_BRAND + Vector2.RIGHT * i * C.BRAND_STEP
		art.line(art, [pt + Vector2.DOWN*C.SMALL, pt + Vector2.RIGHT*C.BRAND_STEP], C.PULSE if i == 0 else C.PAPER, C.BEVEL)
	Text.write(art, tr("game.title"), C.CARD_BRAND_TEXT, C.SUBTITLE, C.PAPER, false, INF, C.HEAD_PEN)
	Text.write(art, tr("forecast.daily" if daily_run else "card.day") % day, C.CARD_DATE, C.BAR_TYPE, accent)
	Text.write(art, tr("menu.forecast" if daily_run else "card.clear"), C.CARD_LABEL, C.TITLE_SIZE, C.PAPER, false, INF, C.HEAD_PEN)
	Text.write(art, tr("title.english"), C.CARD_FOOT, C.SMALL, C.SOFT_INK)
	art.plate(C.CARD_TAG, C.MENU_BG, accent)
	Text.write(art, tr("title.code") if daily_run else tr("card.limit") % C.HELL_SECONDS, C.CARD_TAG.get_center() - Vector2.DOWN*C.SMALL/2, C.SMALL, accent, true)
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(encode, CONNECT_ONE_SHOT)

func daily(run) -> void:
	compose(C.CARD_DAILY, run.day, true)
	Text.write(art, str(run.total), C.CARD_TOTAL, C.CARD_SCORE_SIZE, C.ACCENT, false, INF, C.HEAD_PEN)
	Text.write(art, tr("card.total") % run.maximum(), C.CARD_MAX, C.CARD_VALUE_SIZE, C.SOFT_INK)
	for i in run.scores.size():
		var slot := C.CARD_ROUND
		slot.position.x += i * C.CARD_STEP
		art.plate(slot, C.TILE, C.RULE)
		Text.write(art, tr("card.round") % (i+1), slot.position + C.CARD_INDEX, C.SMALL, C.PULSE)
		Text.write(art, str(run.scores[i]), slot.position + C.CARD_DIGIT, C.CARD_VALUE_SIZE, C.PAPER, true)
		var length: float = slot.size.x * run.scores[i] / C.PERCENT
		art.box(Rect2(Vector2(slot.position.x, slot.end.y), Vector2(length,C.BEVEL)), C.ACCENT)
	Text.write(art, tr("forecast.best") % [run.best, run.maximum()], C.CARD_BEST, C.BODY, C.PULSE)

func duration(ticks: int) -> String:
	var seconds := ticks / C.HZ
	return tr("score.duration") % [seconds/C.SECONDS_PER_MINUTE, seconds%C.SECONDS_PER_MINUTE, ticks*C.TENTHS/C.HZ%C.TENTHS]

func hell(ticks: int, synced: bool, best: int) -> void:
	compose(C.CARD_HELL, Time.get_date_string_from_system(), false)
	Text.write(art, duration(ticks), C.CARD_TOTAL, C.CARD_TIME_SIZE, C.PULSE, false, C.CARD_TIME_LIMIT, C.HEAD_PEN)
	Text.write(art, tr("hell.done"), C.CARD_BADGE, C.BODY, C.PAPER)
	Text.write(art, tr("card.sync" if synced else "card.missed"), C.CARD_ROUND.position, C.SUBTITLE, C.ACCENT if synced else C.SOFT_INK)
	if best > 0:
		Text.write(art, tr("record.hell") % duration(best), C.CARD_BEST, C.BODY, C.PULSE)

func encode() -> void:
	var picture := canvas.get_texture().get_image()
	if picture:
		png = picture.save_png_to_buffer()
	canvas.queue_free()
	if png.is_empty():
		feedback("card.failed")

func feedback(key: String) -> void:
	if caption:
		caption.hide()
		caption.queue_free()
	caption = Text.write(self, tr(key), area.get_center()-Vector2.DOWN*C.BAR_TYPE/2, C.BAR_TYPE, C.ENEMY if key == "card.failed" else C.ACCENT, true, area.size.x-C.CELL)

func on_button(event: InputEvent) -> void:
	var tap: bool = event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	if not tap or not event.pressed or png.is_empty():
		return
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(png, filename, "image/png")
		feedback("card.sent")
		return
	var path := "user://" + filename
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file or not file.store_buffer(png):
		feedback("card.failed")
		return
	file.close()
	print(ProjectSettings.globalize_path(path))
	feedback("card.saved")
