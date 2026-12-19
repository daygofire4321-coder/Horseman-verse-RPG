extends SceneTree
const Game = preload("res://scenes/prototype_story_v27.tscn")
const Save = preload("res://scripts/core/save_store.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _named(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control


func _fits(viewport: SubViewport, control: Control, name: String) -> void:
	_check(control != null, name + " exists.")
	if control == null:
		return
	var rect := control.get_global_rect()
	_check(rect.position.x >= 0.0 and rect.end.x <= float(viewport.size.x) + 1.0,
		"%s fits the %dpx viewport: %s." % [name, viewport.size.x, rect])


func _click(viewport: SubViewport, point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		viewport.push_input(event, true)


func _frames() -> void:
	await process_frame
	await process_frame


func _test_view(size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var game := Game.instantiate()
	viewport.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16, "economy": {"gold": 200},
		"party": {"active": ["asmodeus", "haniel", "alric"]},
	}}
	game.set("save_data", fixture)
	game.call("_show_love_adventure")
	await _frames()
	_fits(viewport, _named(game, "CampaignMenuScroll"), "Adventure menu")
	_fits(viewport, _named(game, "LoveMarket"), "Market entry")

	game.call("_enter_homestead", "haniel")
	await _frames()
	_fits(viewport, _named(game, "DailyActivitiesScroll"), "Daily routine")
	_fits(viewport, _named(game, "HouseholdShareMeal"), "Meal control")
	game.call("_take_interlude_action", "explore")
	await _frames()
	_fits(viewport, _named(game, "PartyPanelScroll"), "Exploration routes")
	var field := _named(game, "FieldStory_field_edge") as Button
	_fits(viewport, field, "Encounter button")
	if field != null:
		_check(field.size.y >= 48.0, "Field interaction has a large hitbox.")
		field.pressed.emit()
	await _frames()
	_fits(viewport, _named(game, "FieldChoice_gather"), "Exploration choice")

	game.call("_open_market")
	game.call("_market_buy_menu", "alric_smithy")
	await _frames()
	_fits(viewport, _named(game, "MarketBuy_counterweight_cap"), "Smithy purchase")
	game.call("_open_inventory")
	await _frames()
	_fits(viewport, _named(game, "InventoryCharacter_azrael"), "Sixth character in inventory")
	_fits(viewport, _named(game, "InventorySlot_2"), "Inventory item slot")

	game.call("_party_battle_start", "forest_clearing")
	await _frames()
	_fits(viewport, _named(game, "CombatTab_switch"), "Battle commands")
	game.call("_party_battle_pick_target", "divine_arrow")
	await _frames()
	var target := _named(game, "CombatSpriteTarget_Enemy_1")
	_fits(viewport, target, "Sprite target")
	_fits(viewport, _named(game, "AllyBattler_2"), "Third ally in the compact battlefield")
	_fits(viewport, _named(game, "PartyTarget_Enemy_1"), "Fallback target card")
	if target != null:
		var rect := target.get_global_rect()
		_check(rect.size.x >= 68 and rect.size.y >= 68, "Compact sprite remains a large target.")
		for i in range(2):
			var other := _named(game, "AllyBattler_" + str(i))
			var third := _named(game, "AllyBattler_2")
			_check(other != null and third != null and not other.get_global_rect().intersects(third.get_global_rect()),
				"Compact allies don't overlap.")
		var engine: Variant = game.get("party_battle")
		var hp := int(engine.enemies[1]["hp"])
		_click(viewport, rect.get_center())
		_check(int(engine.enemies[1]["hp"]) < hp, "Clicking the compact sprite damages the correct enemy.")
	viewport.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	await _test_view(Vector2i(420, 780))
	await _test_view(Vector2i(740, 420))
	if failures == 0:
		print("COMPACT RPG PASS: portrait and landscape viewports, visible controls, and working compact sprite targets.")
	quit(int(failures != 0))
