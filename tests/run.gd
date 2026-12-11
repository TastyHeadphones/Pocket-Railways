extends SceneTree

const Suite := preload("res://tests/test_railway.gd")

func _initialize() -> void:
	var suite := Suite.new()
	var failures := 0
	for method in suite.get_method_list():
		var test_name: String = method.name
		if not test_name.begins_with("test_"):
			continue
		var failure: String = suite.call(test_name)
		if failure.is_empty():
			print("PASS ",test_name)
		else:
			printerr("FAIL ",test_name,": ",failure)
			failures += 1
	quit(1 if failures > 0 else 0)
