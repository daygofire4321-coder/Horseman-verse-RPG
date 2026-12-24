extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _node(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control

func _frames() -> void:
	for i in range(3):
		await process_frame

func _click(view: SubViewport, control: Control) -> void:
	_check(control != null and control.is_visible_in_tree(), "Click target is visible")
	if control == null or not control.is_visible_in_tree():
		return
	var point := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		view.push_input(event, true)

# The two authored forest interludes and each unlocked optional routine
# must have a normal, visible path to the next chapter at any day number.
const TITLES := ["", "PART ONE", "PART TWO", "PART THREE", "PART FOUR", "PART FIVE", "PART SIX",
	"PART SEVEN", "PART EIGHT", "PART NINE", "PART TEN", "PART ELEVEN", "PART TWELVE",
	"PART THIRTEEN", "PART FOURTEEN", "PART FIFTEEN", "PART SIXTEEN", "PART SEVENTEEN"]
const SHAPES := [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(818, 320)]
var scenarios_tested := 0

func _open_bedtime(view: SubViewport, game: Node) -> bool:
	# A legitimate first-level-up offers an independent permanent choice.
	# Defer it here so this suite continues testing bedtime navigation.
	for i in 2:
		var deferred := game.find_child("LoveDeferInheritance",true,false) as Button
		if deferred == null or not deferred.is_visible_in_tree(): break
		_click(view,deferred)
		await _frames()
	var bedtime := _node(game, "Daily_Bedtime") as Button
	if is_instance_valid(bedtime) and not bedtime.is_visible_in_tree():
		_click(view, _node(game, "RoutineManageTab"))
		await _frames()
		for i in range(10):
			if bedtime.is_visible_in_tree():
				break
			var next := _node(game, "RoutineNextPage") as Button
			if next == null or next.disabled:
				break
			_click(view, next)
			await _frames()
	if bedtime == null or not bedtime.is_visible_in_tree() or bedtime.disabled:
		_check(false, "Actual bedtime action is absent")
		return false
	_click(view, bedtime)
	await _frames()
	return true

func _check_fit(view: SubViewport, button: Button, label: String) -> bool:
	var good := is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled and Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(button.get_global_rect())
	_check(good, label + " visible, enabled and inside viewport")
	return good

func _case(view: SubViewport, game: Node, id: String, part: int, day: int, shape: Vector2i) -> void:
	if is_instance_valid(game._love_abilities) and game._love_abilities.visible: game._love_abilities.dismiss()
	view.size = shape
	await _frames()
	var fixture := Save.new_save()
	# Alternate clean/legacy saves with previously cleared Arc One saves
	# whose current story run is intentionally earlier. Unlocks must stay.
	var historical := 17 if scenarios_tested % 2 == 1 else part
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": historical, "adventures": {"day": day - 1},
		"household_food": {"food": 0, "hunger": 95},
		"party": {"active": ["asmodeus", "haniel", ""]},
		"interludes": {id: {"day": day, "actions_left": 0, "complete": true}}
	}}
	if historical != part:
		fixture.campaigns.love_beyond["last_story_event"] = "end_part_%d" % part
	game.save_data = fixture
	game.selected_campaign = "love_beyond"
	game.story_mode = id.begins_with("after_part_")
	if game.story_mode:
		for i in game.story_events.size():
			if game.story_events[i].get("kind") == "interlude" and game.story_events[i].get("id") == id:
				game.event_index = i
				break
		game.call("_show_event")
		await _frames()
		var bypass := _node(game, "SecretBypass") as Button
		if bypass != null and bypass.is_visible_in_tree():
			_click(view, bypass)
			await _frames()
	else:
		game.call("_enter_interlude", id)
	await _frames()
	if game.interlude_engine == null:
		_check(false, "Routine entry failed: " + id)
		return
	var context := "%s · Part %d · Day %d · %s" % [id, part, day, shape]
	_check(int(game.interlude_engine.state.day) == day, context + ": starts with existing day")
	var original_cursor: int = game.event_index
	if not await _open_bedtime(view, game):
		return
	var ordinary_name := "BedtimeOrdinaryDay"
	if id.begins_with("cliffside_"):
		ordinary_name = "CliffsideOrdinaryTomorrow"
	elif id.begins_with("forest_trails_"):
		ordinary_name = "ForestOrdinaryTomorrow"
	elif id.begins_with("homestead_"):
		ordinary_name = "HomesteadOrdinaryTomorrow"
	var story_name := "BedtimeContinueStory" if part < 9 else "ArcOneContinueStory"
	var ordinary := _node(game, ordinary_name) as Button
	var exciting := _node(game, story_name) as Button
	if not _check_fit(view, ordinary, context + " ordinary"):
		return
	if part < 17:
		if not _check_fit(view, exciting, context + " exciting"):
			return
	else:
		_check(exciting == null, context + ": no fictitious Part 18 after finale")
	# Every authored and optional routine can safely spend another ordinary day.
	_click(view, ordinary)
	await _frames()
	_check(int(game.interlude_engine.state.day) == day + 1 and int(game.interlude_engine.state.actions_left) == 3 and not game.interlude_engine.state.complete, context + ": ordinary dawn advances and refreshes")
	_check(game.event_index == original_cursor and game._current_story_part() == part and game._completed_story_part() == historical, context + ": ordinary dawn preserves current story and historical unlocks")
	_check(int(game.save_data.campaigns.love_beyond.household_food.food) == 0, context + ": no food required for dawn")
	# Check the newly rendered bedtime menu, not just the original fixture.
	if not await _open_bedtime(view, game):
		return
	exciting = _node(game, story_name) as Button
	if part == 17:
		_check(exciting == null, context + ": still no next chapter after another ordinary day")
	else:
		if not _check_fit(view, exciting, context + " exciting after ordinary dawn"):
			return
		_click(view, exciting)
		await _frames()
		var beat: Dictionary = game.story_events[game.event_index]
		_check(beat.get("kind") == "title" and str(beat.get("part", "")) == TITLES[part + 1] and game.story_mode and not game.interlude_mode, context + ": actual bedtime button opens next chapter")
		_check(game._current_story_part() == part and game._completed_story_part() == historical, context + ": starting chapter preserves current and historical progress")
	scenarios_tested += 1

