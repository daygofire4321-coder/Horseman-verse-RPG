extends SceneTree
## Run with an isolated XDG_DATA_HOME (or temporary user profile on Windows).
const SaveStore = preload("res://scripts/core/save_store.gd")
const Story = preload("res://scenes/prototype_story_v23.tscn")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _event(game: Node) -> Dictionary:
	var events: Array = game.get("story_events")
	return events[int(game.get("event_index"))]


func _love(game: Node) -> Dictionary:
	return game.get("save_data")["campaigns"]["love_beyond"]


func _start_game() -> Node:
	var game := Story.instantiate()
	root.add_child(game)
	game.call("_show_love_campaign")
	return game


func _run() -> void:
	# Refuse to touch anything unless the caller deliberately isolates the save.
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Set PALEVERSE_ISOLATED_TEST=1 and use a fresh XDG_DATA_HOME.")
		quit(2)
		return
	var save := SaveStore.new_save()
	var old_progress := {"asmodeus": {"level": 3, "exp": 29}, "haniel": {"level": 2}}
	var old_inventory := {"gold": 73, "stacks": []}
	var old_party := {"active": ["asmodeus", "haniel"]}
	save["campaigns"]["love_beyond"] = {
		"opening_parts_completed": 9, "last_story_event": "end_part_9",
		"progression": old_progress, "inventory": old_inventory, "party": old_party,
	}
	_check(SaveStore.write_save(save), "Part 9 fixture must write.")
	var fixture: Dictionary = SaveStore.load_save()["campaigns"]["love_beyond"]
	var game := _start_game()
	var button := game.get("frontend_body").find_child("ArcOneContinueStory", true, false) as Button
	_check(button != null and button.text.begins_with("Start Part 10"), "A real Part 9 save offers Part 10.")
	game.call("_open_homestead_selector")
	_check(game.get("frontend_body").find_child("ArcOneContinueStory", true, false) != null,
		"Homestead selector also offers story continuation.")
	if button == null:
		quit(1)
		return
	game.call("_show_love_campaign")
	button = game.get("frontend_body").find_child("ArcOneContinueStory", true, false) as Button
	button.pressed.emit()
	_check(_event(game).get("arc_part") == 10, "The actual menu button starts the new chapter.")

	var found_gates: Array[String] = []
	var skipped_parts: Array[int] = []
	var seen_completions: Array[int] = []
	for step in range(95):
		var event := _event(game)
		var kind := str(event["kind"])
		match kind:
			"title", "line":
				var part := int(event["arc_part"])
				skipped_parts.append(part)
				game.call("_skip_story_dialogue")
			"arc_interaction":
				var key := str(event["arc_key"])
				var action := str(event["interaction"])
				found_gates.append(action)
				if action == "buy_sculpture":
					_check(_love(game)["arc1_story_flags"].get("toren_returned_and_silver_received", false),
						"Skipping dialogue must preserve the handoff and silver beat.")
					_check(not _love(game)["arc1_story_flags"].get("sculpture_purchased", false),
						"Skip must stop before the purchase, not grant the sculpture.")
					game.call("_arc_bookmark_and_exit")
					game.free()
					game = _start_game()
					game.call("_arc_begin_or_resume")
					_check(_event(game).get("arc_key") == key, "A fresh game resumes at the purchase.")
					game.call("_arc_interaction", _event(game), "Inspect only")
					_check(_event(game).get("arc_key") == key, "Examining the shelves does not purchase.")
				game.call("_arc_accept_interaction", key)
				var next := int(game.get("event_index"))
				game.call("_arc_accept_interaction", key)
				_check(int(game.get("event_index")) == next, "Repeated inputs do not advance twice.")
			"arc_end":
				var part := int(event["arc_part"])
				seen_completions.append(part)
				_check(int(_love(game)["opening_parts_completed"]) == part, "Completion persists for Part %d." % part)
				_check(not _love(game).has("arc1_continuation_checkpoint"), "Completion clears the active bookmark.")
				if part == 17:
					break
				game.call("_arc_begin_or_resume")
			_:
				_check(false, "No unplanned battle or unsupported event in Parts 10–17.")
				break
	_check(seen_completions == [10, 11, 12, 13, 14, 15, 16, 17], "All eight chapters finish in order.")
	_check(found_gates == ["set_beam", "inspect_table", "return_toren", "buy_sculpture", "give_sculpture", "enter_tower"], "All six story interactions were reachable.")
	_check(skipped_parts.has(17), "Cinematic duel is part of the same story flow.")

	var love := _love(game)
	var flags: Dictionary = love.get("arc1_story_flags", {})
	for flag in ["toren_care_promised", "azazel_offered_aid", "toren_returned_and_silver_received",
			"sculpture_purchased", "sculpture_on_shelf", "asmodeus_captured", "asmodeus_released"]:
		_check(bool(flags.get(flag, false)), "Stage flag persists after skips: " + flag)
	_check(JSON.stringify(love["progression"]) == JSON.stringify(fixture["progression"]), "Chapter completion preserves companion progression.")
	_check(JSON.stringify(love["inventory"]) == JSON.stringify(fixture["inventory"]), "Story silver did not change gold or items.")
	_check(love["party"] == old_party, "Temporary story companions did not mutate the roster.")
	game.call("_show_love_campaign")
	_check(game.get("frontend_body").find_child("ArcOneContinueStory", true, false) == null,
		"Arc ends at Part 17; no invented next chapter.")
	game.free()
	game = _start_game()
	_check(int(_love(game)["opening_parts_completed"]) == 17, "Part 17 completion survives restart.")
	_check(_love(game).get("arc1_story_flags", {}) == flags, "Story flags survive restart.")
	game.free()

	# Second pass through every authored line: exercises portrait routing, stage
	# assets, FX and the chapter titles, not just the Skip path.
	_check(SaveStore.write_save(save), "Fresh Part 9 fixture for the dialogue pass.")
	game = _start_game()
	game.call("_arc_begin_or_resume")
	var seen_lines := 0
	var seen_places: Dictionary = {}
	var saw_sign := false
	var saw_thought := false
	for step in range(360):
		var beat := _event(game)
		var kind := str(beat["kind"])
		var part := int(beat["arc_part"])
		match kind:
			"arc_end":
				if part == 17:
					break
				game.call("_arc_begin_or_resume")
			"arc_interaction":
				game.call("_arc_accept_interaction", beat["arc_key"])
			_:
				if kind == "line":
					seen_lines += 1
					seen_places[beat["background"]] = true
					saw_sign = saw_sign or beat["speaker"] == "HANIEL [SIGNING]"
					saw_thought = saw_thought or beat["speaker"] == "HANIEL [THOUGHT]"
					_check(game.get("scene_image").texture != null, "A story stage always has a background.")
					if beat["speaker"] == "HANIEL [SIGNING]":
						_check(game.get("last_portrait_speaker") == "haniel", "Signed lines light Haniel’s portrait.")
					_check(not game.get("battle_demo") and not game.get("alley_mode")
						and not game.get("bear_mode"), "Cinematic beats never start combat.")
				game.call("_advance_event")
	_check(seen_lines >= 270, "The dialogue pass renders all chapters, not just chapter headings.")
	_check(saw_sign and saw_thought, "Haniel’s signs and thoughts remain separate on screen.")
	for place in ["michael_office", "heaven_bridge", "banquet_hall", "father_chamber"]:
		_check(seen_places.has(place), "Part 17 includes its scripted stage: " + place)
	game.free()
	print("Arc 1 continuation tests: %s" % ("PASS" if failures.is_empty() else "FAIL (%d)" % failures.size()))
	quit(0 if failures.is_empty() else 1)
