extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _node(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control

func _frames() -> void:
	for i in range(4):
		await process_frame

func _click(view: SubViewport, button: Button) -> void:
	_check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Clickable town control")
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		view.push_input(event, true)

func _test(size: Vector2i, homestead: bool) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {"opening_parts_completed": 17 if homestead else 6,
		"economy": {"gold": 100}, "party": {"active": ["asmodeus", "haniel", "alric"]}}}
	game.set("save_data", fixture)
	game.set("selected_campaign", "love_beyond")
	game.call("_enter_homestead" if homestead else "_enter_cliffside_day", "asmodeus")
	await _frames()
	var visit := _node(game, "Daily_VisitMarket") as Button
	for i in range(6):
		if visit == null or visit.is_visible_in_tree():
			break
		_click(view, _node(game, "RoutineNextPage") as Button)
		await _frames()
	_check(visit != null and visit.text == "Go to Town", "Daily activity name is Go to Town")
	game.call("_inventory_load") # The existing one-time starter inventory migration.
	var original_state: Dictionary = game.get("interlude_engine").state.duplicate(true)
	var original_save: Dictionary = game.get("save_data").duplicate(true)
	_click(view, visit)
	await _frames()
	var town := _node(game, "MarketCatalogView")
	var art := _node(game, "TownIllustration") as TextureRect
	_check(town != null and str(town.get("model").title) == "Cliffside", "Town is a named destination")
	_check(art != null and art.texture != null and art.size.x > 80 and art.size.y > 50, "A readable town illustration appears")
	var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
	if art != null:
		_check(bounds.encloses(art.get_global_rect()), "Illustration fits viewport")
	if town != null:
		_check(town.find_children("*", "ScrollContainer", true, false).is_empty(), "Town never scrolls")
		for node in town.find_children("*", "Button", true, false):
			_check(bounds.encloses(node.get_global_rect()), "Town button %s fits %s" % [node.name, size])
	var guard := _node(game, "TownGuardStation") as Button
	_check(guard != null and guard.text == "Guard Station" and guard.disabled and guard.pressed.get_connections().is_empty(), "Guard Station is a visible nonfunctional landmark")
	var herbalist := _node(game, "MarketMerchant_herbalist") as Button
	_check(herbalist != null and herbalist.text == "Herbalist", "Herbalist is visible on the first town page")
	var general := _node(game, "MarketSell") as Button
	_check(general != null and general.text == "General Store", "General Store is visible on first town page")
	# A growing town may require more than two pages. Verify all destinations,
	# not a hard-coded assumption that the pantry and grocer share page two.
	var destinations: Array = town.get("model").destinations
	var visited: Dictionary = {}
	for attempt in range(destinations.size() + 1):
		for route: Dictionary in destinations:
			var control := _node(game, str(route.id))
			if control != null and control.is_visible_in_tree():
				visited[str(route.id)] = true
				_check(bounds.encloses(control.get_global_rect()), "Town route %s fits %s" % [route.id, size])
		var next := _node(game, "TownNext") as Button
		if next == null or next.disabled:
			break
		_click(view, next)
		await _frames()
	_check(visited.size() == destinations.size(), "All town destinations are reachable by page")
	_check(visited.has("HouseholdBuyRations") and visited.has("MarketMerchant_grocer"), "Pantry and provisioner remain reachable")
	for attempt in range(destinations.size() + 1):
		var previous := _node(game, "TownPrevious") as Button
		if previous == null or previous.disabled:
			break
		_click(view, previous)
		await _frames()
	var forge := _node(game, "MarketMerchant_alric_smithy") as Button
	_check(forge != null and forge.text == "Alric’s Forge", "Forge is directly selectable")
	_click(view, forge)
	await _frames()
	_check(_node(game, "MarketCategory_Armor") != null, "Forge opens the existing equipment catalog")
	_click(view, _node(game, "MarketBack") as Button)
	await _frames()
	_check(_node(game, "TownIllustration") != null, "Forge back goes to town")
	_click(view, _node(game, "MarketBack") as Button)
	await _frames()
	_check(_node(game, "Daily_VisitMarket") != null, "Town back returns to original routine")
	_check(game.get("interlude_engine").state == original_state, "Visiting town doesn't spend daily resources")
	_check(game.get("save_data") == original_save, "Browsing doesn't change saved progression")
	view.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for shape in [Vector2i(1280, 720), Vector2i(360, 740), Vector2i(740, 360), Vector2i(818, 320), Vector2i(420, 380)]:
		await _test(shape, false)
		await _test(shape, true)
	if failures == 0:
		print("TOWN HUB PASS: real daily routes, town art, forge, back, no save changes, desktop and phones.")
	quit(0 if failures == 0 else 1)
