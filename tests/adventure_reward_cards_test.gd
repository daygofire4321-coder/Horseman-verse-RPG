extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Food := preload("res://scripts/core/household_food.gd")

var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed += 1


func _node(game: Node, id: String) -> Node:
	return game.get("frontend_body").find_child(id, true, false)


func _label(game: Node, id: String) -> String:
	var item := _node(game, id) as Label
	return item.text if item != null else ""


func _button(game: Node, id: String) -> void:
	var btn := _node(game, id) as Button
	_check(btn != null and not btn.disabled, id + " is available.")
	if btn != null and not btn.disabled:
		btn.pressed.emit()


func _fixture() -> Dictionary:
	var save := Save.new_save()
	save["settings"]["difficulty"] = "story"
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 16, "economy": {"gold": 100},
		"party": {"active": ["asmodeus", "haniel", "alric"]}, "progression": {}}
	for id in ["asmodeus", "haniel", "alric"]:
		save["campaigns"]["love_beyond"]["progression"][id] = {"level": 4, "xp": 119, "hp": 124, "max_hp": 124}
	return save


func _game(view: SubViewport, region: String = "homestead") -> Node:
	var game := Game.instantiate()
	view.add_child(game)
	if region == "homestead":
		game.call("_enter_homestead", "asmodeus")
	else:
		game.call("_enter_forest_road", "asmodeus")
	return game


func _show(game: Node, key: String) -> void:
	_button(game, "Daily_action_explore")
	game.call("_show_adventure_story", int(game.get("field_visit")), key)


func _play_wave(game: Node) -> void:
	for _turn in range(45):
		if not game.get("adventure_battling"):
			return
		var fight: RefCounted = game.get("party_battle")
		var best: Dictionary = {}
		for move: Dictionary in fight.current_moves():
			if move["kind"] == "damage" and int(move["power"]) > int(best.get("power", 0)) and fight.move_cooldown_left(move["id"]) == 0:
				best = move
		if best.is_empty():
			break
		var targets: Array = fight.targets(best["id"])
		if targets.is_empty():
			break
		game.call("_party_battle_use", best["id"], int(targets[0]))
	_check(false, "Expected a complete wave through actual combat turns.")


func _encampment(view: SubViewport) -> void:
	_check(Save.write_save(_fixture()), "Save the starting party.")
	var game := _game(view)
	_show(game, "bandit_encampment")
	_button(game, "AdventureChoice_attack")
	_check("Wave 1 of 3" in _label(game, "CombatContext"), "Combat panel shows first wave of total.")
	_play_wave(game)
	_check(_node(game, "AdventureWaveProgress") != null and "Rewards pending" in _label(game, "AdventureRewardsPending"),
		"Intermission explains rewards are pending.")
	_check(_node(game, "AdventureRewardCard") == null and int(Save.load_save()["campaigns"]["love_beyond"]["economy"]["gold"]) == 100,
		"No receipt or gold before the final wave.")
	game.free()
	game = _game(view)
	_button(game, "Daily_action_explore")
	_button(game, "AdventureResume")
	_check(_node(game, "AdventureWaveProgress") != null and _node(game, "AdventureRewardCard") == null,
		"Reload shows wave progress, not a payout.")
	_button(game, "AdventureNextWave")
	_check("Wave 2 of 3" in _label(game, "CombatContext"), "Combat shows second wave after resume.")
	_play_wave(game)
	_button(game, "AdventureNextWave")
	_check("Wave 3 of 3" in _label(game, "CombatContext"), "Combat shows final wave.")
	_play_wave(game)
	var receipt := _node(game, "AdventureRewardCard") as Control
	_check(receipt != null and "Encampment" in _label(game, "AdventureRewardTitle"), "Winning builds the visible named receipt.")
	_check("+12 Gold" in _label(game, "AdventureRewardResources"), "Actual cache is itemized.")
	var old_label := _label(game, "AdventureRewardXP_haniel")
	var hero_label := _label(game, "AdventureRewardXP_asmodeus")
	_check("EXP" in hero_label and "Level up: 4 → 5" in hero_label and "EXP" in old_label and "Level up: 4 → 5" in old_label,
		"Party XP is broken out by actual participant and includes level-ups.")
	await process_frame
	await process_frame
	if receipt != null:
		_check(receipt.mouse_filter == Control.MOUSE_FILTER_IGNORE and receipt.size.x <= float(view.size.x),
			"Receipt fits compact viewport and does not block actions.")
	var snapshot := Save.load_save()
	_check(int(snapshot["campaigns"]["love_beyond"]["economy"]["gold"]) == 112,
		"Receipt reflects exactly the committed gold.")
	game.free()
	game = _game(view)
	_check(_node(game, "AdventureRewardCard") == null and Save.load_save() == snapshot,
		"Reopening the routine does not replay, save, or duplicate the payout.")
	game.free()


