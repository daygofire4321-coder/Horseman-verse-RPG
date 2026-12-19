extends SceneTree
const Game = preload("res://scenes/prototype_story_v27.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Food = preload("res://scripts/core/household_food.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _press(game: Node, id: String) -> void:
	var b := _button(game, id)
	_check(b != null and not b.disabled, id + " is playable.")
	if b != null and not b.disabled:
		b.pressed.emit()


func _actions(game: Node) -> int:
	return int(game.get("interlude_engine").state["actions_left"])


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var initial := Save.new_save()
	initial["campaigns"]["love_beyond"] = {"opening_parts_completed": 16, "arc1_continuation_checkpoint": "17/01"}
	_check(Save.write_save(initial), "Legacy-shaped save is written first.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_enter_cliffside_day", "haniel")
	_press(game, "Daily_action_explore_safely")
	_press(game, "FieldStory_lost_child")
	_press(game, "FieldBack")
	_press(game, "FieldCancel")
	_check(_actions(game) == 3 and game.call("_field_outcomes").is_empty(), "Looking and backing out spends nothing.")

	_press(game, "Daily_action_explore_safely")
	_press(game, "FieldStory_lost_child")
	var ticket := int(game.get("field_visit"))
	_press(game, "FieldChoice_walk")
	game.call("_finish_field_story", ticket, "lost_child", "walk")
	_check(_actions(game) == 2 and Food.read(game.get("save_data"))["food"] == 5, "One action and one reward despite stale duplicate input.")
	_check(Save.load_save()["campaigns"]["love_beyond"]["field_outcomes"]["lost_child"] == "walk", "The chosen outcome survives reload.")
	game.call("_enter_cliffside_day", "asmodeus")
	_press(game, "Daily_action_explore")
	var resolved := _button(game, "FieldStory_lost_child")
	_check(resolved != null and resolved.disabled, "The same town story does not pay out again for the other POV.")
	_press(game, "FieldOutlawRoute")
	_check(_actions(game) == 2 and game.get("live_outlaw_active"), "Asmodeus's existing outlaw route still spends exactly one action.")
	game.call("_retreat_outlaw")

	game.call("_enter_interlude", "after_part_four")
	_press(game, "Daily_action_explore")
	_press(game, "FieldStory_quiet_demon")
	_press(game, "FieldChoice_space")
	_check(game.call("_field_outcomes")["quiet_demon"] == "space" and _actions(game) == 2, "Forest visit supports a non-reward outcome.")
	game.call("_enter_homestead", "haniel")
	_press(game, "Daily_action_explore")
	_press(game, "FieldStory_field_edge")
	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Remove the test backup.")
	_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Temporarily block the exploration save.")
	_press(game, "FieldChoice_gather")
	_check(_actions(game) == 3 and not game.call("_field_outcomes").has("field_edge")
		and Food.read(game.get("save_data"))["food"] == 5, "A failed save rolls back actions, story reward and outcome.")
	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Unblock saving.")
	_press(game, "Daily_action_explore")
	_press(game, "FieldStory_field_edge")
	_press(game, "FieldChoice_gather")
	var saved: Dictionary = Save.load_save()["campaigns"]["love_beyond"]
	_check(saved["field_outcomes"]["field_edge"] == "gather" and int(saved["household_food"]["food"]) == 6,
		"Retry commits a single shared food and outcome.")
	_check(int(saved["opening_parts_completed"]) == 16 and saved["arc1_continuation_checkpoint"] == "17/01",
		"None of the optional scenes modify the authored story bookmark.")
	game.free()
	if failures == 0:
		print("FIELD STORIES PASS: three regions, harmless preview, saved choices, rollback and legacy outlaw route.")
	quit(int(failures != 0))
