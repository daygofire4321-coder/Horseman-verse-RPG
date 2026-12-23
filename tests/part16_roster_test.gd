extends SceneTree
## Isolate XDG_DATA_HOME and set PALEVERSE_ISOLATED_TEST=1.
const Game = preload("res://scenes/prototype_story_v26.tscn")
const Playtest = preload("res://scenes/prototype_story_v29.tscn")
const Training = preload("res://scripts/core/training_engine.gd")
const Save = preload("res://scripts/core/save_store.gd")
const Party = preload("res://scripts/core/party_engine.gd")
const Data = preload("res://scripts/core/content_store.gd")
const Battle = preload("res://scripts/core/party_battle_engine.gd")
const Food = preload("res://scripts/core/household_food.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, note: String) -> void:
	if not condition:
		failures.append(note)
		push_error(note)


func _new_game(part: int, bookmark: String = "") -> Node:
	var game := Game.instantiate()
	root.add_child(game)
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": part,
		"party": {"active": ["asmodeus", "haniel", ""]}}
	if not bookmark.is_empty():
		save["campaigns"]["love_beyond"]["arc1_continuation_checkpoint"] = bookmark
	game.set("save_data", save)
	return game


func _event(game: Node) -> Dictionary:
	return game.get("story_events")[game.get("event_index")]


func _allowed(game: Node, id: String) -> bool:
	game.call("_party_load")
	return game.get("party_engine").is_unlocked(id)


func _until_flag(game: Node, flag: String) -> void:
	for i in range(80):
		var beat := _event(game)
		if str(beat.get("arc_flag", "")) == flag:
			return
		if str(beat["kind"]) == "arc_interaction":
			game.call("_arc_accept_interaction", beat["arc_key"])
		else:
			game.call("_advance_event")
	_check(false, "Didn't reach the story flag " + flag)


func _exact_and_legacy() -> void:
	var game := _new_game(15)
	game.call("_arc_begin_or_resume")
	_check(not _allowed(game, "azazel") and not _allowed(game, "azrael"),
		"Starting Part 16 does not unlock either character early.")
	_until_flag(game, "azazel_roster_unlocked")
	_check("called again" in str(_event(game)["text"]), "Azazel’s unlock is attached to answering Haniel.")
	_check(_allowed(game, "azazel") and not _allowed(game, "azrael"),
		"After the call, Azazel alone is available.")
	_check(int(game.get("party_engine").sheet("azazel", game.get("save_data"))["level"]) == 4,
		"An ally unlocked midchapter receives the same level floor.")
	_until_flag(game, "azrael_roster_unlocked")
	_check("Keep growing" in str(_event(game)["text"]), "Azrael’s unlock is attached to his farewell after reconciliation.")
	_check(_allowed(game, "azrael") and _allowed(game, "azazel"), "Both become available before Part 16 completes.")
	var key := str(_event(game)["arc_key"])
	_check(game.get("party_engine").active == ["asmodeus", "haniel", ""], "The new pair doesn't auto-replace party members.")
	var persisted: Dictionary = Save.load_save()["campaigns"]["love_beyond"]["arc1_story_flags"]
	_check(persisted.get("azazel_roster_unlocked", false) and persisted.get("azrael_roster_unlocked", false),
		"Reaching the beats saves both roster flags.")
	game.free()

	game = _new_game(15, "16/enter_tower/interact")
	_check(_allowed(game, "azazel") and not _allowed(game, "azrael"),
		"A pre-update bookmark at the tower recovers only Azazel.")
	game.free()
	game = _new_game(15, key)
	_check(_allowed(game, "azazel") and _allowed(game, "azrael"),
		"A pre-update bookmark at the farewell recovers both fighters.")
	game.free()
	game = _new_game(17)
	_check(_allowed(game, "azazel") and _allowed(game, "azrael"),
		"An old completed save unlocks both without replaying chapters.")
	game.free()


