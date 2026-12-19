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


func _write_raw(content: String) -> void:
	var file := FileAccess.open(Save.SAVE_PATH, FileAccess.WRITE)
	_check(file != null, "QA can seed the isolated save.")
	if file != null:
		file.store_string(content)
		file.close()


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _press(game: Node, id: String) -> void:
	var button := _button(game, id)
	_check(button != null and not button.disabled, id + " is enabled.")
	if button != null and not button.disabled:
		button.pressed.emit()


func _test_protected_files() -> void:
	var future := '{"version":2,"campaigns":{"love_beyond":{"opening_parts_completed":17}}}'
	_write_raw(future)
	var game := Game.instantiate()
	root.add_child(game)
	var notice := game.get_node_or_null("SaveProtectionNotice") as AcceptDialog
	_check(notice != null and notice.dialog_text.contains("not be saved"), "Future saves warn the player at startup.")
	game.call("_show_challenge_settings")
	_press(game, "ChallengeMode_hard")
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH) == future, "Changing difficulty cannot overwrite a future save.")
	game.free()

	var malformed := '{"version":1,"campaigns":{"love_beyond":'
	_write_raw(malformed)
	_check(not Save.write_save(Save.new_save())
		and FileAccess.get_file_as_string(Save.SAVE_PATH) == malformed, "Unreadable save bytes are also protected.")
	_check(DirAccess.remove_absolute(Save.SAVE_PATH) == OK, "Remove the synthetic fixture before testing normal saves.")


func _test_market_failures() -> void:
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {
		"opening_parts_completed": 9,
		"economy": {"gold": 100},
		"inventory": {"starter_granted": true, "backpack": {"herbal_poultice": 1, "travel_rations": 1}, "slots": {}},
		"progression": {"haniel": {"hp": 50, "max_hp": 124, "level": 4, "xp": 0}},
	}
	_check(Save.write_save(save), "First save writes normally.")
	var original := FileAccess.get_file_as_string(Save.SAVE_PATH)
	_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Block safe replacement while leaving the current save readable.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_open_market")
	_press(game, "MarketMerchant_alric_smithy")
	_press(game, "MarketBuy_iron_shortsword")
	_check(str(game.get("market_message")).begins_with("Could not save"), "A failed purchase shows an error, not a receipt.")
	var economy: Variant = game.get("economy_engine")
	var inventory: Variant = game.get("inventory_engine")
	_check(economy.wallet() == 100 and inventory.backpack_count("iron_shortsword") == 0, "A failed purchase restores gold and inventory.")

	game.call("_open_market")
	_press(game, "MarketSell")
	_press(game, "MarketSell_travel_rations")
	_check(str(game.get("market_message")).begins_with("Could not save") and economy.wallet() == 100
		and inventory.backpack_count("travel_rations") == 1, "A failed sale does not remove an item or pay out gold.")
	_press(game, "HouseholdBuyRations")
	_check(str(game.get("market_message")).begins_with("Could not save") and economy.wallet() == 100
		and Food.read(game.get("save_data"))["food"] == Food.START_FOOD, "A failed pantry purchase changes neither food nor gold.")
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH) == original, "Failed transactions leave the real save byte-for-byte unchanged.")

	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Unblock saving.")
	_press(game, "MarketMerchant_alric_smithy")
	_press(game, "MarketBuy_iron_shortsword")
	var reloaded := Save.load_save()
	_check(int(reloaded["campaigns"]["love_beyond"]["economy"]["gold"]) == 52
		and int(reloaded["campaigns"]["love_beyond"]["inventory"]["backpack"]["iron_shortsword"]) == 1,
		"Retry after a failure buys exactly one sword and commits both changes.")
	_check(FileAccess.get_file_as_string(Save.BACKUP_PATH) == original, "The previous valid save remains available as a backup.")
	game.call("_open_inventory", "haniel")
	_press(game, "InventorySlot_0")
	_press(game, "InventoryEquip_herbal_poultice")
	_press(game, "InventorySlot_0")
	var use := _button(game, "InventoryConsume")
	_check(use != null and use.text.begins_with("USE NOW"), "A poultice says Use Now, not Eat Now.")
	_press(game, "InventoryConsume")
	var saved := Save.load_save()
	_check(int(saved["campaigns"]["love_beyond"]["progression"]["haniel"]["hp"]) == 78, "The poultice still heals 28 HP.")
	game.free()

	_check(DirAccess.remove_absolute(Save.SAVE_PATH) == OK, "Simulate a missing primary after interrupted replacement.")
	var recovered := Save.load_save()
	_check(int(recovered["campaigns"]["love_beyond"]["opening_parts_completed"]) == 9,
		"An interrupted replacement can reload the prior valid backup.")


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use a disposable XDG_DATA_HOME for save protection tests.")
		quit(1)
		return
	_test_protected_files()
	_test_market_failures()
	if failures.is_empty():
		print("SAVE PROTECTION PASS: blocked saves, market rollback, retry, backup recovery and poultice.")
	quit(0 if failures.is_empty() else 1)
