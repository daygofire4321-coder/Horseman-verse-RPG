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

func _fits(view: SubViewport, game: Node, scroller_name: String, test_name: String) -> void:
	var screen := _node(game, scroller_name) as ScrollContainer
	_check(screen != null and screen.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		test_name + " does not use scroll.")
	if screen == null:
		return
	var bounds := Rect2(-1,-1,view.size.x + 2, view.size.y + 2)
	_check(bounds.encloses(screen.get_global_rect()),
		"%s fits %s, got %s" % [test_name, view.size, screen.get_global_rect()])
	for node in screen.find_children("*", "Button", true, false):
		if node.is_visible_in_tree():
			_check(bounds.encloses(node.get_global_rect()) and node.size.y >= 44,
				"%s %s fits %s, got %s" % [test_name, node.name, view.size, node.get_global_rect()])

func _test(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16, "economy": {"gold": 200},
		"party": {"active": ["asmodeus", "haniel", "alric"]},
	}}
	game.set("save_data", fixture)
	# Use the playable Adventure entry and real input, not direct Button.emit().
	game.call("_enter_homestead", "asmodeus")
	await _frames()
	_fits(view, game, "DailyActivitiesScroll", "Daily routine")
	var sidebar := _node(game, "DesktopPartyLedger")
	var is_pc := size.x > 820 and size.y > 440
	_check(sidebar != null and sidebar.is_visible_in_tree() == is_pc, "Phone/desktop ledger differs")
	_check(_node(game, "ArcOneContinueStory") != null and _node(game, "ArcOneContinueStory").is_visible_in_tree(),
		"Story remains on the fixed footer")
	_click(view, _node(game, "RoutineManageTab"))
	await _frames()
	_fits(view, game, "DailyActivitiesScroll", "Routine management")
	_click(view, _node(game, "RoutineTodayTab"))
	await _frames()
	_click(view, _node(game, "Daily_action_explore"))
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Explore routes")
	var discovery := _node(game, "AdventureDiscovery")
	_click(view, discovery)
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Adventure choices")
	_click(view, _node(game, "AdventureBack"))
	await _frames()
	_click(view, _node(game, "FieldCancel"))
	await _frames()
	_click(view, _node(game, "Daily_action_train"))
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Training roster")
	# Last unlock must remain reachable even on the shortest phone screen.
	var azrael := _node(game, "TrainSelect_azrael")
	for i in range(6):
		if azrael == null or azrael.is_visible_in_tree():
			break
		_click(view, _node(game, "RoutineNextPage"))
		await _frames()
	_fits(view, game, "PartyPanelScroll", "Training roster last page")
	_click(view, azrael)
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Training details")
	var confirm := _node(game, "TrainConfirm")
	_check(confirm != null and confirm.is_visible_in_tree(), "Train button is fixed while paging")
	_click(view, _node(game, "TrainCancel"))
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Training return")
	view.size = Vector2i(390, 760) if is_pc else Vector2i(1280, 720)
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Training resize")
	game.call("_bedtime_question")
	await _frames()
	_fits(view, game, "PartyPanelScroll", "Homestead bedtime")
	game.set("save_data", Save.new_save())
	game.call("_enter_interlude", "after_part_four")
	await _frames()
	_fits(view, game, "DailyActivitiesScroll", "Early camp")
	_click(view, _node(game, "Daily_Bedtime"))
	await _frames()
	_fits(view, game, "RoutineSubscreen", "Early camp bedtime")
	view.free()

func _part_nine_handoff(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 8, "household_food": {"hunger": 48, "food": 7},
		"party": {"active": ["asmodeus", "haniel", "alric"]},
	}}
	game.set("save_data", fixture)
	game.call("_start_story_at_title", "PART NINE")
	await _frames()
	# Follow the original route rather than entering the optional ambush.
	var bypass := _node(game, "SecretBypass") as Button
	if bypass != null and bypass.is_visible_in_tree():
		_click(view, bypass)
		await _frames()
	# Follow the real Part Nine skip/finish path, which must still enter the
	# canonical Haniel homestead interlude, not jump past it into Part Ten.
	var row: HBoxContainer = game.get("action_row")
	_click(view, row.get_node_or_null("SkipDialogueButton") as Control)
	await _frames()
	_check(game.get("current_interlude_id") == "homestead_haniel", "Part Nine opens Haniel's optional homestead.")
	_fits(view, game, "DailyActivitiesScroll", "Part Nine handoff")
	var footer := _node(game, "ArcOneContinueStory") as Button
	if footer == null:
		view.free()
		return
	_check(footer.text.begins_with("Start Part 10") and "A Weapon" in footer.tooltip_text
		and "No food or daily actions" in footer.tooltip_text, "The primary story button names Part Ten and explains there is no cost.")
	var screen := _node(game, "DailyActivitiesScroll")
	var optional := false
	for label in screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and "Optional free time" in label.text:
			optional = true
	_check(optional, "The visible dashboard identifies daily play as optional.")
	var train := _node(game, "Daily_action_train") as Button
	var meal := _node(game, "HouseholdShareMeal") as Button
	var rest := _node(game, "Daily_action_rest") as Button
	_check(train != null and "2 Food only" in train.text and meal != null and "1 Food only" in meal.text
		and rest != null and "1 daily action" in rest.text.to_lower(), "Food-only and daily action cost labels differ.")
	var day: RefCounted = game.get("interlude_engine")
	var actions: int = day.state["actions_left"]
	_click(view, meal)
	await _frames()
	var love: Dictionary = game.get("save_data")["campaigns"]["love_beyond"]
	_check(day.state["actions_left"] == actions and love["household_food"]["food"] == 6,
		"Sharing a meal consumes only food.")
	_click(view, _node(game, "RoutineManageTab"))
	await _frames()
	_check(_node(game, "ArcOneContinueStory").is_visible_in_tree(), "Chapter entry stays visible from Manage.")
	# Prove that players can continue with no food or action left, and that
	# continuing does not advance the day or consume anything.
	day.state["actions_left"] = 0
	love["household_food"]["food"] = 0
	game.call("_draw_interlude")
	await _frames()
	_click(view, _node(game, "ArcOneContinueStory"))
	await _frames()
	var events: Array = game.get("story_events")
	var beat: Dictionary = events[game.get("event_index")]
	_check(beat.get("kind") == "title" and beat.get("arc_part") == 10
		and game.get("story_mode") and not game.get("interlude_mode"), "Footer opens the authored Part Ten title with empty budgets.")
	_check(day.state["day"] == 1 and day.state["actions_left"] == 0 and love["household_food"]["food"] == 0,
		"Entering Part Ten leaves all routine resources alone.")
	var arc_entries: Dictionary = game.get("arc_entries")
	var resume_index := int(arc_entries[10]) + 1
	var resume_key: String = str(events[resume_index]["arc_key"])
	love["arc1_continuation_checkpoint"] = resume_key
	game.call("_enter_homestead", "haniel")
	await _frames()
	var resume := _node(game, "ArcOneContinueStory") as Button
	_check(resume != null and resume.text.begins_with("Resume Part 10"), "Returning from a Part Ten checkpoint labels it Resume.")
	if resume != null:
		_click(view, resume)
		await _frames()
		_check(game.get("event_index") == resume_index, "Resume preserves the existing bookmark.")
	view.free()