func _noncombat(view: SubViewport) -> void:
	_check(Save.write_save(_fixture()), "Fresh fixture for the original and discovered field events.")
	var game := _game(view, "forest")
	_button(game, "Daily_action_explore")
	_check(_node(game, "AdventureDiscovery") != null and _node(game, "FieldStory_roadside_ambush") == null,
		"A rarity-tagged battle never appears as a legacy choice that could skip its combat.")
	var ticket := int(game.get("field_visit"))
	game.call("_finish_field_story", ticket, "roadside_ambush", "fight")
	_check(int(game.get("field_visit")) == ticket and _node(game, "AdventureRewardCard") == null,
		"A stale legacy callback cannot bypass an actual discovery.")
	_button(game, "FieldStory_quiet_demon")
	_button(game, "FieldChoice_water")
	_check("+1 Supplies" in _label(game, "AdventureRewardResources"), "The original named events also get receipts.")
	_show(game, "abandoned_supplies")
	DirAccess.remove_absolute(Save.BACKUP_PATH)
	_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Inject a write failure without touching the current save.")
	var before := Save.load_save()
	_button(game, "AdventureChoice_inspect")
	_check(_node(game, "AdventureRewardCard") == null and Save.load_save() == before, "Failed write never displays an uncommitted receipt.")
	_check("Could not save" in str(game.get("last_activity_text")), "A failed write leaves a clear result.")
	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Restore save writing.")
	_show(game, "abandoned_supplies")
	_button(game, "AdventureChoice_inspect")
	_check("+3 Supplies" in _label(game, "AdventureRewardResources"), "A successful retry shows actual resource gain.")
	game.free()


func _food_cap(view: SubViewport) -> void:
	var save := _fixture()
	Food.write(save, {"food": 998, "hunger": 40})
	_check(Save.write_save(save), "Set a full pantry for the herder event.")
	var game := _game(view)
	var before := int(Food.read(game.get("save_data"))["food"])
	_show(game, "boar_herder")
	_button(game, "AdventureChoice_fight")
	_play_wave(game)
	var after := int(Food.read(game.get("save_data"))["food"])
	var shown := _label(game, "AdventureRewardResources")
	_check(("Pantry full" in shown if after == before else ("+%d Food" % (after - before)) in shown),
		"The result reports only food that actually fit in the pantry.")
	game.free()


func _failed_final_commit(view: SubViewport) -> void:
	_check(Save.write_save(_fixture()), "Fixture saved before a finishing move.")
	var game := _game(view, "forest")
	_show(game, "roadside_ambush")
	_button(game, "AdventureChoice_fight")
	var battle: RefCounted = game.get("party_battle")
	if battle == null:
		_check(false, "Ambush battle opened.")
		game.free()
		return
	battle.enemies[0]["hp"] = 1
	battle.enemies[1]["hp"] = 0
	DirAccess.remove_absolute(Save.BACKUP_PATH)
	_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Block the final payout save.")
	var before := Save.load_save()
	var move := str(battle.current_moves()[0]["id"])
	game.call("_party_battle_use", move, 0)
	_check(_node(game, "AdventureRewardCard") == null and Save.load_save() == before,
		"A failed final save neither shows a false victory receipt nor writes a payout.")
	_check(not battle.finished and int(battle.enemies[0]["hp"]) == 1,
		"Failed finishing move leaves the correct combat retry.")
	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Allow finishing move again.")
	game.call("_party_battle_use", move, 0)
	_check("+6 Gold" in _label(game, "AdventureRewardResources") and int(Save.load_save()["campaigns"]["love_beyond"]["economy"]["gold"]) == 106,
		"Retry commits exactly one victory payout and receipt.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		push_error("Use a fresh XDG_DATA_HOME and set PALEVERSE_ISOLATED_TEST=1.")
		quit(1)
		return
	for size in [Vector2i(1280, 720), Vector2i(420, 380)]:
		var view := SubViewport.new()
		view.size = size
		root.add_child(view)
		await _encampment(view)
		_noncombat(view)
		_food_cap(view)
		_failed_final_commit(view)
		view.free()
		await process_frame
	if failed == 0:
		print("Adventure Reward Cards: PASS (wave count, final per-player receipt, reload, rollback, pantry capacity, compact layout).")
	quit(0 if failed == 0 else 1)