func _skip_and_party() -> void:
	var game := _new_game(15)
	game.call("_arc_begin_or_resume")
	game.call("_skip_story_dialogue")
	_check(str(_event(game)["interaction"]) == "enter_tower", "Dialogue skip still stops at the tower interaction.")
	_check(_allowed(game, "azazel") and not _allowed(game, "azrael"), "Skipping the first scene unlocks only Azazel.")
	game.call("_arc_accept_interaction", _event(game)["arc_key"])
	game.call("_skip_story_dialogue")
	_check(_allowed(game, "azazel") and _allowed(game, "azrael"), "Skipping the reconciliation still records Azrael.")
	var save: Dictionary = game.get("save_data")
	var party: Variant = game.get("party_engine")
	_check(party.assign(0, "azazel") and party.assign(1, "azrael"), "Both are assignable from the actual optional roster.")
	party.write_to(save)
	Food.write(save, {"food": 8, "hunger": 30})
	game.call("_enter_interlude", "homestead_haniel")
	for id in ["azazel", "azrael"]:
		for session in range(2):
			game.call("_take_interlude_action", "train")
			var pick := game.get("frontend_body").find_child("TrainSelect_" + id, true, false) as Button
			_check(pick != null, id + " appears in the normal training picker.")
			if pick == null:
				game.free()
				return
			pick.pressed.emit()
			var confirm := game.get("frontend_body").find_child("TrainConfirm", true, false) as Button
			_check(confirm != null and not confirm.disabled, id + " can fill a technique bar with food.")
			if confirm == null:
				game.free()
				return
			confirm.pressed.emit()
	_check(int(Food.read(save)["food"]) == 0, "Four sessions pay the ordinary food cost.")
	game.call("_party_battle_start", "forest_clearing")
	var battle: Variant = game.get("party_battle")
	_check(battle.allies.size() == 2, "Practice starts with exactly the assigned allies.")
	var seen := {}
	for member in battle.allies:
		var known: Array[String] = []
		for move in member["moves"]:
			known.append(str(move.get("id", "")))
		seen[member["id"]] = known
	_check(seen.get("azazel", []).has("crimson_seal") and seen.get("azrael", []).has("gravity_well"),
		"Both newly trained techniques are available in optional combat.")
	game.free()


func _trained_support() -> void:
	var game := _new_game(17)
	var save: Dictionary = game.get("save_data")
	var love: Dictionary = save["campaigns"]["love_beyond"]
	love["training"] = {
		"azazel": {"learned": ["open_the_line", "scapegoats_cover"], "points": 0},
		"azrael": {"learned": ["grace_for_the_wounded", "merciful_restraint"], "points": 0},
	}
	game.call("_party_load")
	var roster: Variant = game.get("party_engine")
	var sheets := {"azazel": roster.sheet("azazel", save), "azrael": roster.sheet("azrael", save)}
	sheets["azazel"]["hp"] = 40
	var battle := Battle.new()
	battle.setup(["azrael", "azazel"], [], sheets, ["bandit_heavy"], {"trained_tactics": true})
	var hit := battle.use_move("open_the_line", 0)
	_check(hit["ok"] and int(battle.enemies[0]["exposed"]) == 9, "Azazel's tactical feint creates a meaningful follow-up.")
	var next := battle.use_move("grace_for_the_wounded", 1)
	_check(next["ok"] and int(battle.allies[1]["hp"]) == 58,
		"Azrael's angelic recovery actually heals an ally for 18, with no Haniel-specific bonus.")
	_check(int(battle.enemies[0]["exposed"]) == 9, "A healing turn does not consume the opening.")
	var before := int(battle.enemies[0]["hp"])
	battle.use_move("crimson_flame", 0)
	_check(before - int(battle.enemies[0]["hp"]) == 30 and int(battle.enemies[0]["exposed"]) == 0,
		"The +9 setup boosts exactly one subsequent direct hit.")
	_check(battle.move_cooldown_left("grace_for_the_wounded") == 2, "Azrael's stronger utility has a real cooldown.")
	game.free()


