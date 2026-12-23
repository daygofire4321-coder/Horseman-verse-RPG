extends SceneTree
const Game = preload("res://scenes/prototype_story_v26.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Content = preload("res://scripts/core/content_store.gd")
const Balance = preload("res://scripts/core/arc_one_balance.gd")
const Party = preload("res://scripts/core/party_engine.gd")
const Battle = preload("res://scripts/core/party_battle_engine.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _play(battle: RefCounted) -> void:
	for turn in range(60):
		if battle.finished:
			return
		var best := {}
		var heal := ""
		var patient := -1
		var low_ratio := 0.30
		for i in range(battle.allies.size()):
			var member: Dictionary = battle.allies[i]
			var ratio := float(member["hp"]) / float(member["max_hp"])
			if ratio > 0 and ratio < low_ratio:
				low_ratio = ratio
				patient = i
		for raw in battle.current_moves():
			var move: Dictionary = raw
			var id := str(move["id"])
			if battle.move_cooldown_left(id) > 0:
				continue
			if move.get("kind") == "heal" and int(move.get("power", 0)) > 0:
				heal = id
			if move.get("kind") == "damage" and int(move.get("power", 0)) > int(best.get("power", 0)):
				best = move
		if heal != "" and patient >= 0:
			battle.use_move(heal, patient)
		elif not best.is_empty():
			var target := -1
			var min_hp := 100000
			for i in battle.targets(str(best["id"])):
				if int(battle.enemies[i]["hp"]) < min_hp:
					min_hp = int(battle.enemies[i]["hp"])
					target = i
			if target >= 0:
				battle.use_move(str(best["id"]), target)
	_check(battle.finished, "A simulated battle finishes within the turn budget.")


func _fixture() -> Dictionary:
	var save := Save.new_save()
	save["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16,
		"arc1_continuation_checkpoint": "17/01",
		"party": {"active": ["asmodeus", "haniel", "alric"]},
		"economy": {"gold": 100, "outlaw_victories": 0},
		"household_food": {"hunger": 30, "food": 4},
		"inventory": {"starter_granted": true, "backpack": {"iron_shortsword": 1}, "slots": {}},
		"training": {},
		"interludes": {"homestead_haniel": {"day": 4, "actions_left": 1, "hp": 49, "level": 2, "xp": 3}},
	}}
	return save


func _test_matrix() -> void:
	var save := _fixture()
	Balance.apply_floor(save, 16)
	var paths: Dictionary = Content.read_dictionary("res://data/training/love_beyond.json")["paths"]
	var love: Dictionary = save["campaigns"]["love_beyond"]
	for id in paths:
		var learned: Array = []
		for move in paths[id]:
			learned.append(str(move["id"]))
		love["training"][id] = {"points":0, "learned":learned}
	var party := Party.new()
	party.begin(save, Content.read_dictionary("res://data/party/love_beyond.json"))
	var sheets := {}
	for id in party.unlocked:
		sheets[id] = party.sheet(id, save)
	var fights: Dictionary = Content.read_dictionary("res://data/encounters/cliffside_outlaws.json")["scenarios"]
	var nightmare_wins := 0
	var count := 0
	for profile in Content.read_dictionary("res://data/difficulties.json")["profiles"]:
		for hunger_bonus in [-2, 2]:
			for lineup in [["asmodeus", "haniel", "alric"], ["asmodeus", "haniel", "joren"],
					["asmodeus", "haniel", "azazel"], ["asmodeus", "haniel", "azrael"]]:
				for pov in ["asmodeus", "haniel"]:
					var data := Balance.profile_for(profile, 16, "cliffside")
					data["trained_tactics"] = true
					data["household_damage_bonus"] = hunger_bonus
					var battle := Battle.new()
					battle.setup(lineup, [], sheets, fights[pov].back()["enemies"], data)
					_play(battle)
					count += 1
					if profile["id"] == "nightmare":
						nightmare_wins += int(battle.victory)
					if profile["id"] in ["story","normal"] or hunger_bonus == 2:
						_check(battle.victory, "The rested trained lineup clears %s %s @ %d food bonus." % [profile["id"], lineup, hunger_bonus])
	print("DECEMBER MATRIX: %d trained matchups; %d/16 Nightmare wins across both hunger states." % [count, nightmare_wins])


func _test_reload() -> void:
	_check(Save.write_save(_fixture()), "The initial compatible fixture saves.")
	var game := Game.instantiate()
	root.add_child(game)
	# Both POVs' stale interlude data, difficulty, inventory, and current
	# story position survive multiple alternating writes.
	for cycle in range(12):
		var pov := "haniel" if cycle % 2 == 0 else "asmodeus"
		game.call("_enter_interlude", "homestead_" + pov)
		game.call("_ordinary_tomorrow")
		if cycle == 0:
			game.call("_train_character", "alric")
		var live: Dictionary = game.get("save_data")
		var disk := Save.load_save()
		_check(disk["campaigns"]["love_beyond"] == JSON.parse_string(JSON.stringify(live["campaigns"]["love_beyond"])), "Write/reload agreement at cycle %d." % cycle)
		game.set("save_data", disk)
	game.call("_enter_cliffside_day", "asmodeus")
	game.call("_take_interlude_action", "rest")
	var before: Dictionary = Save.load_save()["campaigns"]["love_beyond"]
	game.call("_start_outlaw_encounter", "roadside_crooks")
	var battle: Variant = game.get("party_battle")
	_play(battle)
	_check(battle.victory, "A normal patrol in the reload fixture is won.")
	game.call("_finish_outlaw_encounter", false)
	var after: Dictionary = Save.load_save()["campaigns"]["love_beyond"]
	var recovery: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.BACKUP_PATH))["campaigns"]["love_beyond"]
	_check(recovery == before, "Recovery points to the last complete pre-reward state, never half a payout.")
	for id in ["asmodeus", "haniel", "alric"]:
		_check(int(after["progression"][id]["xp"]) == int(before["progression"][id]["xp"]) + 22,
			id + " receives the same settlement EXP.")
	_check(int(after["economy"]["outlaw_victories"]) == 1 and int(after["economy"]["gold"]) > 100,
		"Victory and gold are written alongside all EXP.")
	game.call("_finish_outlaw_encounter", false)
	_check(Save.load_save()["campaigns"]["love_beyond"] == after, "Repeated settlement is idempotent.")
	game.free()
	game = Game.instantiate()
	root.add_child(game)
	_check(game.get("save_data")["campaigns"]["love_beyond"] == after, "Full-scene restart matches persisted state.")
	_check(after["arc1_continuation_checkpoint"] == "17/01" and int(after["opening_parts_completed"]) == 16,
		"Optional gameplay cannot rewind or advance the story bookmark.")
	_check(int(after["training"]["alric"]["points"]) == 10 and int(after["inventory"]["backpack"]["iron_shortsword"]) == 1,
		"Training and equipped-item data survive alternating routine/reload cycles.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	_test_matrix()
	_test_reload()
	if failures == 0:
		print("DECEMBER STRESS PASS: 64 matchups, 12 save cycles and single-write patrol awards.")
	quit(int(failures != 0))
