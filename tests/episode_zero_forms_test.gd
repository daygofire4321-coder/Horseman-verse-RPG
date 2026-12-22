extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Forms := preload("res://scripts/core/episode_zero_forms.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _frames() -> void:
	for i in range(5):
		await process_frame


func _button(game: Control, id: String) -> Button:
	return game.find_child(id, true, false) as Button


func _press(game: Control, id: String) -> void:
	var button := _button(game, id)
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "Missing reachable practice control: " + id)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	var view := game.get_viewport() as SubViewport
	var rect := button.get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(rect), "Full Power entry stays inside portrait view: " + id)
	var point := rect.get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		view.push_input(event, true)


func _names(game: Control) -> Array:
	var entries: Array = game.call("_title_collection")
	return entries.map(func(entry: Dictionary): return entry["name"])


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Run Episode 0 tests with a disposable XDG_DATA_HOME.")
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(390, 740)
	root.add_child(view)
	var game := Game.instantiate() as Control
	view.add_child(game)
	var save := Save.new_save()
	save["campaigns"]["blades"] = {"test_marker": "untouched"}
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 16,
		"party": {"active": ["asmodeus", "haniel", "alric"]},
		"progression": {"asmodeus": {"level": 2, "hp": 31, "xp": 4}}}
	game.set("save_data", save)
	game.call("_show_love_extras")
	await _frames()
	_press(game, "LoveBattlePractice")
	await _frames()
	_check(_button(game, "FullPowerPractice") == null, "Part 16 shows no Full Power practice.")
	_check(not _names(game).has("Asmodeus · Full Power"), "Collection does not pre-unlock during the story.")
	_check(_names(game).has("Asmodeus · Survival Arc") and _names(game).has("Haniel · Survival Arc"),
		"Collection labels only the original forms Survival Arc.")
	game.call("_start_episode_zero_practice", "both", "forest_clearing")
	_check(game.get("party_battle") == null, "A direct call cannot bypass the clear requirement.")
	_check(Forms.lineup("both", 16).is_empty(), "No special roster before Arc 1 clear.")

	save["campaigns"]["love_beyond"]["opening_parts_completed"] = 17
	_check(Save.write_save(save), "Write isolated old-style Arc One clear fixture.")
	var original_disk := FileAccess.get_file_as_string(Save.SAVE_PATH)
	var original_save := save.duplicate(true)
	game.call("_show_love_extras")
	await _frames()
	_press(game, "LoveBattlePractice")
	await _frames()
	_press(game, "FullPowerPractice")
	await _frames()
	_press(game, "FullPowerLineup_both")
	await _frames()
	_press(game, "FullPowerArena_forest_clearing")
	await _frames()
	var battle: Variant = game.get("party_battle")
	_check(battle != null, "The selected battle opens.")
	if battle == null:
		quit(1)
		return
	_check(battle.allies.map(func(actor: Dictionary): return actor["id"]) == Forms.FORM_IDS,
		"Both variants are real independent party-battle entries.")
	_check(battle.reserves.is_empty(), "No switch can turn this into duplicate heroes.")
	_check(int(battle.allies[0]["hp"]) == 164 and int(battle.allies[0]["level"]) == 9, "Asmodeus ignores Survival wear and XP.")
	_check(int(battle.allies[1]["hp"]) == 164 and int(battle.allies[1]["level"]) == 9, "Haniel starts as her preset Full Power form.")
	_check(game.find_child("FullPowerAura", true, false) != null, "Variants are visibly marked in combat.")
	var form_sprite := game.find_child("BattlerSprite_haniel_full_power", true, false) as TextureRect
	_check(form_sprite != null and form_sprite.texture != null, "Full Power uses an actual readable sprite.")
	_check(_names(game).has("Asmodeus · Full Power") and _names(game).has("Haniel · Full Power"),
		"Older Part 17 completion automatically unlocks both collection records.")
	var level_entries: Array = game.call("_title_collection").filter(func(entry: Dictionary): return entry.has("level"))
	_check(level_entries.size() == 2 and level_entries.all(func(entry: Dictionary): return entry["level"] == 9),
		"Only Full Power collection forms show their fixed Episode 0 level.")

	var first: int = int(battle.enemies[0]["hp"])
	var second: int = int(battle.enemies[1]["hp"])
	_check(battle.current_actor()["id"] == "haniel_full_power", "Haniel leads this lineup by speed.")
	game.call("_party_battle_use", "seraphic_volley", 0)
	await _frames()
	_check(int(battle.enemies[0]["hp"]) < first and int(battle.enemies[1]["hp"]) < second,
		"Seraphic Volley deals damage and splash.")
	var cooldowns: Dictionary = battle.allies[1]["cooldowns"]
	_check(int(cooldowns.get("seraphic_volley", 0)) > 1, "Signature cooldown is enforced.")
	_check(battle.current_actor()["id"] == "asmodeus_full_power", "Asmodeus has his own turn and signature list.")
	_check(battle.current_moves().any(func(move: Dictionary): return move["id"] == "obsidian_cataclysm"),
		"Obsidian Cataclysm is playable after unlocking.")

	battle.finished = true
	game.call("_party_battle_retry")
	await _frames()
	_check(game.get("party_battle").allies[0]["id"] == "asmodeus_full_power", "Try Again preserves the selected forms.")
	for lineup in ["asmodeus", "haniel"]:
		game.call("_start_episode_zero_practice", lineup, "cliffside_alley")
		await _frames()
		battle = game.get("party_battle")
		_check(battle.allies.map(func(a: Dictionary): return a["id"]) == Forms.lineup(lineup, 17), "Mixed lineup picks one full-power fighter.")
		_check(Forms.base_form(battle.allies[0]["id"]) != Forms.base_form(battle.allies[1]["id"]),
			"A mixed lineup does not divide the same hero across two slots.")
		_check(battle.enemies[1]["id"] == "bandit_veteran", "The alternate arena uses its own encounter.")

	_check(game.get("save_data") == original_save and FileAccess.get_file_as_string(Save.SAVE_PATH) == original_disk,
		"Full Power practice never writes or alters the Love Beyond or Blades campaign data.")
	game.call("_show_menu")
	game.call("_party_battle_start", "forest_clearing")
	await _frames()
	battle = game.get("party_battle")
	_check(battle.allies.map(func(a: Dictionary): return a["id"]) == ["asmodeus", "haniel", "alric"],
		"Normal practice still uses the original saved campaign party.")
	_check(not battle.current_moves().any(func(move: Dictionary): return move.get("id") in ["heavenpiercer", "obsidian_cataclysm"]),
		"Signature moves never leak into the original roster.")
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH) == original_disk, "A normal practice battle still writes nothing.")
	view.free()
	if failures == 0:
		print("EPISODE ZERO FORMS PASS: clear gate, collection, three lineups, real move, retry, and save isolation.")
	quit(int(failures > 0))
