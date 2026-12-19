extends SceneTree
## Run with an isolated XDG_DATA_HOME and PALEVERSE_ISOLATED_TEST=1.
const Story = preload("res://scenes/prototype_story_v25.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Food = preload("res://scripts/core/household_food.gd")
const Content = preload("res://scripts/core/content_store.gd")
const Duel = preload("res://scripts/core/duel_engine.gd")
const PartyFight = preload("res://scripts/core/party_battle_engine.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures.append(reason)
		push_error(reason)


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _ledger(game: Node) -> Dictionary:
	return Food.read(game.get("save_data"))


func _new_game(part: int) -> Node:
	var game := Story.instantiate()
	root.add_child(game)
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": part}
	game.set("save_data", save)
	return game


func _train_selected(game: Node, trainee: String, allowed: bool) -> void:
	var open := _button(game, "Daily_action_train")
	_check(open != null and not open.disabled, "The daily training picker opens regardless of remaining actions.")
	if open == null:
		return
	open.pressed.emit()
	var choose := _button(game, "TrainSelect_" + trainee)
	_check(choose != null, trainee + " is offered in the campaign roster.")
	if choose == null:
		return
	choose.pressed.emit()
	var confirm := _button(game, "TrainConfirm")
	_check(confirm != null and confirm.disabled != allowed, "Training button is gated by the pantry and skill.")
	if confirm != null and allowed:
		confirm.pressed.emit()


func _test_routines() -> void:
	var game := _new_game(9)
	_check(_ledger(game) == {"hunger": 30, "food": 4}, "Older saves get the same neutral pantry defaults.")
	game.call("_enter_interlude", "homestead_asmodeus")
	var gauge := game.get("frontend_body").find_child("HouseholdHungerBar", true, false) as ProgressBar
	_check(gauge != null and gauge.value == 30, "The visible shared bar starts at 30 out of 100.")
	game.call("_ordinary_tomorrow")
	_check(_ledger(game)["hunger"] == 55, "One actual new day adds 25 hunger.")
	game.call("_enter_interlude", "homestead_haniel")
	_check(_ledger(game)["hunger"] == 55, "Switching the routine doesn't rewind hunger or add another day.")
	var engine: Variant = game.get("interlude_engine")
	_button(game, "HouseholdShareMeal").pressed.emit()
	_check(_ledger(game) == {"hunger": 20, "food": 3}, "A shared meal costs one and restores 35 hunger.")
	_check(engine.state["actions_left"] == 3 and Food.damage_bonus(_ledger(game)) == 2,
		"A meal uses no actions and unlocks Well Fed.")
	engine.state["actions_left"] = 0
	game.call("_draw_interlude")
	_train_selected(game, "alric", true)
	var love: Dictionary = game.get("save_data")["campaigns"]["love_beyond"]
	_check(love["training"]["alric"]["points"] == 10 and int(engine.state["actions_left"]) == 0,
		"Training Alric on Haniel's day works at zero daily actions.")
	_check(_ledger(game)["food"] == 1 and int(engine.state["xp"]) == 0,
		"Training spends exactly two food and doesn't pay combat EXP.")
	_train_selected(game, "alric", false)
	game.call("_train_character", "alric")
	_check(_ledger(game)["food"] == 1 and love["training"]["alric"]["points"] == 10,
		"An unaffordable training attempt changes nothing.")
	_check(Food.read(Save.load_save()) == _ledger(game), "Pantry and hunger survive a disk reload.")
	game.call("_enter_interlude", "cliffside_asmodeus")
	game.call("_open_market", "daily")
	var supply := _button(game, "HouseholdBuyRations")
	_check(supply != null and supply.disabled, "Gold is required for the market fallback.")
	love["economy"] = {"gold": 6}
	game.call("_open_market", "daily")
	supply = _button(game, "HouseholdBuyRations")
	_check(supply != null and not supply.disabled, "Market sells shared food separately from battle items.")
	if supply != null:
		supply.pressed.emit()
	_check(_ledger(game)["food"] == 4 and int(love["economy"]["gold"]) == 0, "Purchase adds 3 food, spends 6 gold.")
	game.free()


func _test_hunts() -> void:
	var game := _new_game(9)
	game.call("_enter_interlude", "homestead_asmodeus")
	game.call("_start_hunt")
	_check(game.get("duel").enemy["id"] == "wild_boar", "The homestead wildlife fixture begins a boar hunt.")
	game.call("_retreat_balanced_hunt")
	_check(_ledger(game)["food"] == 4, "Retreating supplies no food.")
	game.call("_start_hunt")
	game.get("duel").player_hp = 1
	game.call("_hunt_turn", "attack")
	_check(_ledger(game)["food"] == 4, "Losing supplies no food.")
	game.call("_take_interlude_action", "rest")
	game.call("_take_interlude_action", "rest")
	game.call("_take_interlude_action", "rest")
	game.call("_start_hunt")
	var steps := 0
	while game.get("hunt_mode") and steps < 12:
		game.call("_hunt_turn", "black_ice")
		steps += 1
	_check(not game.get("hunt_mode") and _ledger(game)["food"] == 7, "Winning a boar hunt adds 3 food to the shared pantry.")
	game.call("_hunt_turn", "black_ice")
	_check(_ledger(game)["food"] == 7, "Repeating the final input cannot duplicate food.")
	var full := {"hunger": 0, "food": 98}
	_check(Food.add_food(full, 3) == 1 and not Food.share_meal(full), "Food caps at 99 and full couples do not waste a meal.")
	game.free()


func _test_combat_effects() -> void:
	var game := _new_game(9)
	game.set("balance_region","homestead")
	Food.write(game.get("save_data"), {"hunger": 0, "food": 4})
	var full: Dictionary = game.call("_battle_difficulty_with_progress", 4)
	Food.write(game.get("save_data"), {"hunger": 100, "food": 4})
	var hungry: Dictionary = game.call("_battle_difficulty_with_progress", 4)
	var full_duel := Duel.new()
	var hungry_duel := Duel.new()
	var asmo := Content.load_character("asmodeus")
	var boar := Content.load_character("wild_boar")
	full_duel.setup(asmo, boar, full)
	hungry_duel.setup(asmo, boar, hungry)
	full_duel.take_turn("black_ice")
	hungry_duel.take_turn("black_ice")
	_check(hungry_duel.enemy_hp - full_duel.enemy_hp == 4, "Fullness changes the couple’s hunt damage by +2 versus −2.")
	game.set("balance_region", "cliffside")
	var patrol: Dictionary = game.call("_battle_difficulty_with_progress", 4)
	_check(patrol.get("household_damage_bonus") == -2, "A real patrol receives the same couple modifier.")
	var engine := PartyFight.new()
	engine.setup(["alric"], [], {"alric": {"id": "alric", "name": "Alric", "moves": Content.load_character("alric")["moves"]}},
		["bandit_thug"], patrol)
	var start := int(engine.enemies[0]["hp"])
	engine.use_move("hammer", 0)
	var damage := start - int(engine.enemies[0]["hp"])
	patrol.erase("household_damage_bonus")
	engine.setup(["alric"], [], {"alric": {"id": "alric", "name": "Alric", "moves": Content.load_character("alric")["moves"]}},
		["bandit_thug"], patrol)
	start = int(engine.enemies[0]["hp"])
	engine.use_move("hammer", 0)
	_check(start - int(engine.enemies[0]["hp"]) == damage, "Alric's own damage stays unchanged.")
	game.set("balance_region", "practice")
	var practice: Dictionary = game.call("_battle_difficulty_with_progress", 4)
	_check(not practice.has("household_damage_bonus"), "Practice and original story fights don't depend on the pantry.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Set PALEVERSE_ISOLATED_TEST=1 and isolate XDG_DATA_HOME.")
		quit(2)
		return
	_test_routines()
	_test_hunts()
	_test_combat_effects()
	print("Shared household food tests: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
