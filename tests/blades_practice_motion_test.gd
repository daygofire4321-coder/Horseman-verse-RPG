extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/blades/blades_save.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(good: bool, detail: String) -> void:
	if not good:
		failures += 1
		push_error(detail)

func _settle() -> void:
	for step in 4:
		await process_frame

func _press(tree: Node, id: String) -> void:
	var button := tree.find_child(id, true, false) as Button
	_check(button != null and not button.disabled, "Button should be enabled: " + id)
	if button != null and not button.disabled:
		button.pressed.emit()

func _read_stage(tree: Node) -> Control:
	return tree.find_child("BladesPracticeStage", true, false) as Control

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var stored := Save.initial()
	stored["checkpoint"] = "opening_complete"
	_check(Save.write(stored), "Create isolated save with Weapon Partner Practice unlocked.")
	var baseline := FileAccess.get_file_as_string(Save.PATH)
	for dims in [Vector2i(360, 640), Vector2i(640, 360), Vector2i(1280, 720)]:
		var reduce: bool = dims == Vector2i(640, 360)
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion", reduce)
		var view := SubViewport.new()
		view.size = dims
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		game.call("_open_campaign", "blades")
		await _settle()
		_press(game, "BladesPractice")
		for fighter in ["Calysta", "Clover"]:
			_press(game, "BladesPractice" + fighter)
			await _settle()
			var stage := _read_stage(game)
			_check(stage != null, "Stage exists for " + fighter)
			if stage == null:
				break
			_check(stage.get("fighter") == fighter.to_lower() and stage.get("sprite") != null, "Approved sprite for " + fighter)
			_check(stage.is_processing() != reduce and stage.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Motion setting honored; stage doesn't intercept input.")
			var visible_bounds := Rect2(Vector2.ZERO, Vector2(dims)).grow(1)
			_check(visible_bounds.encloses(stage.get_global_rect()), "Practice stage on screen: %s" % str(dims))
			for action in ["BladesStrike", "BladesGuard", "BladesGuard", "BladesStrike", "BladesActivate"]:
				var button := game.find_child(action, true, false) as Button
				_check(button != null and visible_bounds.encloses(button.get_global_rect()), "Practice button on screen: %s at %s" % [action, dims])
				_press(game, action)
				await _settle()
				stage = _read_stage(game)
				_check(stage != null and stage.get("move") == action.trim_prefix("Blades").to_lower(), "Distinct practice cue: " + action)
			var practice = game.get("_blades_opening").get("practice")
			var hp := 75 if fighter == "Calysta" else 70
			_check(practice.turn == 5 and practice.hp == hp and practice.target_hp == 94 and practice.active_turns == 2 and practice.gauge == 0,
					"Strike/guard/activation retain the existing turn, HP and gauge rules.")
			_press(game, "BladesPracticeBack")
		view.free()
	_check(FileAccess.get_file_as_string(Save.PATH) == baseline, "Animated practice writes no save bytes.")
	print("BLADES PRACTICE MOTION: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(int(failures > 0))