func _bedtime_from_day_seven(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.selected_campaign = "love_beyond"
	game.party_disable_disk_writes = true
	var scenarios := [
		["cliffside_asmodeus", 6, "CliffsideOrdinaryTomorrow", "BedtimeContinueStory", "PART SEVEN"],
		["forest_trails_haniel", 7, "ForestOrdinaryTomorrow", "BedtimeContinueStory", "PART EIGHT"],
		["cliffside_haniel", 8, "CliffsideOrdinaryTomorrow", "BedtimeContinueStory", "PART NINE"],
		["homestead_asmodeus", 9, "HomesteadOrdinaryTomorrow", "ArcOneContinueStory", "PART TEN"],
		["forest_trails_asmodeus", 16, "ForestOrdinaryTomorrow", "ArcOneContinueStory", "PART SEVENTEEN"],
		["homestead_haniel", 17, "HomesteadOrdinaryTomorrow", "", ""],
		["after_part_four", 4, "BedtimeOrdinaryDay", "BedtimeContinueStory", ""]
	]
	for row in scenarios:
		var id: String = row[0]
		var part: int = row[1]
		var fixture := Save.new_save()
		fixture["campaigns"] = {"love_beyond": {
			"opening_parts_completed": part, "adventures": {"day": 6},
			"household_food": {"food": 0, "hunger": 95},
			"interludes": {id: {"day": 7, "actions_left": 0, "complete": true}}
		}}
		game.save_data = fixture
		# Build the actual routine with day-seven counters and no resources.
		game.call("_enter_interlude", id)
		await _frames()
		var routine: Dictionary = game.interlude_engine.snapshot()
		_check(int(routine.day) == 7 and int(routine.actions_left) == 0, "Day seven fixture not overwritten")
		var bedtime := _node(game, "Daily_Bedtime") as Button
		if bedtime != null and not bedtime.is_visible_in_tree():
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
		_click(view, bedtime)
		await _frames()
		var ordinary := _node(game, row[2]) as Button
		var story := _node(game, row[3]) as Button if not str(row[3]).is_empty() else null
		var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1)
		_check(ordinary != null and ordinary.is_visible_in_tree() and bounds.encloses(ordinary.get_global_rect()), "%s: ordinary morning immediately visible on %s" % [id, size])
		if str(row[3]).is_empty():
			_check(_node(game, "ArcOneContinueStory") == null and _node(game, "BedtimeContinueStory") == null, "Completed Arc One has no invented chapter.")
		else:
			_check(story != null and story.is_visible_in_tree() and bounds.encloses(story.get_global_rect()) and not story.disabled, "%s: story immediately visible on %s" % [id, size])
		if not str(row[4]).is_empty() and story != null:
			_click(view, story)
			await _frames()
			var beat: Dictionary = game.story_events[game.event_index]
			_check(str(beat.get("part", "")) == row[4] and beat.get("kind") == "title" and game.story_mode and not game.interlude_mode, "%s starts %s via the actual bedtime control" % [id, row[4]])
			_check(int(game.save_data.campaigns.love_beyond.opening_parts_completed) == part and int(game.interlude_engine.state.day) == 7, "Optional exciting day does not prematurely award chapter progress or consume dawn")
		elif str(row[3]).is_empty() and ordinary != null:
			_click(view, ordinary)
			await _frames()
			_check(int(game.interlude_engine.state.day) == 8 and int(game.interlude_engine.state.actions_left) == 3, "Ordinary mornings continue past Day 7")
	view.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(2)
		return
	for size in [Vector2i(1280,720), Vector2i(390,760), Vector2i(818,320), Vector2i(420,380), Vector2i(320,560)]:
		await _test(size)
	for size in [Vector2i(1280,720), Vector2i(390,760), Vector2i(818,320)]:
		await _part_nine_handoff(size)
	for size in [Vector2i(1280,720), Vector2i(360,640), Vector2i(818,320)]:
		await _bedtime_from_day_seven(size)
	print("Routine no-scroll UI, Day Seven bedtime and Part Nine handoff: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
