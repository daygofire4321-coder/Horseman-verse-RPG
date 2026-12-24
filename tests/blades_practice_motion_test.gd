extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Stage := preload("res://scripts/blades/practice_stage.gd")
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
	_check(Stage.frame_at("strike", 0.15, false) == 0 and Stage.frame_at("strike", 0.50, false) == 1
		and Stage.frame_at("strike", 0.77, false) == 0 and Stage.frame_at("strike", 0.98, false) == -1,
		"Strike selects distinct anticipation, extension, recovery, and idle art.")
	_check(Stage.frame_at("guard", 0.50, false) == 2 and Stage.frame_at("activate", 0.50, false) == 3,
		"Guard and activation have dedicated sprites.")
	_check(Stage.frame_at("strike", 0.59, true) == -1, "Reduced motion avoids freezing a displaced strike pose.")
	# Curves must remain drawable as they sway, across both rising and
	# horizontal attack flames at phone and desktop scales.
	for direction in [Vector2.UP, Vector2(1.0, -0.29), Vector2(0.33, -1.0)]:
		for span in [18.0, 93.0, 260.0]:
			var original := Stage.flame_shape(Vector2.ZERO, direction, span, span * 0.21, 0.0, 0.3)
			var shifted := Stage.flame_shape(Vector2.ZERO, direction, span, span * 0.21, 1.7, -0.8)
			_check(original.size() == 29 and original != shifted,
				"Flame contours are subdivided and actually flicker.")
			_check(original == Stage.flame_shape(Vector2.ZERO, direction, span, span * 0.21, 0.0, 0.3),
				"Identical motion sample remains deterministic.")
			for phase in range(0, 32):
				var contour := Stage.flame_shape(Vector2.ZERO, direction, span, span * 0.16,
					phase * 0.71, sin(phase * 0.55) * 1.7)
				_check(Geometry2D.triangulate_polygon(contour).size() >= 3,
					"Every animated flame contour must triangulate.")
	for who in ["clover", "calysta"]:
		var windup := Stage.beat(who, "strike", 0.18, false)
		var impact := Stage.beat(who, "strike", 0.46, false)
		var settled := Stage.beat(who, "strike", 1.0, false)
		_check(windup.step < 0.0 and windup.contact == 0.0 and impact.step > 0.8 and impact.contact > 0.90
			and settled.step == 0.0 and settled.contact == 0.0, "Strike has windup, impact hold, and recovery: " + who)
		var still := Stage.beat(who, "strike", 0.0, true)
		_check(still.step == 0.0 and still.lift == 0.0 and still.contact > 0.0, "Reduced motion shows static strike feedback: " + who)
		_check(Stage.beat(who, "guard", 0.31, false).step < 0.0
			and Stage.beat(who, "activate", 0.58, false).lift > 0.0, "Separate guard and partner choreography: " + who)
	for dims in [Vector2i(360, 640), Vector2i(640, 360), Vector2i(740, 360), Vector2i(1280, 720)]:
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
			var base_path: String = "res://assets/blades/practice/" + str(fighter).to_lower()
			_check(stage.call("pose_texture", -1, 1.0).resource_path == base_path + ".png" and
				stage.call("pose_texture", 1, 0.5).resource_path == base_path + "_action_atlas.png",
				"Uncharged practice still uses the original unarmed art: " + fighter)
			var blade_idle := stage.get("blade_sprite") as Texture2D
			var blade_atlas := stage.get("blade_actions") as Texture2D
			_check(blade_idle != null and blade_idle.get_size() == Vector2(204, 204) and
				blade_atlas != null and blade_atlas.get_size() == Vector2(816, 204),
				"Blade idle and four weapon poses use the original anchored dimensions: " + fighter)
			var atlas := stage.get("actions") as Texture2D
			_check(atlas != null and atlas.get_width() == 816 and atlas.get_height() == 204,
				"Four action frames are loaded for " + fighter)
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
			_check(stage != null and stage.get("empowered"), "Partner activation uses the empowered cue.")
			_check(stage.call("pose_texture", 3, 0.5).resource_path == base_path + "_blade_action_atlas.png" and
				stage.call("pose_texture", -1, 1.0).resource_path == base_path + "_blade.png",
				"Partner summons the visible weapon and retains it in idle Blade mode: " + fighter)
			var hp := 77 if fighter == "Calysta" else 72
			_check(practice.turn == 5 and practice.hp == hp and practice.target_hp == 94 and practice.active_turns == 2 and practice.gauge == 0,
					"Strike/guard/activation retain turn and gauge rules; HP reflects innate defense.")
			_press(game, "BladesStrike")
			await _settle()
			_press(game, "BladesStrike")
			await _settle()
			stage = _read_stage(game)
			_check(stage != null and not stage.get("active") and stage.get("empowered"),
				"The last charged turn still plays the charged strike, after the HUD duration hits zero.")
			_check(stage.call("pose_texture", 1, 0.5).resource_path == base_path + "_blade_action_atlas.png" and
				stage.call("pose_texture", -1, 1.0).resource_path == base_path + ".png",
				"Final weapon strike correctly returns to the normal form at rest: " + fighter)
			for time in [0.15, 0.34, 0.46, 0.69, 0.89]:
				if stage != null:
					stage.set("elapsed", time)
					stage.queue_redraw()
					await process_frame
			if reduce:
				await create_timer(Stage.STRIKE_TIME + 0.05).timeout
				_check(stage.get("elapsed") >= Stage.STRIKE_TIME, "Reduced motion settles the expired form.")
			else:
				_check(stage.call("pose_texture", -1, 1.0).resource_path == base_path + ".png", "Restored base art after Blade mode.")
			for remaining_strike in 10:
				if practice.finished():
					break
				_press(game, "BladesStrike")
				await _settle()
			stage = _read_stage(game)
			_check(stage != null and not stage.get("target_present") and practice.target_hp == 0,
				"KO target state hides the dummy after the closing strike.")
			_press(game, "BladesPracticeBack")
		view.free()
	_check(FileAccess.get_file_as_string(Save.PATH) == baseline, "Animated practice writes no save bytes.")
	print("BLADES PRACTICE MOTION: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(int(failures > 0))