func _playtest_picker_and_training_gate() -> void:
	var save := Save.new_save()
	var love := {
		"opening_parts_completed": 15,
		"arc1_story_flags": {},
		"party": {"active": ["asmodeus", "haniel", ""], "unlocked": ["azazel", "azrael", "clover"]},
	}
	save["campaigns"]["love_beyond"] = love
	Food.write(save, {"food": 8, "hunger": 30})
	var game := Playtest.instantiate()
	root.add_child(game)
	game.set("save_data", save)
	game.call("_show_love_campaign")
	game.call("_enter_interlude", "homestead_haniel")
	var body := game.get("frontend_body") as Control
	var train := body.find_child("Daily_action_train", true, false) as Button
	_check(train != null and not train.disabled, "Train opens from the published playtest's daily routine.")
	if train != null:
		train.pressed.emit()
	for id in ["asmodeus", "haniel", "alric", "joren"]:
		_check(body.find_child("TrainSelect_" + id, true, false) != null,
			id + " is available, even if not in the active party.")
	for id in ["azazel", "azrael", "clover"]:
		_check(body.find_child("TrainSelect_" + id, true, false) == null,
			id + " is not shown merely because a stale roster cache names them.")
		game.call("_train_character", id)
	_check(not love.has("training") and int(Food.read(save)["food"]) == 8,
		"Locked and cross-campaign characters gain nothing and consume no food.")

	var rules := Data.read_dictionary("res://data/training/love_beyond.json")
	var trainer := Training.new()
	trainer.begin(rules, save)
	for id in ["azazel", "azrael"]:
		_check(not trainer.can_train(id, 15) and not trainer.session(id, 15).get("ok", false),
			"The training engine itself denies " + id + " even though the first move's part requirement is met.")
	_check(trainer.state.is_empty(), "Denied training creates no progress entries.")

	love["arc1_story_flags"]["azazel_roster_unlocked"] = true
	game.call("_open_training_menu")
	_check(body.find_child("TrainSelect_azazel", true, false) != null
		and body.find_child("TrainSelect_azrael", true, false) == null,
		"Only Azazel is trainable after the first recruitment beat.")
	var picker := body.find_child("TrainSelect_azazel", true, false) as Button
	if picker != null:
		picker.pressed.emit()
	var confirm := body.find_child("TrainConfirm", true, false) as Button
	var token := int(game.get("training_menu_version"))
	_check(confirm != null and not confirm.disabled, "An unlocked reserve can start a session.")
	if confirm != null:
		game.call("_open_campaign", "blades")
		game.call("_train_character", "azazel", token)
		_check(not love.has("training") and int(Food.read(save)["food"]) == 8,
			"A stale Love Beyond training confirmation is rejected while playing Blades.")
		game.call("_close_blades_opening")
	game.call("_show_love_campaign")
	game.call("_enter_interlude", "homestead_haniel")
	game.call("_open_training_menu")
	picker = body.find_child("TrainSelect_azazel", true, false) as Button
	if picker != null:
		picker.pressed.emit()
	confirm = body.find_child("TrainConfirm", true, false) as Button
	if confirm != null:
		confirm.pressed.emit()
	_check(int(love.get("training", {}).get("azazel", {}).get("points", 0)) == 10
		and int(Food.read(save)["food"]) == 6, "A legitimate session spends exactly two food.")

	love["arc1_story_flags"].clear()
	love["opening_parts_completed"] = 16
	game.call("_open_training_menu")
	_check(body.find_child("TrainSelect_azazel", true, false) != null
		and body.find_child("TrainSelect_azrael", true, false) != null,
		"Legacy saves that completed Part 16 retain both recruited fighters.")
	trainer.begin(rules, save)
	_check(trainer.can_train("azazel", 16) and trainer.can_train("azrael", 16),
		"The training engine honors the same legacy completion fallback.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Use an isolated XDG_DATA_HOME and PALEVERSE_ISOLATED_TEST=1.")
		quit(2)
		return
	_exact_and_legacy()
	_skip_and_party()
	_trained_support()
	_playtest_picker_and_training_gate()
	print("Part 16 roster unlock tests: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
