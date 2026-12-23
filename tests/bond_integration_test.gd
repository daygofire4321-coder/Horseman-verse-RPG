extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const EngineScript := preload("res://scripts/core/party_battle_engine.gd")
const Field := preload("res://scripts/core/field_adventure.gd")
const Save := preload("res://scripts/core/save_store.gd")
const Cutin := preload("res://scripts/core/bond_cinematic.gd")
const Arc := preload("res://scripts/prototype_story_v28.gd")
const ID := "eclipse_heaven_hell"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		push_error(info)

func _frames() -> void:
	for _i in range(4):
		await process_frame

func _click(view: SubViewport, target: Control) -> void:
	var pos := target.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = pos
		event.global_position = pos
		event.pressed = down
		view.push_input(event, true)

func _action(game: Control, button_name: String) -> bool:
	var button := (game.get("frontend_body") as Control).find_child(button_name, true, false) as Button
	if button == null or button.disabled:
		_check(false, "Expected available command " + button_name)
		return false
	button.pressed.emit()
	return true


func _saved_optional() -> void:
	var save := Save.new_save()
	save["settings"]["difficulty"] = "nightmare"
	var seed := 1225
	var day := 0
	while Arc._cliffside_boss_roll(seed, day) >= 5:
		day += 1
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 9,
		"adventures": {"cliffside_boss_seed": seed, "day": day},
		"party": {"active": ["asmodeus", "haniel", "alric"]}}
	_check(Save.write_save(save), "Set aside a real optional-outing save")
	var view := SubViewport.new()
	view.size = Vector2i(420, 740)
	root.add_child(view)
	var game := Game.instantiate() as Control
	view.add_child(game)
	game.call("_enter_cliffside_day", "asmodeus")
	if not _action(game, "Daily_action_explore") or not _action(game, "CliffsideWyvernDiscovery") or not _action(game, "AdventureChoice_fight"):
		view.free()
		return
	var fight: Variant = game.get("party_battle")
	_check(fight.bond_enabled and fight.bond_gain_percent == 225 and int(fight.bond_gauges[ID]) == 0,
		"Actual optional wyvern starts from an empty, faster charge")
	# Charge this saved fixture to exercise the same transaction as a
	# naturally charged fight without relying on combat RNG or stalling.
	fight.bond_gauges[ID] = 100
	var before := Save.load_save()
	var hp: int = fight.enemies[0]["hp"]
	var cursor: int = fight.cursor
	DirAccess.remove_absolute(Save.BACKUP_PATH)
	_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH) == OK, "Inject a failed write")
	game.call("_party_bond_use", ID, -1)
	_check(fight.cursor == cursor and int(fight.enemies[0]["hp"]) == hp and int(fight.bond_gauges[ID]) == 100 and not fight.bond_used.has(ID),
		"Failed save reverts both actions, gauge, HP and use limit")
	_check(Save.load_save() == before and game.get_node_or_null("BondCinematic") == null,
		"Failed optional turn writes nothing and does not play a cut-in")
	_check(DirAccess.remove_absolute(Save.BACKUP_PATH) == OK, "Restore save writes")
	game.call("_party_bond_use", ID, -1)
	var actual: Dictionary = Save.load_save().get("campaigns", {}).get("love_beyond", {}).get("adventures", {}).get("outing", {}).get("combat", {})
	_check(actual.get("bond_used", {}).has(ID) and int(actual.get("bond_gauges", {}).get(ID, -1)) == 0,
		"Retry commits optional gauge and use flag together")
	_check(game.get_node_or_null("BondCinematic") != null and int(fight.enemies[0]["hp"]) < hp,
		"Committed optional turn displays the art and deals its real result")
	game.free()
	game = Game.instantiate() as Control
	view.add_child(game)
	game.call("_enter_cliffside_day", "asmodeus")
	_action(game, "Daily_action_explore")
	_action(game, "AdventureResume")
	var resumed: Variant = game.get("party_battle")
	_check(resumed != null and resumed.bond_used.has(ID) and resumed.current_actor().get("id", "") == "alric",
		"Reload resumes the paid turn without repeating the Ultimate")
	view.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(818, 320)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var save := Save.new_save()
	save["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16,
		"party": {"active": ["asmodeus", "haniel", "alric"]}
	}}
	game.set("save_data", save)
	var low: Dictionary = game.call("_bond_profile", {})
	_check(low["bond_enabled"] and low["bond_definitions"].size() == 4, "Existing Part 16 save derives all bond milestones")
	game.call("_party_battle_start", "forest_clearing")
	var fight: Variant = game.get("party_battle")
	_check(fight.bond_enabled and int(fight.bond_gauges.get(ID, 0)) == 100, "Practice has charged Bond without grinding")
	for e in fight.enemies:
		e["hp"] = 220
		e["max_hp"] = 220
	game.call("_party_battle_draw")
	await _frames()
	var words := str(fight.current_actor().get("id", ""))
	_check(words in ["asmodeus", "haniel"], "A partner has first move in practice")
	# The synchronous path spends and executes before showing the purely
	# visual cut-in. A rapid second activation cannot resolve it twice.
	game.call("_party_bond_use", ID, -1)
	game.call("_party_bond_use", ID, -1)
	await _frames()
	var cutin := game.get_node_or_null("BondCinematic")
	_check(cutin != null and cutin.get("artwork") != null, "Successful Bond shows actual authored art")
	_check(fight.current_actor().get("id", "") == "alric" and fight.bond_used.has(ID), "Both turns spent; Alric keeps his action")
	var capture := Field.capture(fight)
	# JSON roundtrip exactly matches normal SaveStore primitives, e.g.
	# string dictionary keys and numbers read as floating point values.
	var restored := EngineScript.new()
	Field.restore(restored, JSON.parse_string(JSON.stringify(capture)))
	_check(restored.bond_used.has(ID) and int(restored.bond_gauges.get(ID, -1)) == 0,
		"Used bond and spent gauge survive JSON reload")
	_check(restored.current_actor().get("id", "") == "alric" and restored.bond_spent == fight.bond_spent,
		"Spent partner and third ally ordering survive save/reload")
	for k in ["bond_enabled", "bond_definitions", "bond_gauges", "bond_used", "bond_spent", "ally_guards", "bond_gain_percent"]:
		capture.erase(k)
	Field.restore(restored, capture)
	_check(not restored.bond_enabled and restored.bond_gauges.is_empty(), "Old in-flight saves restore safely")
	if cutin != null:
		var skip := cutin.get_node("SkipBondAnimation") as Button
		_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(skip.get_global_rect()), "Skip stays on a short phone viewport")
		view.size = Vector2i(400, 720)
		await _frames()
		_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(skip.get_global_rect()), "Skip stays reachable after rotation")
		var old_hp := int(fight.enemies[0]["hp"])
		var old_cursor: int = fight.cursor
		_click(view, skip)
		await _frames()
		_check(game.get_node_or_null("BondCinematic") == null, "Real pointer dismisses cut-in")
		_check(old_hp == int(fight.enemies[0]["hp"]) and old_cursor == fight.cursor, "Skip neither cancels nor repeats the effect")
	var distinct_timings := {}
	for definition in low["bond_definitions"]:
		var scene := Cutin.new()
		view.add_child(scene)
		scene.show_bond(definition, {"foes": [preload("res://assets/love_beyond/pixel_battles/bandit_club.png")]},
			{"enemy_deltas": [-42], "enemy_labels": ["Bandit"]})
		scene.timer.kill()
		_check(scene.artwork != null, "Imported key art remains for " + str(definition["name"]))
		distinct_timings[JSON.stringify(scene.timing)] = true
		for slot in range(2):
			var release := float(scene.timing[slot + 2])
			var prepare := float(scene.timing[slot])
			var impact := float(scene.timing[4])
			var actor: String = definition["partners"][slot]
			for sample in [[0.0, "idle_base"], [(release + prepare) * 0.5, "windup"],
					[release + 0.05, "attack"], [impact + 1.48, "idle_alt"], [4.95, "idle_base"]]:
				var texture := scene.pose_texture_at(slot, sample[0])
				_check(texture != null and (texture.resource_path.ends_with("/%s_%s.png" % [actor, sample[1]]) or texture.resource_path.ends_with("/%s_hellfire_%s.png" % [actor, sample[1]])),
					"%s uses its actual %s sprite frame" % [actor, sample[1]])
			_check(scene._actor_shift(slot, 64).length() < 0.1, "Sprite begins in its original formation")
			scene.elapsed = 4.95
			_check(scene._actor_shift(slot, 64).length() < 0.1, "Sprite returns to its original formation")
			scene.elapsed = 0.0
		for stamp in [0.50, 0.90, 1.38, float(scene.timing[4]) - 0.04, float(scene.timing[4]) + 0.09, 2.32]:
			scene._advance(stamp)
			await process_frame
			await process_frame
			_check(scene.summary.visible == (stamp >= float(scene.timing[4])), "Actual HP display follows impact on " + str(definition["name"]))
		scene._finish()
	_check(distinct_timings.size() == 4, "All four pairs have distinct animation timings")
	var reduced_key := "paleverse/accessibility/reduced_motion"
	var previous_motion: Variant = ProjectSettings.get_setting(reduced_key, false)
	ProjectSettings.set_setting(reduced_key, true)
	var quiet := Cutin.new()
	view.add_child(quiet)
	quiet.show_bond(low["bond_definitions"][0], {}, {"enemy_deltas": [-42], "enemy_labels": ["Bandit"]})
	await _frames()
	_check(quiet.reduced_motion and quiet.pose_name_at(0, 1.6) == "idle_base", "Reduced motion keeps the original sprite pose")
	quiet._advance(float(quiet.timing[4]) + 0.05)
	_check(quiet._actor_shift(0, 96.0) == Vector2.ZERO and quiet._actor_shift(1, 96.0) == Vector2.ZERO, "Reduced motion disables stage travel at impact")
	_check(quiet.summary.visible and quiet.summary.text == "Bandit -42 HP", "Reduced motion retains resolved numbers")
	var dismissals := [0]
	quiet.closed.connect(func(): dismissals[0] += 1)
	quiet._finish()
	quiet._finish()
	_check(dismissals[0] == 1, "Repeated skip resolves one dismissal")
	ProjectSettings.set_setting(reduced_key, previous_motion)
	view.free()
	await _saved_optional()
	if failures == 0:
		print("BOND INTEGRATION PASS: charged practice, paid turn order, saved bond state, art, compact rotation, and genuine skip.")
	quit(int(failures > 0))
