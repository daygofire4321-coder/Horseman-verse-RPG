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


func _frames() -> void:
	await process_frame
	await process_frame
	await process_frame


func _lookup(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control


func _click(view: SubViewport, game: Node, id: String) -> void:
	var control := _lookup(game, id) as Button
	_check(is_instance_valid(control) and not control.disabled, id + " is enabled")
	if not is_instance_valid(control) or control.disabled:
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


func _fits(view: SubViewport, game: Node) -> void:
	var shop := _lookup(game, "MarketCatalogView")
	_check(is_instance_valid(shop), "The current screen is the market.")
	if not is_instance_valid(shop):
		return
	_check(shop.find_children("*", "ScrollContainer", true, false).is_empty(), "No market scrollbar exists.")
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(0.5)
	var balance := _lookup(game, "MarketGoldBalance") as Label
	_check(balance != null and balance.is_visible_in_tree(), "Gold balance is visible")
	if balance != null:
		var gold: int = int(game.get("save_data").campaigns.love_beyond.economy.gold)
		_check(balance.text == "Gold: %d" % gold, "Displayed gold matches the actual wallet")
		var required := balance.get_theme_font("font").get_string_size(balance.text, HORIZONTAL_ALIGNMENT_LEFT, -1, balance.get_theme_font_size("font_size")).x
		_check(balance.size.x >= required and bounds.encloses(balance.get_global_rect()), "Entire gold balance fits in %s" % view.size)
		var pause := game.find_child("OpenPauseMenu", true, false) as Control
		_check(pause == null or not pause.get_global_rect().intersects(balance.get_global_rect()), "Pause does not obscure gold balance")
	for child: Node in shop.find_children("*", "Button", true, false):
		var control := child as Control
		if control.is_visible_in_tree():
			_check(bounds.encloses(control.get_global_rect()), "%s fits in %s: %s" % [control.name, view.size, control.get_global_rect()])


func _test(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 17, "economy": {"gold": 500},
		"party": {"active": ["asmodeus", "haniel", "alric"]},
	}}
	game.set("save_data", fixture)
	game.call("_show_love_adventure")
	await _frames()
	# The older campaign page may page/scroll before reaching its existing Market button.
	var entry := _lookup(game, "LoveMarket") as Button
	_check(is_instance_valid(entry), "Reachable from the Love Beyond Adventure entry.")
	if not is_instance_valid(entry):
		view.free()
		return
	entry.pressed.emit()
	await _frames()
	_fits(view, game)
	# Check every real town destination, including the late-game shops and pantry.
	var routes: Array = _lookup(game, "MarketCatalogView").get("model").destinations
	var town_visited: Dictionary = {}
	for attempt in range(routes.size() + 1):
		for route: Dictionary in routes:
			var control := _lookup(game, str(route.id))
			if control != null and control.is_visible_in_tree():
				town_visited[str(route.id)] = true
		var next_town := _lookup(game, "TownNext") as Button
		if next_town == null or next_town.disabled:
			break
		_click(view, game, "TownNext")
		await _frames()
		_fits(view, game)
	_check(town_visited.size() == routes.size(), "Every town destination is reachable, including the last page.")
	for attempt in range(routes.size() + 1):
		var previous_town := _lookup(game, "TownPrevious") as Button
		if previous_town == null or previous_town.disabled:
			break
		_click(view, game, "TownPrevious")
		await _frames()
		_fits(view, game)
	_click(view, game, "MarketMerchant_alric_smithy")
	await _frames()
	_fits(view, game)
	var shop := _lookup(game, "MarketCatalogView")
	if not is_instance_valid(shop):
		view.free()
		return
	_check(bool(shop.get("mobile")) == (size.x <= 820 or size.y <= 440), "Correct layout selected.")
	var visited: Dictionary = {}
	for attempt in range(20):
		for card: Node in shop.find_children("MarketSelect_*", "Button", true, false):
			visited[str(card.name)] = true
		var next := _lookup(game, "MarketNext") as Button
		if next == null or next.disabled:
			break
		_click(view, game, "MarketNext")
		await _frames()
		_fits(view, game)
	_check(visited.size() == 15, "All fifteen offers are reachable by pages.")
	_click(view, game, "MarketCategory_Armor")
	await _frames()
	_fits(view, game)
	_click(view, game, "MarketSelect_iron_buckler")
	await _frames()
	var economy: Variant = game.get("economy_engine")
	var inventory: Variant = game.get("inventory_engine")
	_check(economy.wallet() == 500, "Inspecting an item does not charge the wallet.")
	view.size = Vector2i(390, 740) if size.x > 400 else Vector2i(1280, 720)
	await _frames()
	_fits(view, game)
	_check(_lookup(game, "MarketBuy_iron_buckler") != null, "Selection survives a portrait/PC resize.")
	_click(view, game, "MarketBuy_iron_buckler")
	await _frames()
	_fits(view, game)
	_check(economy.wallet() == 464 and inventory.backpack_count("iron_buckler") == 1, "One purchase, with the existing Friends and Family price.")
	_check(_lookup(game, "MarketBuy_iron_buckler") != null, "Smithy purchase retains the selected item.")
	_click(view, game, "MarketBack")
	await _frames()
	_click(view, game, "MarketSell")
	await _frames()
	_fits(view, game)
	for attempt in range(15):
		if _lookup(game, "MarketSelect_iron_buckler") != null:
			break
		var more := _lookup(game, "MarketNext") as Button
		if not is_instance_valid(more) or more.disabled:
			break
		_click(view, game, "MarketNext")
		await _frames()
	_click(view, game, "MarketSelect_iron_buckler")
	await _frames()
	_click(view, game, "MarketSell_iron_buckler")
	await _frames()
	_fits(view, game)
	_check(economy.wallet() == 486 and inventory.backpack_count("iron_buckler") == 0, "Existing resale price applies and one item is removed.")
	view.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for size in [Vector2i(1280, 720), Vector2i(360, 740), Vector2i(740, 360), Vector2i(818, 320), Vector2i(320, 568), Vector2i(420, 380)]:
		await _test(size)
	if failures == 0:
		print("MARKET CATALOG PASS: PC, portrait and short landscape, all stock, pointer input, resize, purchase and resale.")
	quit(0 if failures == 0 else 1)
