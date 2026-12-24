extends SceneTree
## Isolate XDG_DATA_HOME and set PALEVERSE_ISOLATED_TEST=1.
const Start = preload("res://scenes/prototype_story_v26.tscn")
const Party = preload("res://scripts/core/party_engine.gd")
const Battle = preload("res://scripts/core/party_battle_engine.gd")
const Save = preload("res://scripts/core/save_store.gd")
const Store = preload("res://scripts/core/content_store.gd")
const Balance = preload("res://scripts/core/arc_one_balance.gd")
const Food = preload("res://scripts/core/household_food.gd")

var errors: Array[String] = []
var paths: Dictionary
var config: Dictionary


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		errors.append(note)
		push_error(note)


func _button(game: Node, node_name: String) -> Button:
	return game.get("frontend_body").find_child(node_name, true, false) as Button


func _base_save(part: int, trained: bool = false) -> Dictionary:
	var save := Save.new_save()
	var keys := {"opening_parts_completed": part, "party": {"active": ["joren", "haniel", "asmodeus"]}}
	save["campaigns"]["love_beyond"] = keys
	if trained:
		var progress := {}
		for id in paths:
			var learned: Array = []
			for technique in paths[id]:
				learned.append(str(technique["id"]))
			progress[id] = {"points": 0, "learned": learned}
		keys["training"] = progress
	Balance.apply_floor(save, part)
	return save


func _check_training_ui() -> void:
	var game := Start.instantiate()
	root.add_child(game)
	var save := _base_save(8)
	game.set("save_data", save)
	game.call("_enter_interlude", "cliffside_haniel")
	_button(game, "Daily_action_train").pressed.emit()
	_check(_button(game, "TrainSelect_joren") == null, "Joren is not available before Part Nine.")
	game.call("_record_part", 9)
	game.call("_enter_interlude", "homestead_haniel")
	Food.write(save, {"food": 6, "hunger": 30})
	for session in range(3):
		_button(game, "Daily_action_train").pressed.emit()
		var joren := _button(game, "TrainSelect_joren")
		_check(joren != null, "Joren joins the trainable roster after Part Nine.")
		if joren == null:
			game.free()
			return
		joren.pressed.emit()
		var confirm := _button(game, "TrainConfirm")
		_check(confirm != null and not confirm.disabled, "Joren can train from Haniel's routine.")
		if confirm == null:
			game.free()
			return
		confirm.pressed.emit()
	_check(int(Food.read(save)["food"]) == 0 and int(game.get("interlude_engine").state["actions_left"]) == 3,
		"Learning Quick Shot costs 6 food total and no daily actions.")
	var persisted: Dictionary = Save.load_save()["campaigns"]["love_beyond"]["training"]
	_check(persisted["joren"]["learned"].has("sling_quick_shot"), "Quick Shot survives reload as a trained move.")
	game.set("save_data", _base_save(17, true))
	game.call("_party_battle_start", "cliffside_alley")
	var battle: Variant = game.get("party_battle")
	_check(battle.trained_tactics and battle.current_actor()["id"] == "joren", "Practice uses Joren’s fast sling kit.")
	game.call("_set_combat_tab", "skills")
	_check(_button(game, "CombatAction_Skill_ricochet") != null, "Actual Skills menu includes Joren’s last learned move.")
	game.call("_party_battle_use", "ricochet", 0)
	_check(int(battle.enemies[1]["hp"]) == int(battle.enemies[1]["max_hp"]) - 7,
		"Ricochet hits the second enemy in the real practice UI.")
	game.free()


func _fixture(id: String) -> Dictionary:
	var pack := Party.new()
	var save := _base_save(17, true)
	pack.begin(save, config)
	return pack.sheet(id, save)


