extends SceneTree
const Game = preload("res://scenes/prototype_story_v29.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const PART6 := [
	["Haniel felt heavy and tired as they entered the human town nearest their camp. Its dirt roads were busier than anything she'd imagined.", "cliffside_streets.webp"],
	["Hey, miss, could ya come and give my friend some help? He's hurt pretty bad.", "cliffside_alley_battle.webp"],
	["Two thugs stood watch over Haniel as the others surrounded Alric.", "cliffside_alley_battle.webp"],
	["Alric sat the youth against the alley wall, and Asmodeus returned to Haniel.", "cliffside_alley_battle.webp"],
]
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)


func _texture(game: Node) -> String:
	var actual := game.get("scene_image").texture as Texture2D
	return actual.resource_path.get_file() if actual != null else ""


func _open_field(game: Node, id: String) -> void:
	var button := game.get("frontend_body").find_child(id, true, false) as Button
	_check(button != null and not button.disabled, id + " is available.")
	if button != null and not button.disabled:
		button.pressed.emit()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 16, "arc1_continuation_checkpoint": "17/01"}
	_check(Save.write_save(save), "Can write isolated fixture.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_load_story_if_needed")
	game.set("story_mode", true)
	var events: Array = game.get("story_events")
	for expected in PART6:
		var i := events.find_custom(func(e): return e.get("text") == expected[0])
		_check(i >= 0, "Missing story beat " + str(expected[0]))
		if i < 0:
			continue
		game.set("event_index", i)
		game.call("_show_event")
		_check(_texture(game) == expected[1], "Expected story art " + str(expected[1]) + ", found " + _texture(game))
	var seen := 0
	for i in events.size():
		var evt: Dictionary = events[i]
		if evt.get("kind") != "alley_wave":
			continue
		seen += 1
		game.set("event_index", i)
		game.call("_show_event")
		_check(game.get("alley_mode"), "Story wave %d is still interactive." % seen)
		_check(int(game.get("wave_engine").get("wave")) == seen, "Different story-wave roster is retained.")
		_check(not _texture(game).begins_with("0"), "No story plate duplicates characters in battle.")
		game.call("_finish_alley_wave")
		_check(game.get("current_curated_image").is_empty(), "Previous plate does not bleed into the next scene.")
	_check(seen == 2, "Both original waves are retained.")
	game.call("_enter_cliffside_day", "haniel")
	_open_field(game, "Daily_action_explore_safely")
	_open_field(game, "FieldStory_lost_child")
	_check(_texture(game) == "cliffside_bakers_row.webp", "Market child gets the steps and baker storefront.")
	_open_field(game, "FieldBack")
	_check(_texture(game) == "market_street_bg.webp", "Back shows the default area stage.")
	_open_field(game, "FieldStory_broken_cart")
	_check(_texture(game) == "cliffside_side_gate.webp", "Broken cart receives the side lane.")
	_open_field(game, "FieldBack")
	game.call("_show_adventure_story", int(game.get("field_visit")), "false_toll")
	_check(_texture(game) == "cliffside_side_gate.webp", "New encounter uses the same optional scene system.")
	_check(int(game.get("interlude_engine").state["actions_left"]) == 3, "Looking at art spends no action.")
	game.call("_adventure_write", {"followups": {"follow_caravan": "pending"}})
	game.call("_enter_forest_road", "haniel")
	_open_field(game, "Daily_action_explore")
	_open_field(game, "AdventureFollow_follow_caravan")
	_check(_texture(game) == "forest_caravan_stop.webp", "Caravan follow-up uses the damaged forest stop.")
	print("Cliffside art test: ", failures, " failure(s).")
	quit(1 if failures else 0)
