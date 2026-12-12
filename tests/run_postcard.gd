extends SceneTree

# 独立开发样例。使用定点误差触发三轮实际计分，不改每日纪录。
const C := preload("res://scripts/config.gd")
const Postcard := preload("res://scripts/postcard.gd")
const Strings := preload("res://scripts/strings.gd")

class DemoRun extends "res://scripts/forecast_run.gd":
	func save_best() -> void:
		pass

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	Strings.install()
	var run := DemoRun.new("2026-12-13")
	run.best = 0
	for offset in [0.2, 1.6, 0.9]:
		run.prepare()
		run.resolve(run.poses.back().origin + Vector2.RIGHT * C.CELL * offset)
	var ok := true
	for daily in [true, false]:
		var card := Postcard.new()
		root.add_child(card)
		if daily:
			card.daily(run)
		else:
			card.hell(4018, true, 3917)
		var sample := "sample-daily.png" if daily else "sample-hell.png"
		ok = ok and card.canvas.size == C.CARD_SIZE and card.png.is_empty()
		ok = ok and card.duration(4018) == "01:06.9"
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			await process_frame
			card.filename = "test-" + str(Time.get_ticks_usec()) + sample
			var path := "user://" + card.filename
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = card.area.get_center()
			root.push_input(click, true)
			ok = ok and not FileAccess.file_exists(path)
			click.pressed = true
			root.push_input(click, true)
			var img := Image.new()
			if FileAccess.file_exists(path):
				ok = ok and img.load(path) == OK and img.get_size() == C.CARD_SIZE
				print("Development sample: ", ProjectSettings.globalize_path(path))
			else:
				ok = false
		card.queue_free()
		await process_frame
	print("Postcard: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
