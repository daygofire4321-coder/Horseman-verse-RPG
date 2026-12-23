extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Arc := preload("res://scripts/prototype_story_v28.gd")
const ID := "cliffside_wyvern"

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _button(game: Node, name: String) -> Button:
	return game.get("frontend_body").find_child(name, true, false) as Button

func _tap(game: Node, name: String) -> void:
	var button := _button(game, name)
	_check(button != null and not button.disabled, name + " is available")
	if button != null and not button.disabled:
		button.pressed.emit()

func _fixture(part: int, seed: int, day: int, mode := "nightmare") -> Dictionary:
	var save := Save.new_save()
	save["settings"]["difficulty"] = mode
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": part,
		"party": {"active": ["asmodeus", "haniel", "alric"]}, "economy": {"gold": 100},
		"progression": {}, "adventures": {"cliffside_boss_seed": seed, "day": day}}
	for id in ["asmodeus", "haniel", "alric"]:
		save["campaigns"]["love_beyond"]["progression"][id] = {"level": 4, "xp": 0, "hp": 124, "max_hp": 124}
	return save

func _game(view: SubViewport) -> Node:
	var game := Game.instantiate()
	view.add_child(game)
	game.selected_campaign = "love_beyond"
	return game

func _explore(game: Node, pov: String) -> void:
	game.call("_enter_cliffside_day", pov)
	_tap(game, "Daily_action_explore" if pov == "asmodeus" else "Daily_action_explore_safely")

func _actions(game: Node) -> int:
	return int(game.get("interlude_engine").state["actions_left"])

func _tactical_action(fight: RefCounted) -> Dictionary:
	var decision := {}
	var actor: Dictionary = fight.current_actor()
	var foe: Dictionary = fight.enemies[0]
	var marked := int(foe.get("boss_target_slot", -1))
	var guarding: bool = str(foe.get("boss_phase", "")) == "marked" and marked >= 0 and marked < fight.allies.size() and fight.allies[marked]["id"] == actor.get("id", "")
	for move in fight.current_moves():
		if fight.move_cooldown_left(move["id"]) > 0:
			continue
		var targets: Array = fight.targets(move["id"])
		if targets.is_empty():
			continue
		if move["kind"] == "guard" and guarding:
			return {"move": move["id"], "target": targets[0]}
		if move["kind"] == "heal":
			for ally_slot in targets:
				if int(fight.allies[ally_slot]["hp"]) < 60:
					return {"move": move["id"], "target": ally_slot}
		if move["kind"] == "damage" and int(move["power"]) > int(decision.get("power", 0)):
			decision = {"move": move["id"], "target": targets[0], "power": move["power"]}
	return decision

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(420, 760)
	root.add_child(view)
	var seed := 1225
	var day := -1
	var hit_count := 0
	for i in range(2500):
		if Arc._cliffside_boss_roll(seed, i) < 5:
			if day == -1:
				day = i
			hit_count += 1
	_check(day >= 0 and hit_count >= 88 and hit_count <= 165, "The stable daily roll is close to 5%%, hits %d" % hit_count)
	_check(Save.write_save(_fixture(8, seed, day)), "Fixture written before Joren unlock")
	var game := _game(view)
	_explore(game, "asmodeus")
	_check(_button(game, "CliffsideWyvernDiscovery") == null, "Not eligible before Joren")
	game.free()

	_check(Save.write_save(_fixture(9, seed, day)), "Fixture written with benched Joren")
	game = _game(view)
	_explore(game, "asmodeus")
	_check(_button(game, "AdventureDiscovery") != null, "Normal adventure discovery stays available beside boss")
	_tap(game, "CliffsideWyvernDiscovery")
	var before := _actions(game)
	_tap(game, "AdventureBack")
	_tap(game, "CliffsideWyvernDiscovery")
	_check(_actions(game) == before, "Opening, backing out and reopening spends no action")
	game.free()

	game = _game(view)
	_explore(game, "haniel")
	_tap(game, "CliffsideWyvernDiscovery")
	_tap(game, "AdventureChoice_decline")
	_check(_actions(game) == before, "Declining from alternate POV costs no action")
	game.free()
	game = _game(view)
	_explore(game, "asmodeus")
	_check(_button(game, "CliffsideWyvernDiscovery") == null, "Reload or POV swap won't revive declined offer")
	game.free()

	var next_day := day + 1
	while Arc._cliffside_boss_roll(seed, next_day) >= 5:
		next_day += 1
	var second := Save.load_save()
	second["campaigns"]["love_beyond"]["adventures"]["day"] = next_day
	_check(Save.write_save(second), "Change to a later eligible day")
	game = _game(view)
	_explore(game, "asmodeus")
	_tap(game, "CliffsideWyvernDiscovery")
	before = _actions(game)
	_tap(game, "AdventureChoice_fight")
	_check(_actions(game) == before - 1 and game.get("adventure_battling"), "Defending spends exactly one action")
	var fight: RefCounted = game.get("party_battle")
	if fight == null:
		quit(1)
		return
	_check(str(fight.enemies[0]["id"]) == ID and int(fight.enemies[0]["level"]) == 7, "The first eligible Nightmare party fights the Lv.7 rare wyvern")
	_check(Save.load_save().campaigns.love_beyond.get("enemy_intel",{}).has(ID), "Actual Wyvern entry persists intel.")
	game.free()
	game = _game(view)
	_explore(game, "asmodeus")
	_tap(game, "AdventureResume")
	_check(_actions(game) == before - 1 and game.get("adventure_battling"), "Reload resumes the correct boss without spending again")
	for turn in range(60):
		if not game.get("adventure_battling"):
			break
		fight = game.get("party_battle")
		var decision := _tactical_action(fight)
		if decision.is_empty():
			break
		game.call("_party_battle_use", decision["move"], decision["target"])
	var result: Dictionary = Save.load_save()["campaigns"]["love_beyond"]
	_check(result.get("field_outcomes", {}).get(ID, "") == "fight", "A level 4 party can beat Nightmare")
	_check(int(result.get("inventory", {}).get("backpack", {}).get("wyvern_scale_charm", 0)) == 1, "First win puts one unique charm in the saved backpack")
	_check(int(result["economy"]["gold"]) == 118 and int(result["progression"]["asmodeus"]["xp"]) == 52, "Win pays saved gold and EXP together")
	_explore(game, "asmodeus")
	_check(_button(game, "CliffsideWyvernDiscovery") == null, "Completed boss cannot be farmed")
	game.free()

	var practice := _fixture(16, seed, day, "normal")
	practice["campaigns"]["love_beyond"]["party"]["active"] = ["azrael", "haniel", "alric"]
	_check(Save.write_save(practice), "Fixture written after Azrael unlock")
	game = _game(view)
	var stored := Save.load_save()
	game.call("_show_love_extras")
	_tap(game, "LoveBattlePractice")
	_tap(game, "AzraelPractice")
	fight = game.get("party_battle")
	_check(fight != null and str(fight.enemies[0]["id"]) == "azrael_trial" and not fight.allies.any(func(ally): return str(ally["id"]) == "azrael"),
		"Practice entry uses a separate opponent, not your active Azrael")
	_check(Save.load_save() == stored, "Practice doesn't change party, story or saves")
	game.free()
	view.free()
	if failures == 0:
		print("BOSS ENCOUNTER PASS: seeded Cliffside offer, free decline, Nightmare win/reward and non-canon Azrael trial.")
	quit(int(failures > 0))
