extends SceneTree

const Cases := preload("res://tests/test_cases.gd")

func _initialize() -> void:
	var suite := Cases.new()
	var total := 0
	var failed := 0
	for method in suite.get_script().get_script_method_list():
		var test := String(method.name)
		if not test.begins_with("test_"):
			continue
		total += 1
		if is_same(suite.call(test), true):
			print("[PASS] ", test)
		else:
			failed += 1
			printerr("[FAIL] ", test)
	if total == 0:
		printerr("[FAIL] No test_* cases found")
	print("Total: %d, failed: %d" % [total, failed])
	quit(0 if total > 0 and failed == 0 else 1)