func _check_combat_effects() -> void:
	var b := Battle.new()
	var asmo := _fixture("asmodeus")
	var haniel := _fixture("haniel")
	var alric := _fixture("alric")
	var joren := _fixture("joren")
	_check(asmo["battle_moves"].size() == 7 and asmo["moves"].size() == 4,
		"Seven Asmodeus moves are usable in the new build; the legacy view still shows four slots.")
	_check(joren["battle_moves"][0]["id"] == "sling_attack",
		"Ally Joren uses the sling, not his older opponent’s knife.")
	_check(str(Store.load_character("joren")["moves"][0]["id"]) == "knife",
		"The authored encounter still reads its original Joren data.")
	b.setup(["asmodeus"], [], {"asmodeus": asmo}, ["bandit_heavy"], {"trained_tactics": true, "story_part": 9})
	b.enemies[0]["hp"] = 26
	var hp_before := int(b.allies[0]["hp"])
	b.use_move("hellfire_ember", 0)
	_check(b.finished and b.victory and int(b.allies[0]["hp"]) == hp_before,
		"An ember kill occurs before the enemy can retaliate.")
	b.setup(["alric", "haniel"], [], {"alric": alric, "haniel": haniel}, ["bandit_heavy"], {"trained_tactics": true})
	var alric_hp := int(b.allies[0]["hp"])
	b.use_move("angelic_ward", 0)
	_check(int(b.allies[0]["hp"]) == alric_hp, "Angelic Ward is not a heal, even with Angelic Grace.")
	b.use_move("hammer", 0)
	_check(int(b.allies[0]["hp"]) > alric_hp - 10 and int(b.allies[0]["ward"]) == 0,
		"The ward reduces the upcoming hit then expires.")
	_check(b.move_cooldown_left("angelic_ward") == 2 and b.targets("angelic_ward").is_empty(),
		"The two-round ward cooldown is enforced in the rules, not only the UI.")
	var round_before := b.round_number
	_check(not b.use_move("angelic_ward", 0)["ok"] and b.round_number == round_before,
		"A cooldown attempt does not consume a turn.")
	b.setup(["joren"], [], {"joren": joren}, ["bandit_heavy"], {"trained_tactics": true})
	var foe_hp := int(b.enemies[0]["hp"])
	var joren_hp := int(b.allies[0]["hp"])
	b.use_move("pocket_sand", 0)
	_check(int(b.enemies[0]["hp"]) == foe_hp, "Pocket Sand is a pure non-damaging action.")
	_check(joren_hp - int(b.allies[0]["hp"]) == 7 and int(b.enemies[0]["weaken_percent"]) == 0,
		"Pocket Sand weakens the next hit once: 16 damage becomes 9, then Quickfooted reduces it to 7.")
	b.setup(["alric"], [], {"alric": alric}, ["bandit_heavy"], {"trained_tactics": true})
	b.use_move("brace_breaker", 0)
	var before := int(b.enemies[0]["hp"])
	_check(int(b.enemies[0]["exposed"]) == 6, "Alric exposes a foe for one follow-up.")
	b.use_move("hammer", 0)
	_check(before - int(b.enemies[0]["hp"]) == 24 and int(b.enemies[0]["exposed"]) == 0,
		"The next direct hit uses the opening once.")


func _nightmare(formation: Array) -> void:
	var sheets := {}
	for id in formation:
		sheets[id] = _fixture(id)
	var b := Battle.new()
	var modes: Array = Store.read_dictionary("res://data/difficulties.json")["profiles"]
	var params := Balance.profile_for(modes.back(), 17, "cliffside")
	params["trained_tactics"] = true
	b.setup(formation, [], sheets, ["bandit_heavy", "bandit_veteran"], params)
	var used := {}
	for action in range(45):
		if b.finished:
			break
		var best: Dictionary = {}
		var best_score := -1
		var target := 0 if int(b.enemies[1]["hp"]) == 0 else 1
		for raw in b.current_moves():
			var move: Dictionary = raw
			if move["kind"] != "damage" or b.move_cooldown_left(str(move["id"])) > 0:
				continue
			var score := int(move["power"]) + int(move.get("pierce", 0)) + int(move.get("scorch", 0))
			if int(b.enemies[0]["hp"]) > 0 and int(b.enemies[1]["hp"]) > 0:
				score += int(move.get("splash", 0)) / 2
			if score > best_score:
				best = move
				best_score = score
		var selected := str(best["id"])
		var actor := b.current_actor()
		if actor["id"] == "haniel":
			for i in range(b.allies.size()):
				if int(b.allies[i]["hp"]) > 0 and int(b.allies[i]["hp"]) < 26:
					target = i
					selected = "mercy_light" if b.move_cooldown_left("mercy_light") == 0 else "heal"
					break
		used[selected] = true
		b.use_move(selected, target)
	var total_hp := 0
	for ally in b.allies:
		total_hp += int(ally["hp"])
	_check(b.victory and b.round_number >= 4, "Trained party still faces a multi-round Nightmare battle but can win.")
	_check(used.has("black_ice") or used.has("divine_arrow") or used.has("hammer"), "Core moves still matter between new techniques.")
	print("TRAINED NIGHTMARE %s: %d rounds, %d party HP left" % [str(formation), b.round_number, total_hp])


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Set PALEVERSE_ISOLATED_TEST=1 and isolate XDG_DATA_HOME.")
		quit(2)
		return
	paths = Store.read_dictionary("res://data/training/love_beyond.json")["paths"]
	config = Store.read_dictionary("res://data/party/love_beyond.json")
	_check(paths.size() == 8 and paths.has("azazel") and paths.has("azrael") and paths.has("infernal_devotee_ally"), "The two Part 16 additions have training paths as well.")
	_check(paths["asmodeus"].size() + paths["haniel"].size() + paths["alric"].size() + paths["joren"].size() == 13,
		"All thirteen techniques are bound to training.")
	_check_training_ui()
	_check_combat_effects()
	_nightmare(["asmodeus", "haniel", "alric"])
	_nightmare(["asmodeus", "haniel", "joren"])
	print("Trained techniques tests: %s" % ("PASS" if errors.is_empty() else "FAIL"))
	quit(0 if errors.is_empty() else 1)
