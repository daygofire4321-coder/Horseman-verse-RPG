extends SceneTree
const Game = preload("res://scenes/prototype_story_v28.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Content = preload("res://scripts/core/content_store.gd")
const Adventure = preload("res://scripts/core/field_adventure.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _assert(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _press(game: Node, id: String) -> void:
	var b := _button(game, id)
	_assert(b != null and not b.disabled, id + " is available.")
	if b != null and not b.disabled:
		b.pressed.emit()


func _state(game: Node) -> Dictionary:
	return game.call("_adventure_read")


func _actions(game: Node) -> int:
	return int(game.get("interlude_engine").state["actions_left"])


func _gold(game: Node) -> int:
	return int(game.get("save_data")["campaigns"]["love_beyond"]["economy"]["gold"])


func _fixture(part: int = 16) -> Dictionary:
	var save := Save.new_save()
	save["settings"]["difficulty"] = "story"
	save["campaigns"]["love_beyond"] = {
		"opening_parts_completed":part, "arc1_continuation_checkpoint":"17/01",
		"economy":{"gold":100}, "party":{"active":["asmodeus","haniel","alric"]},
		"inventory":{"starter_granted":true, "backpack":{}, "slots":{"haniel":["herbal_poultice","",""]}},
		"progression":{"haniel":{"level":4,"hp":88,"max_hp":124,"xp":0}},
	}
	return save


func _data() -> void:
	var data := Content.read_dictionary("res://data/exploration/love_beyond.json")
	var ids := {}
	var enough: Array = []
	var followups := {}
	for follow in data["followups"]:
		followups[follow["id"]] = follow
	for region in ["forest","cliffside","homestead"]:
		_assert(data[region].size() == 10, region + " contains 10 base events.")
		for entry in data[region]:
			_assert(not ids.has(entry["id"]), "Unique adventure: " + str(entry["id"]))
			ids[entry["id"]] = true
			_validate_choices(entry, followups)
			if entry.has("rarity"):
				enough.append(entry)
			_assert(not str(entry["intro"]).is_empty(), "Every encounter has an introduction.")
	for entry in followups.values():
		_validate_choices(entry, followups)
	_assert(ids.size() == 30 and enough.size() == 24 and followups.size() == 3, "30 unique events plus three follow-ups.")
	var rng := RandomNumberGenerator.new()
	rng.seed = 567812
	var tallies := {"common":0,"uncommon":0,"rare":0}
	var seen := {}
	for i in range(6000):
		var chosen := Adventure.choose(enough, rng)
		tallies[chosen["rarity"]] += 1
		seen[chosen["id"]] = true
	_assert(seen.size() == 24, "Every new card can be discovered.")
	_assert(absi(int(tallies["common"]) - 3600) < 160 and absi(int(tallies["rare"]) - 600) < 100,
		"Weighted distribution stays close to 60/30/10.")
	_assert(Adventure.choose([], rng).is_empty() and Adventure.choose([enough.back()], rng) == enough.back(),
		"Empty pools and exhausted tiers reweight safely.")
	print("ADVENTURE ODDS ", tallies)


func _validate_choices(entry: Dictionary, followups: Dictionary) -> void:
	var seen := {}
	for choice in entry["choices"]:
		_assert(not seen.has(choice["id"]) and not str(choice["result"]).is_empty(), "Each choice is unique and has an outcome.")
		seen[choice["id"]] = true
		if choice.has("followup"):
			_assert(followups.has(choice["followup"]), "All follow-up IDs resolve.")
		if choice.has("battle"):
			var spec: Dictionary = choice["battle"]
			_assert(spec["waves"].size() >= 1 and spec["waves"].size() <= 3, "Each mini-battle has one to three waves.")
			for wave in spec["waves"]:
				for id in wave:
					_assert(not Content.load_character(id).is_empty(), "Existing enemy: " + id)


func _show(game: Node, key: String) -> void:
	game.call("_open_field_routes", "explore")
	game.call("_show_adventure_story", int(game.get("field_visit")), key)


func _followups() -> void:
	_assert(Save.write_save(_fixture()), "Fixture saved.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_show_love_adventure")
	_press(game, "LoveForestRoad")
	game.call("_enter_forest_road", "asmodeus")
	_show(game, "traveling_musician")
	_assert(_button(game, "AdventureChoice_alric_repair") != null, "Accompanying Alric unlocks his repair choice.")
	_press(game, "AdventureBack")
	_assert(_actions(game) == 3, "Preview and back costs nothing.")
	_show(game, "traveling_musician")
	var ticket := int(game.get("field_visit"))
	_press(game, "AdventureChoice_track")
	game.call("_commit_adventure_choice", ticket, "traveling_musician", "track")
	_assert(_actions(game) == 2 and game.get("interlude_engine").state["supplies"] == 2, "Stale callback cannot duplicate payout.")
	_show(game, "final_letter")
	_press(game, "AdventureChoice_accept")
	game.call("_enter_cliffside_day", "asmodeus")
	game.call("_take_interlude_action", "rest")
	game.call("_take_interlude_action", "rest")
	game.call("_take_interlude_action", "rest")
	_assert(_actions(game) == 0, "Fixture has zero Cliffside actions.")
	_press(game, "Daily_action_explore")
	_press(game, "AdventureFollow_follow_letter")
	_press(game, "AdventureChoice_deliver")
	_assert(_actions(game) == 0 and _state(game)["followups"]["follow_letter"] == "done", "A real saved follow-up costs no second action.")
	_press(game, "Daily_action_explore")
	_press(game, "AdventureFollow_follow_musician")
	_press(game, "AdventureChoice_listen")
	game.call("_ordinary_tomorrow")
	_show(game, "missing_caravan")
	_press(game, "AdventureChoice_track")
	game.free()
	game = Game.instantiate()
	root.add_child(game)
	game.call("_enter_forest_road", "haniel")
	var before := _actions(game)
	_show(game, "follow_caravan")
	_press(game, "AdventureChoice_recover")
	_assert(_actions(game) == before and _gold(game) == 108, "Forest Road makes the caravan recovery reachable after reload.")
	_assert(_state(game)["followups"]["follow_caravan"] == "done", "Caravan has one payout across both branches.")
	var saved: Dictionary = Save.load_save()["campaigns"]["love_beyond"]
	_assert(saved["arc1_continuation_checkpoint"] == "17/01", "Travel and follow-ups leave the manuscript bookmark intact.")
	game.free()


func _play_wave(game: Node) -> void:
	for i in range(60):
		if not game.get("adventure_battling"):
			return
		var b: Variant = game.get("party_battle")
		var best := {}
		for m in b.current_moves():
			if m["kind"] == "damage" and b.move_cooldown_left(str(m["id"])) == 0 and int(m["power"]) > int(best.get("power", 0)):
				best = m
		if best.is_empty():
			break
		var targets: Array = b.targets(best["id"])
		if targets.is_empty():
			break
		game.call("_party_battle_use", best["id"], int(targets[0]))
	_assert(false, "A wave finishes in real battle turns.")


func _encampment() -> void:
	_assert(Save.write_save(_fixture()), "Combat fixture reset.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_enter_homestead", "asmodeus")
	_show(game, "bandit_encampment")
	_press(game, "AdventureChoice_attack")
	_assert(_actions(game) == 2 and game.get("adventure_battling"), "The first wave costs exactly one action.")
	var opening: Dictionary = game.get("party_battle").enemies[0]
	_assert(int(opening["level"]) == 1, "Story Encampment opens with a Lv.1 lookout wave.")
	# Consume an actual battle item on the first turn. Reopening the game
	# must keep the item gone and resume at the next actor.
	game.call("_party_battle_use_food", 0, 1)
	var persisted := JSON.stringify(_state(game)["outing"]["combat"])
	_assert(not persisted.is_empty(), "Combat snapshot stored with the item spend.")
	game.free()
	game = Game.instantiate()
	root.add_child(game)
	game.call("_enter_homestead", "asmodeus")
	_press(game, "Daily_action_explore")
	_press(game, "AdventureResume")
	_assert(JSON.parse_string(JSON.stringify(Adventure.capture(game.get("party_battle")))) == JSON.parse_string(persisted), "Actual scene restart restores the same battle turn, items and HP.")
	var inventory: Dictionary = Save.load_save()["campaigns"]["love_beyond"]["inventory"]
	_assert(inventory["slots"]["haniel"][0] == "", "The used poultice is still gone on disk.")
	_play_wave(game)
	_assert(_state(game)["outing"]["phase"] == "between" and _gold(game) == 100, "No gold cache after wave one.")
	_press(game, "AdventurePause")
	_press(game, "Daily_action_explore")
	_press(game, "AdventureResume")
	_press(game, "AdventureNextWave")
	_assert(_actions(game) == 2, "No extra daily action for wave two.")
	var alley: Dictionary = game.get("party_battle").enemies[0]
	_assert(int(alley["level"]) == 2, "Story Encampment's second wave retains the area's Lv.2 curve.")
	_play_wave(game)
	_press(game, "AdventureNextWave")
	var finale: Dictionary = game.get("party_battle").enemies[0]
	_assert(int(finale["level"]) == 3, "Story Encampment's finale climbs one level without raising its reward.")
	_play_wave(game)
	_assert(_gold(game) == 112 and _state(game).get("outing", {}).is_empty(), "Single final cache after all three waves.")
	_assert(game.call("_field_outcomes")["bandit_encampment"] == "attack", "Cleared camp resolves once.")
	game.call("_finish_outlaw_encounter", false)
	_assert(_gold(game) == 112, "Repeated cleanup cannot grant the cache again.")
	game.free()


func _limits() -> void:
	_assert(Save.write_save(_fixture(6)), "Lock and rollback fixture.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_enter_forest_road", "asmodeus")
	_show(game, "final_letter")
	var alric_or_angel := _button(game, "AdventureChoice_heal")
	_assert(alric_or_angel != null, "Unlocked active Haniel can attempt angelic aid.")
	_press(game, "AdventureBack")
	game.get("save_data")["campaigns"]["love_beyond"]["party"]["active"] = ["asmodeus","alric",""]
	_show(game, "final_letter")
	_assert(_button(game, "AdventureChoice_heal") == null and _button(game, "AdventureChoice_accept") != null,
		"A locked or absent healer never blocks the default choice.")
	DirAccess.remove_absolute(Save.BACKUP_PATH)
	_assert(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Block save replacement without destroying the current save.")
	_press(game, "AdventureChoice_accept")
	_assert(_actions(game) == 3 and not _state(game).get("followups", {}).has("follow_letter"),
		"Failure rolls back progress and cost.")
	_assert(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Unblock saving.")
	game.free()


func _retreat_and_repeat() -> void:
	_assert(Save.write_save(_fixture()), "Retreat fixture resets.")
	var game := Game.instantiate()
	root.add_child(game)
	game.call("_enter_homestead", "asmodeus")
	_show(game, "bandit_encampment")
	_press(game, "AdventureChoice_attack")
	_play_wave(game)
	_press(game, "AdventureWithdraw")
	_assert(_gold(game) == 100 and _state(game).get("outing", {}).is_empty(), "Between-wave withdrawal pays no cache.")
	_assert(int(Save.load_save()["campaigns"]["love_beyond"]["progression"]["haniel"]["xp"]) == 0,
		"Between-wave withdrawal pays no partial EXP.")
	_assert(not game.call("_eligible_adventures").any(func(e): return e["id"] == "bandit_encampment"),
		"Retreated encounter cannot be immediately replayed.")
	game.call("_ordinary_tomorrow")
	_assert(game.call("_eligible_adventures").any(func(e): return e["id"] == "bandit_encampment"),
		"An incomplete outing becomes eligible the next day.")
	_show(game, "fishing_spot")
	_press(game, "AdventureChoice_greens")
	game.call("_enter_homestead", "haniel")
	_assert(not game.call("_eligible_adventures").any(func(e): return e["id"] == "fishing_spot"),
		"Switching POV does not reset the daily fishing payout.")
	game.call("_enter_forest_road", "asmodeus")
	game.get("interlude_engine").state["supplies"] = 1
	_show(game, "buried_shrine")
	_press(game, "AdventureChoice_offer")
	_assert(int(_state(game)["ward"]) == 25, "Shrine offering saves the temporary ward.")
	_show(game, "roadside_ambush")
	_press(game, "AdventureChoice_fight")
	_assert(not _state(game).has("ward") and int(game.get("party_battle").allies[0]["ward"]) == 25,
		"The next real field battle consumes and applies the ward once.")
	var snapshot := JSON.stringify(_state(game)["outing"]["combat"])
	DirAccess.remove_absolute(Save.BACKUP_PATH)
	_assert(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Block the turn's save transaction.")
	var fight: Variant = game.get("party_battle")
	var actor := str(fight.current_actor()["id"])
	game.call("_party_battle_use", "attack", 0)
	_assert(actor == str(fight.current_actor()["id"]) and JSON.stringify(_state(game)["outing"]["combat"]) == snapshot,
		"Failed battle save restores the turn and HP.")
	_assert(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Unblock the save.")
	game.call("_retreat_outlaw")
	game.free()


func _compact() -> void:
	for size in [Vector2i(1280,720), Vector2i(420,780), Vector2i(740,420)]:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var game := Game.instantiate()
		viewport.add_child(game)
		game.set("save_data", _fixture())
		game.set("party_disable_disk_writes", true)
		game.call("_enter_homestead", "haniel")
		_show(game, "bandit_encampment")
		await process_frame
		await process_frame
		var b := _button(game, "AdventureChoice_attack")
		_assert(b != null, "The choice is visible in each viewport.")
		if b != null:
			var rect := b.get_global_rect()
			_assert(rect.position.x >= 0 and rect.end.x <= size.x and rect.size.y >= 48, "Choice is readable and unclipped at %s." % size)
			var point := rect.get_center()
			for down in [true,false]:
				var event := InputEventMouseButton.new()
				event.position = point
				event.global_position = point
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = down
				viewport.push_input(event, true)
			_assert(game.get("adventure_battling"), "Real pointer opens an optional battle at %s." % size)
		viewport.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	_data()
	_followups()
	_encampment()
	_limits()
	_retreat_and_repeat()
	await _compact()
	if failures == 0:
		print("ADVENTURE EXPANSION PASS: 30 events, odds, routes, follow-ups, saves, waves and desktop/compact pointers.")
	quit(int(failures != 0))
