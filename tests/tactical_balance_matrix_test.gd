extends SceneTree
## Deterministic gameplay matrix through the actual battle rules.
const Store = preload("res://scripts/core/content_store.gd")
const Saves = preload("res://scripts/core/save_store.gd")
const Balance = preload("res://scripts/core/arc_one_balance.gd")
const LevelMath = preload("res://scripts/core/character_leveling.gd")
const Interlude = preload("res://scripts/core/interlude_engine.gd")
const Party = preload("res://scripts/core/party_engine.gd")
const Combat = preload("res://scripts/core/party_battle_engine.gd")
const Alley = preload("res://scripts/core/alley_wave_engine.gd")
const EpisodeZero := preload("res://scripts/core/episode_zero_duel.gd")
const Duel = preload("res://scripts/core/duel_engine.gd")
const Scene = preload("res://scenes/prototype_story_v24.tscn")
const IDS := ["story", "normal", "hard", "nightmare"]

var failures: Array[String] = []
var modes: Array = []
var patrols: Dictionary = {}
var roster: Dictionary = {}
var cases := 0


func _initialize() -> void:
	call_deferred("_run")


func _assert(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		push_error(message)


func _save_at(part: int) -> Dictionary:
	var save := Saves.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": part}
	Balance.apply_floor(save, part)
	return save


func _sheets(part: int) -> Dictionary:
	var save := _save_at(part)
	var party := Party.new()
	party.begin(save, roster)
	var sheets := {}
	for id in party.unlocked:
		sheets[id] = party.sheet(id, save)
	return sheets


func _strongest(actor: Variant) -> Dictionary:
	var best: Dictionary = {}
	for move in actor:
		if str(move.get("kind", "")) == "damage" and int(move.get("power", 0)) > int(best.get("power", 0)):
			best = move
	return best


func _play_party(part: int, formation: Array, encounter: Dictionary, difficulty: Dictionary,
		careful: bool = true, start_ratio: float = 1.0) -> Dictionary:
	var sheets := _sheets(part)
	for id in sheets:
		sheets[id]["hp"] = maxi(1, roundi(float(sheets[id]["max_hp"]) * start_ratio))
	var b := Combat.new()
	b.setup(formation, [], sheets, encounter["enemies"], Balance.profile_for(difficulty, part, "cliffside").merged({"tactical_matchups":true,"trained_tactics":true}))
	var cap_hp := 0
	var cap_damage := 0
	for foe in b.enemies:
		cap_hp += int(foe["max_hp"])
		cap_damage += roundi(float(foe["ai_damage"]) * b.enemy_damage_scale)
	var actions := 0
	var healed := 0
	while not b.finished and actions < 70:
		actions += 1
		var best := _strongest(b.current_moves())
		if not careful:
			for m in b.current_moves():
				if str(m.get("kind", "")) == "damage":
					best = m
					break
		var targets := b.targets(str(best["id"]))
		var target := -1
		var score := -100000
		for i in targets:
			var e: Dictionary = b.enemies[i]
			# Concentrate on one dangerous, low-HP opponent, not total damage spread.
			var value := int(e["ai_damage"]) * 9 - int(e["hp"]) if careful else int(e["hp"])
			if target == -1 or value > score:
				target = i
				score = value
		var weakest := -1
		var weakest_ratio := 1.0
		for i in range(b.allies.size()):
			var ally: Dictionary = b.allies[i]
			var ratio := float(ally["hp"]) / float(ally["max_hp"])
			if ratio > 0.0 and ratio < weakest_ratio:
				weakest = i
				weakest_ratio = ratio
		if careful and weakest_ratio < 0.32 and weakest >= 0 and healed < 3 and b.targets("heal").has(weakest):
			b.use_move("heal", weakest)
			healed += 1
		elif target >= 0:
			b.use_move(str(best["id"]), target)
		else:
			break
	var total := 0
	var living := 0
	for ally in b.allies:
		total += int(ally["hp"])
		living += int(int(ally["hp"]) > 0)
	return {"win": b.victory, "rounds": b.round_number, "hp": total, "living": living,
		"enemy_hp": cap_hp, "incoming": cap_damage, "heals": healed, "actions": actions}


func _test_progress() -> void:
	_assert(LevelMath.xp_to_next(1) == 30 and LevelMath.xp_to_next(4) == 120, "Level curve remains compatible.")
	var state := LevelMath.grant_xp({"hp": 55}, 179)["progress"] as Dictionary
	_assert(state["level"] == 3 and state["xp"] == 89 and state["max_hp"] == 116, "179 cumulative EXP is one short of LV4.")
	state = LevelMath.grant_xp(state, 1)["progress"]
	_assert(state["level"] == 4 and state["xp"] == 0 and state["max_hp"] == 124 and state["hp"] == 79,
		"Exact thresholds carry EXP correctly and preserve missing HP.")
	var legacy := _save_at(9)
	legacy["campaigns"]["love_beyond"]["progression"]["haniel"] = {
		"level": 2, "xp": 18, "hp": 54, "max_hp": 108, "supplies": 5}
	legacy["campaigns"]["love_beyond"]["progression"]["alric"] = {"level": 7, "xp": 99, "hp": 80, "max_hp": 158}
	Balance.apply_floor(legacy, 17)
	var global: Dictionary = legacy["campaigns"]["love_beyond"]["progression"]
	_assert(global["haniel"]["level"] == 4 and global["haniel"]["xp"] == 18 and global["haniel"]["hp"] == 70,
		"An old below-floor save comes forward without losing its carried EXP or healing old wounds.")
	_assert(global["alric"]["level"] == 7 and global["alric"]["xp"] == 99, "A higher-level save is untouched.")
	Balance.apply_floor(legacy, 17)
	_assert(global["haniel"]["xp"] == 18 and global["haniel"]["max_hp"] == 124, "Replaying a milestone never duplicates gains.")
	var staging := Interlude.new()
	staging.begin({"day_actions": 3}, {"day": 4, "actions_left": 1, "level": 1, "xp": 4, "hp": 52, "supplies": 0}, global["haniel"])
	_assert(staging.state["day"] == 4 and staging.state["actions_left"] == 1, "Daily counters retain their local snapshot.")
	_assert(staging.state["level"] == 4 and staging.state["xp"] == 18 and staging.state["hp"] == 70
		and staging.state["supplies"] == 5, "An older daily snapshot cannot erase refreshed shared stats.")
	var old_place := _save_at(2)
	old_place["campaigns"]["love_beyond"]["interludes"] = {"after_part_four": {"level": 6, "xp": 57}}
	Balance.apply_floor(old_place, 9)
	_assert(old_place["campaigns"]["love_beyond"]["progression"]["asmodeus"]["level"] == 6,
		"Snapshot-only saves retain higher existing levels.")


func _test_duels() -> void:
	for mode in modes:
		for part in [4, 5, 9, 17]:
			var hunt_profiles := Balance.profile_for(mode, part, "homestead" if part >= 9 else "forest", Balance.minimum_level(part))
			var targets := ["wild_boar"] if part >= 9 else ["wild_boar", "gray_wolf"]
			if part == 5:
				targets.append("forest_lynx")
			for foe in targets:
				var h := Duel.new()
				var asmo := Store.load_character("asmodeus")
				asmo["max_hp"] = 100 + 8 * (Balance.minimum_level(part) - 1)
				h.setup(asmo, Store.load_character(foe), hunt_profiles)
				var turn: Dictionary = {}
				var moves := 0
				while not bool(turn.get("finished", false)) and moves < 20:
					turn = h.take_turn("black_ice")
					moves += 1
				_assert(bool(turn.get("victory", false)), "Rested baseline hunter can win: %s, P%d, %s" % [mode["id"], part, foe])
				cases += 1
				if mode["id"] == "nightmare":
					print("NIGHTMARE HUNT P%d %s: %d swings / %d HP left" % [part, foe, moves, h.player_hp])
		for actor in ["asmodeus", "haniel"]:
			var duel := EpisodeZero.new()
			var enemy := "haniel" if actor == "asmodeus" else "asmodeus"
			duel.setup(Store.load_character(actor), Store.load_character(enemy), mode)
			var outcome: Dictionary = {}
			var turns := 0
			while not bool(outcome.get("finished", false)) and turns < 20:
				var signature := "obsidian_cataclysm" if actor == "asmodeus" else "heavenpiercer"
				var heavy := "hellfire_crown" if actor == "asmodeus" else "seraphic_volley"
				var action := "episode_zero_guard" if duel.charging() else (heavy if duel.can_use(heavy) else signature)
				outcome = duel.take_turn(action)
				turns += 1
			_assert(bool(outcome.get("victory", false)), "First duel is winnable on %s as %s." % [mode["id"], actor])
			cases += 1
			if mode["id"] == "nightmare":
				print("NIGHTMARE DUEL %s: %d turns / %d HP left" % [actor, turns, duel.player_hp])
				duel.setup(Store.load_character(actor), Store.load_character(enemy), mode)
				for attempt in 5:
					if duel.ended:
						break
					var heavy := "hellfire_crown" if actor == "asmodeus" else "seraphic_volley"
					var signature := "obsidian_cataclysm" if actor == "asmodeus" else "heavenpiercer"
					duel.take_turn(heavy if duel.can_use(heavy) else signature)
				_assert(duel.ended and not duel.won, "Ignoring the charged attack loses Nightmare as " + actor)



func _test_patrols() -> void:
	for part in [6, 9, 17]:
		for pov in ["asmodeus", "haniel"]:
			var other := "haniel" if pov == "asmodeus" else "asmodeus"
			for encounter in patrols[pov]:
				var prior_hp := 0
				var prior_damage := 0
				for mode in modes:
					for formation in [[pov], [pov, other], [pov, other, "alric"]]:
						var result := _play_party(part, formation, encounter, mode)
						cases += 1
						if formation.size() == 3:
							_assert(result["win"], "No-grind 3-person clear: P%d %s %s" % [part, mode["id"], encounter["id"]])
							_assert(int(result["enemy_hp"]) > prior_hp and int(result["incoming"]) > prior_damage,
								"Harder settings raise HP and damage without raising EXP.")
							prior_hp = result["enemy_hp"]
							prior_damage = result["incoming"]
						else:
							_assert(result["win"], "Rested %d-member party, %s P%d: %s" % [formation.size(), mode["id"], part, encounter["id"]])
						if mode["id"] == "nightmare" and encounter["id"] in ["blockade", "night_watch"]:
							print("NIGHTMARE PATROL P%d %s %d members: %s" % [part, pov, formation.size(), str(result)])
	var encounter: Dictionary = patrols["asmodeus"].back()
	var clean := _play_party(9, ["asmodeus", "haniel", "alric"], encounter, modes.back())
	var careless := _play_party(9, ["asmodeus", "haniel", "alric"], encounter, modes.back(), false)
	var wounded := _play_party(9, ["asmodeus", "haniel", "alric"], encounter, modes.back(), true, 0.6)
	_assert(clean["win"] and not careless["win"], "Nightmare rewards tactic choice; basic attacks spread across enemies do not clear the top patrol.")
	_assert(not wounded["win"] or int(wounded["hp"]) < int(clean["hp"]), "Starting wounded has a material cost.")
	print("P9 Nightmare, careful / careless / wounded: %s / %s / %s" % [str(clean), str(careless), str(wounded)])
	var n9 := Balance.profile_for(modes.back(), 9, "cliffside")
	var n17 := Balance.profile_for(modes.back(), 17, "cliffside")
	_assert(n9 == n17, "Noncombat chapters do not inflate the old Cliffside patrols.")


func _test_participation() -> void:
	var b := Combat.new()
	var difficulty := Balance.profile_for(modes[1], 6, "cliffside")
	b.setup(["asmodeus", "haniel"], ["alric"], _sheets(6), ["bandit_heavy", "bandit_veteran"], difficulty)
	_assert(not b.use_move("bad_move", 0)["ok"] and b.participated.is_empty(), "An invalid action does not earn participation.")
	var acting := str(b.current_actor()["id"])
	b.switch_with_reserve("alric")
	_assert(b.participated.has(acting) and not b.participated.has("alric"),
		"The outgoing fighter took a turn, the replacement has not yet participated.")
	while not b.finished:
		var move := _strongest(b.current_moves())
		b.use_move(str(move["id"]), b.targets(str(move["id"]))[0])
	_assert(b.victory and b.participated.has("alric"), "A reserve earns credit once they actually fight.")


func _test_canon_alley() -> void:
	var wave := Alley.new()
	wave.setup(2, Balance.alley_profile(modes.back(), 2))
	var result: Dictionary = {}
	for target in [0, 0, 1, 2, 2, -1, 2]:
		result = wave.take_turn("ice_guard" if target == -1 else "black_ice", target)
		if result["finished"]:
			break
	_assert(result["finished"] and result["won"] and wave.alric_hp == 4,
		"Nightmare alley wave 2 is winnable: focus thugs, then guard on the sixth turn.")
	_assert(Balance.alley_profile(modes.back(), 1) == modes.back(), "Wave 1 retains authored difficulty.")
	print("NIGHTMARE ALLEY WAVE 2: %d turns, Asmodeus %d HP, Alric %d HP" % [
		wave.round_number, wave.player_hp, wave.alric_hp])


func _test_game_entry() -> void:
	var game := Scene.instantiate()
	root.add_child(game)
	game.set("save_data", _save_at(6))
	var love: Dictionary = game.get("save_data")["campaigns"]["love_beyond"]
	var progress: Dictionary = love["progression"]
	progress["asmodeus"]["hp"] = 90
	progress["haniel"]["hp"] = 57
	progress["alric"]["hp"] = 31
	love["party"] = {"active": ["asmodeus", "haniel", "alric"]}
	game.call("_enter_interlude", "cliffside_asmodeus")
	game.call("_take_interlude_action", "rest")
	_assert(game.get("interlude_engine").state["actions_left"] == 2, "Party rest spends exactly one existing action.")
	_assert(progress["haniel"]["hp"] == 92 and progress["alric"]["hp"] == 66,
		"Rest restores up to 35 HP to active companions as well as the lead.")
	game.get("interlude_engine").state["actions_left"] = 0
	game.call("_take_interlude_action", "rest")
	_assert(progress["haniel"]["hp"] == 92 and progress["alric"]["hp"] == 66,
		"An unavailable rest does not heal anyone.")
	game.call("_choose_challenge_difficulty", "nightmare")
	_assert(Saves.load_save()["settings"]["difficulty"] == "nightmare", "Challenge Settings saves the selection.")
	game.call("_start_battle", "Haniel", "Asmodeus")
	_assert(game.get("duel").enemy_max_hp == 118, "Actual opening duel uses the independently tuned Nightmare stats.")
	game.call("_enter_interlude", "after_part_five")
	var prev_xp := int(game.get("interlude_engine").state["xp"])
	game.call("_start_hunt")
	_assert(game.get("duel").enemy_level == 3, "Actual hunt uses the forest ceiling, not the player's level.")
	game.call("_retreat_balanced_hunt")
	_assert(int(game.get("interlude_engine").state["xp"]) == prev_xp, "Hunt retreat grants no XP.")
	game.call("_choose_challenge_difficulty", "normal")
	game.call("_enter_interlude", "cliffside_asmodeus")
	progress["asmodeus"]["hp"] = 116
	progress["haniel"]["hp"] = 116
	progress["alric"]["hp"] = 126
	game.call("_enter_interlude", "cliffside_asmodeus")
	game.call("_start_outlaw_encounter", "roadside_crooks")
	var combat: Variant = game.get("party_battle")
	while not combat.finished:
		var move := _strongest(combat.current_moves())
		combat.use_move(str(move["id"]), combat.targets(str(move["id"]))[0])
	_assert(combat.victory, "Playtest fixture wins the normal roadside patrol.")
	game.call("_finish_outlaw_encounter", false)
	for id in ["asmodeus", "haniel", "alric"]:
		_assert(int(progress[id]["xp"]) == 22, "Tuned patrol XP reaches exactly once: " + id)
	game.call("_finish_outlaw_encounter", false)
	_assert(int(progress["haniel"]["xp"]) == 22, "Resolving the same patrol twice gives no additional EXP.")
	game.call("_start_outlaw_encounter", "roadside_crooks")
	game.call("_retreat_outlaw")
	_assert(int(progress["asmodeus"]["xp"]) == 22 and int(progress["haniel"]["xp"]) == 22,
		"Patrol retreat awards no protagonist or companion EXP.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Use PALEVERSE_ISOLATED_TEST=1 with a temporary XDG_DATA_HOME.")
		quit(2)
		return
	modes = Store.read_dictionary("res://data/difficulties.json")["profiles"]
	patrols = Store.read_dictionary("res://data/encounters/cliffside_outlaws.json")["scenarios"]
	roster = Store.read_dictionary("res://data/party/love_beyond.json")
	var scene := Scene.instantiate()
	root.add_child(scene)
	_assert(scene.is_inside_tree(), "The default balance scene instantiates.")
	scene.free()
	_test_progress()
	_test_duels()
	_test_patrols()
	_test_participation()
	_test_canon_alley()
	_test_game_entry()
	print("ARC ONE BALANCE: %d matrix battles, %d failed assertions." % [cases, failures.size()])
	quit(0 if failures.is_empty() else 1)