func _restarted_arc_route(view: SubViewport, game: Node) -> void:
	var fixture := Save.new_save()
	fixture.campaigns["love_beyond"] = {"opening_parts_completed":17, "last_story_event":"end_part_9",
		"economy":{"gold":73},"party":{"active":["asmodeus","haniel","alric"],"unlocked":["asmodeus","haniel","alric","azrael"]},
		"arc1_story_flags":{"azrael_roster_unlocked":true},"adventures":{"day":6},
		"interludes":{"homestead_haniel":{"day":7,"actions_left":0,"complete":false}}}
	game.save_data = fixture
	game.selected_campaign = "love_beyond"
	game.call("_enter_homestead", "haniel")
	await _frames()
	_check(game._current_story_part() == 9 and game._love_cleared_through() == 17, "Earlier run and all historical chapter unlocks coexist")
	if not await _open_bedtime(view, game):
		return
	var story := _node(game, "ArcOneContinueStory") as Button
	if not _check_fit(view, story, "Mismatched save: Exciting Day Part 10"):
		return
	_click(view, story)
	await _frames()
	_check(game.story_events[game.event_index].get("arc_part") == 10, "Part 10 opens from the mismatched save")
	# Exercise the actual end-of-chapter handoff on every later chapter.
	for part in range(10, 18):
		var found := -1
		for i in game.story_events.size():
			var beat: Dictionary = game.story_events[i]
			if beat.get("arc_part") == part and beat.get("kind") == "arc_end":
				found = i
				break
		if found < 0:
			_check(false, "Missing authored completion for Part %d" % part)
			return
		game.event_index = found
		game.call("_show_event")
		await _frames()
		_check(game._current_story_part() == part and game._completed_story_part() == 17, "Chapter %d completion advances current run without reducing unlocked chapters" % part)
		_check(game.save_data.campaigns.love_beyond.economy.gold == 73, "Story completion preserves gold")
		if part == 17:
			break
		var next: Button
		for child in game.action_row.get_children():
			if child is Button and child.text.begins_with("Continue to Part") and child.is_visible_in_tree():
				next = child
				break
		if not _check_fit(view, next, "Continue from Part %d" % part):
			return
		_click(view, next)
		await _frames()
		_check(game.story_events[game.event_index].get("arc_part") == part + 1, "Normal story continuation starts next part")
		# Part 11 opens an optional spar prompt at its title. Follow
		# the normal noncombat choice before exercising its end screen.
		var bypass := _node(game, "SecretBypass") as Button
		if bypass != null and bypass.is_visible_in_tree():
			_click(view, bypass)
			await _frames()

	_check(game._arc_next_part() == 0 and game._love_cleared_through() == 17, "Finale truly ends the current run")

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var view := SubViewport.new()
	view.size = SHAPES[0]
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.party_disable_disk_writes = true
	game.call("_load_story_if_needed")
	await _frames()
	await _case(view, game, "after_part_four", 4, 7, SHAPES[0])
	await _case(view, game, "after_part_five", 5, 30, SHAPES[1])
	for part in range(6, 18):
		var regions := ["cliffside_", "forest_trails_"]
		if part >= 9:
			regions.append("homestead_")
		for region in regions:
			for actor in ["asmodeus", "haniel"]:
				# Vary layout and day throughout all chapter/region/POV pairs.
				var shape: Vector2i = SHAPES[scenarios_tested % SHAPES.size()]
				var day: int = [1, 7, 30][scenarios_tested % 3]
				await _case(view, game, region + actor, part, day, shape)
		print("BEDTIME MATRIX Part ", part, " · scenarios ", scenarios_tested)
	view.size = SHAPES[0]
	await _frames()
	await _restarted_arc_route(view, game)
	view.free()
	print("ARC ONE DAY TRANSITIONS ", "PASS" if failures == 0 else "FAIL", ": ", scenarios_tested, " routine/chapter/POV combinations through finale.")
	quit(0 if failures == 0 else 1)
