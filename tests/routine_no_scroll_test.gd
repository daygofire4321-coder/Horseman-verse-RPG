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

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(2)
		return
	for size in [Vector2i(1280,720), Vector2i(390,760), Vector2i(818,320), Vector2i(420,380), Vector2i(320,560)]:
		await _test(size)
	print("Routine no-scroll UI: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
