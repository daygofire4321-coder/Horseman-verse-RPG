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
	_check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled, "Clickable shop control")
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

func _fits(view: SubViewport, game: Node) -> void:
	var shop := _node(game, "MarketCatalogView")
	_check(shop != null, "Shop exists")
	if shop == null:
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1)
	for child in shop.find_children("*", "Button", true, false):
		if child.is_visible_in_tree():
			_check(bounds.encloses(child.get_global_rect()), "%s fits %s" % [child.name, view.size])

func _test(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {"opening_parts_completed": 6,
		"economy": {"gold": 40}, "party": {"active": ["asmodeus", "haniel", "alric"]},
		"inventory": {"starter_granted": true, "backpack": {"wyvern_scale_charm": 1}, "slots": {"asmodeus": ["leather_bracers"]}}}}
	game.set("save_data", fixture)
	game.set("selected_campaign", "love_beyond")
	game.call("_show_love_adventure")
	await _frames()
	# Existing entry is preserved; all subsequent controls are real pointer clicks.
	(_node(game, "LoveMarket") as Button).pressed.emit()
	await _frames()
	_fits(view, game)
	_click(view, _node(game, "MarketMerchant_herbalist") as Button)
	await _frames()
	_fits(view, game)
	var shop := _node(game, "MarketCatalogView")
	_check(shop != null and shop.get("model").items.size() == 3, "Three weak medicines in stock")
	_check((game.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (40), "Shop shows updated wallet")
	var economy: Variant = game.get("economy_engine")
	var inv: Variant = game.get("inventory_engine")
	_check(economy.offer_price("herbalist", "weak_herbal_tonic") == 5 and economy.offer_price("herbalist", "field_dressing") == 8 and economy.offer_price("herbalist", "mild_herbal_salve") == 14, "Herbalist prices are fair and Alric discount doesn't apply")
	_click(view, _node(game, "MarketSelect_weak_herbal_tonic") as Button)
	await _frames()
	_click(view, _node(game, "MarketBuy_weak_herbal_tonic") as Button)
	await _frames()
	_fits(view, game)
	_check(economy.wallet() == 35 and inv.backpack_count("weak_herbal_tonic") == 1, "Weak medicine purchase saves exactly one copy and costs 5 G")
	_check((game.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (35), "Shop shows updated wallet")
	_check(inv.equip("haniel", 0, "weak_herbal_tonic", ["haniel"]), "Medicine equips via existing supply slot")
	var healed: Dictionary = inv.consume("haniel", 0, 50, 100, ["haniel"])
	_check(healed.get("hp", 0) == 58 and inv.slots_for("haniel")[0] == "", "Medicine restores 8 HP and is consumed")
	inv.write_to(game.get("save_data"))
	_click(view, _node(game, "MarketBack") as Button)
	await _frames()
	_click(view, _node(game, "MarketSell") as Button)
	await _frames()
	_fits(view, game)
	_check(_node(game, "MarketSelect_leather_bracers") == null, "Equipped gear cannot be sold")
	_click(view, _node(game, "MarketSelect_wyvern_scale_charm") as Button)
	await _frames()
	_click(view, _node(game, "MarketSell_wyvern_scale_charm") as Button)
	await _frames()
	_fits(view, game)
	_check(economy.wallet() == 77 and inv.backpack_count("wyvern_scale_charm") == 0, "General Store pays 42 G for existing loot and removes one copy")
	_click(view, _node(game, "MarketBack") as Button)
	await _frames()
	_check(_node(game, "TownGuardStation") != null, "Back returns to town")
	view.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for shape in [Vector2i(1280, 720), Vector2i(360, 740), Vector2i(740, 360), Vector2i(420, 380)]:
		await _test(shape)
	if failures == 0:
		print("CLIFFSIDE SHOPS PASS: weak medicine price, purchase, heal, loot resale, equipped gear protected, phone controls.")
	quit(0 if failures == 0 else 1)
