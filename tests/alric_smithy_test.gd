extends SceneTree
## Run with a disposable XDG_DATA_HOME and PALEVERSE_ISOLATED_TEST=1.
const Game = preload("res://scenes/prototype_story_v26.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Food = preload("res://scripts/core/household_food.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures.append(reason)
		push_error(reason)


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _press(game: Node, id: String) -> void:
	var button := _button(game, id)
	_check(button != null and not button.disabled, id + " is visible and enabled.")
	if button != null and not button.disabled:
		button.pressed.emit()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use a disposable XDG_DATA_HOME for the smithy tests.")
		quit(1)
		return
	var game := Game.instantiate()
	root.add_child(game)
	var save := Save.new_save()
	var love := {
		"opening_parts_completed": 5,
		"economy": {"gold": 500, "outlaw_victories": 3},
		"party": {"active": ["asmodeus", "haniel", "alric"]}
	}
	save["campaigns"]["love_beyond"] = love
	game.set("save_data", save)
	game.call("_show_menu")
	_check(_button(game, "OpenCliffsideMarket") == null, "No market button before Part 6.")
	game.call("_economy_load")
	game.call("_inventory_load")
	var economy: Variant = game.get("economy_engine")
	var inventory: Variant = game.get("inventory_engine")
	_check(not economy.buy("alric_smithy", "iron_shortsword", inventory)["ok"] and economy.wallet() == 500,
		"The early chapter gate also blocks transactions directly.")

	love["opening_parts_completed"] = 6
	game.call("_enter_cliffside_day", "haniel")
	game.call("_open_market", "daily")
	_press(game, "MarketMerchant_alric_smithy")
	_check(_button(game, "MarketBuy_slingstone_pouch") == null, "Joren's upgrade is hidden before Part 9.")
	_check(economy.offer_price("alric_smithy", "iron_shortsword") == 39, "Alric's 20% discount rounds up.")
	_check(economy.offer_price("alric_smithy", "hammer_grip") == 64, "Existing Hammer Grip is now sold at the smithy.")
	_check(economy.offer_price("grocer", "travel_rations") == 15 and economy.offer_price("alric_smithy", "travel_rations") == 12,
		"The discount applies to Alric, not other vendors.")
	var day: Variant = game.get("interlude_engine")
	var actions := int(day.state["actions_left"])
	var pantry := Food.read(save)
	_press(game, "MarketBuy_iron_shortsword")
	_press(game, "MarketBuy_herbal_poultice")
	_check(economy.wallet() == 440 and inventory.backpack_count("iron_shortsword") == 1
		and inventory.backpack_count("herbal_poultice") == 1, "Both paid purchases stay in the smithy and add one item each.")
	_check(int(day.state["actions_left"]) == actions and Food.read(save) == pantry, "Shopping spends neither daily actions nor household pantry food.")
	var reloaded := Save.load_save()
	_check(int(reloaded["campaigns"]["love_beyond"]["economy"]["gold"]) == 440
		and int(reloaded["campaigns"]["love_beyond"]["inventory"]["backpack"]["iron_shortsword"]) == 1,
		"Gold and gear survive a disk reload.")

	love["opening_parts_completed"] = 17
	love["party"]["active"] = ["asmodeus", "haniel", "joren"]
	game.call("_open_market", "daily")
	_press(game, "MarketMerchant_alric_smithy")
	_check(economy.offer_price("alric_smithy", "iron_shortsword") == 48, "Benched Alric gives no discount.")
	var shop: Dictionary = economy.merchant("alric_smithy")
	var seen: Dictionary = {}
	for offer in shop.get("offers", []):
		var id := str(offer["item_id"])
		_check(not seen.has(id) and _button(game, "MarketBuy_" + id) != null, id + " has a single visible buy button.")
		var item: Dictionary = inventory.definition(id)
		_check(not item.is_empty() and economy.resale_value(id) < economy.offer_price("alric_smithy", id),
			id + " resolves to a real item worth less on resale.")
		seen[id] = true
	_check(seen.size() == 15, "All fifteen offers are visible later in the campaign.")
	_press(game, "MarketBuy_slingstone_pouch")
	_check(not inventory.equip("alric", 0, "slingstone_pouch", ["alric", "joren"]), "A character-specific weapon cannot be equipped by others.")
	_check(inventory.equip("joren", 0, "slingstone_pouch", ["joren"]) and inventory.bonuses_for("joren")["attack"] == 6,
		"Joren's pouch grants an actual attack bonus.")
	_check(inventory.equip("haniel", 0, "herbal_poultice", ["haniel"]), "A poultice uses an ordinary equipped supply slot.")
	var healed: Dictionary = inventory.consume("haniel", 0, 50, 100, ["haniel"])
	_check(healed.get("hp", 0) == 78 and inventory.slots_for("haniel")[0] == "", "The poultice heals 28 HP and is consumed once.")
	love["economy"]["gold"] = 0
	game.call("_market_buy_menu", "alric_smithy")
	var unaffordable := _button(game, "MarketBuy_iron_shortsword")
	_check(unaffordable != null and unaffordable.disabled and inventory.backpack_count("iron_shortsword") == 1,
		"Unaffordable stock is disabled without removing purchased gear.")
	_check(not economy.buy("alric_smithy", "iron_shortsword", inventory)["ok"] and economy.wallet() == 0,
		"The economy rejects unaffordable purchases at the data layer too.")
	game.free()
	if failures.is_empty():
		print("ALRIC SMITHY PASS: chapter gates, 15 offers, discount, purchase, equip, healing and reload.")
	quit(0 if failures.is_empty() else 1)
