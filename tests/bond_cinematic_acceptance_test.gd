extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Field := preload("res://scripts/core/field_adventure.gd")
const EngineScript := preload("res://scripts/core/party_battle_engine.gd")
const Content := preload("res://scripts/core/content_store.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _settle() -> void:
	for frame in 6:
		await process_frame


func _click(view: SubViewport, root_node: Node, id: String) -> void:
	var button := root_node.find_child(id, true, false) as Button
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "Accessible control: " + id)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(button.get_global_rect()), "Control fits " + id)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.global_position = button.get_global_rect().get_center()
		event.position = event.global_position
		event.pressed = down
		view.push_input(event, true)
	await _settle()


func _verify(definition: Dictionary, index: int, reduced: bool) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720) if not reduced else (Vector2i(360, 640) if index % 2 == 0 else Vector2i(818, 320))
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	await _settle()
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion", reduced)
	var before := Store.new_save()
	var lineup: Array = definition["partners"].duplicate()
	lineup.append("")
	before.campaigns["love_beyond"] = {"opening_parts_completed": 17, "party": {"active": lineup},
		"arc1_story_flags": {"bounty_devotee_recruited": "infernal_devotee_ally" in lineup}}
	game.save_data = before.duplicate(true)
	game.selected_campaign = "love_beyond"
	game._party_battle_start("cliffside_alley")
	var battle = game.party_battle
	var practice_entry_save: Dictionary = game.save_data.duplicate(true)
	_check(is_instance_valid(battle), "Actual practice battle starts.")
	if not is_instance_valid(battle):
		view.free()
		return
	for i in battle.enemies.size():
		var foe: Dictionary = battle.enemies[i]
		foe["max_hp"] = 160
		foe["hp"] = 20 if i == 0 else 140
	battle.allies[0]["hp"] = int(battle.allies[0]["max_hp"]) - 51
	var id: String = definition["id"]
	var all := str(definition["target"]) == "all"
	var target := -1 if all else 0
	var expected := EngineScript.new()
	Field.restore(expected, Field.capture(battle))
	_check(bool(expected.use_bond(id, target).get("ok")), "Authoritative Bond rules accept " + id)
	game._party_battle_draw()
	await _settle()
	game._set_combat_tab("bond")
	await _settle()
	for i in range(4):
		var action := game.find_child("CombatAction_Bond_" + id, true, false) as Button
		if action != null and action.is_visible_in_tree():
			break
		var next := game.find_child("CombatNextActions", true, false) as Button
		if next == null or not next.is_visible_in_tree() or next.disabled:
			break
		await _click(view, game, "CombatNextActions")
	await _click(view, game, "CombatAction_Bond_" + id)
	if not all:
		await _click(view, game, "PartyTarget_Enemy_0")
	var cut = game.get_node_or_null("BondCinematic")
	_check(is_instance_valid(cut), id + " real cinematic opens from the action")
	if is_instance_valid(cut):
		cut.timer.kill()
		_check(cut.reduced_motion == reduced, "Reduced Motion selection honored on " + id)
		_check(cut.foe_falls[0] and battle.enemies[0]["hp"] == 0, "Defeated target is marked in the presentation snapshot")
		_check(cut.backdrop != null and cut.pose_texture_at(0, 0) != null and cut.pose_texture_at(1, 0) != null,
			"Original live battlefield and both actor textures provided")
		_check(cut.art_beats.size() >= 3 and cut.voices.size() == 4, "Each cinematic has authored visual stages and original sound cues")
		if OS.get_environment("PALEVERSE_BOND_ART_REQUIRED") == "1":
			_check(not cut.fx.is_empty() and cut.art_beats[0].resource_path.contains("/bond_cinematics/"),
				"New raster VFX and cut-ins imported for " + id)
		var hit: float = cut.timing[4]
		cut._advance(hit - 0.08)
		_check(not cut.summary.visible, "No premature resolved damage numbers")
		cut._advance(hit + 0.09)
		_check(cut.summary.visible and "HP" in cut.summary.text, "Committed damage number appears on impact")
		if reduced:
			_check(cut._actor_shift(0, 100.0) == Vector2.ZERO and cut.pose_name_at(1, 2.6) == "idle_base",
				"Reduced Motion uses a static readout instead of fast actor motion")
		var snapshot := Field.capture(battle)
		if index == 0:
			view.size = Vector2i(770, 355)
			await _settle()
		await _click(view, cut, "SkipBondAnimation")
		_check(game.get_node_or_null("BondCinematic") == null, "Skip closes every visual and tween")
		_check(Field.capture(battle) == snapshot, "Skip doesn't change the committed turn")
		var knocked_out := game.find_child("EnemyBattler_0", true, false) as Control
		_check(knocked_out == null or not knocked_out.is_visible_in_tree(), "Dead enemy stays removed after animation")
	_check(Field.capture(battle) == Field.capture(expected), "Animated and direct rules results are identical")
	_check(game.save_data == practice_entry_save, "Cinematic and practice action do not change the loaded campaign save")
	view.free()


func _verify_direct_knockout() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	await _settle()
	var seed := Store.new_save()
	seed.campaigns["love_beyond"] = {"opening_parts_completed": 17, "party": {"active": ["asmodeus", "haniel", ""]}}
	game.save_data = seed
	game.selected_campaign = "love_beyond"
	game._party_battle_start("cliffside_alley")
	var battle = game.party_battle
	battle.enemies[0]["hp"] = 10
	battle.enemies[1]["hp"] = 140
	battle.enemies[1]["max_hp"] = 160
	battle.enemies[1]["scorch"] = 130
	game._party_battle_draw()
	await _settle()
	# The engine allows a concrete index on an all-target move. Artwork
	# still includes both eligible enemies. Only the first dies to Bond.
	game._party_bond_use("eclipse_heaven_hell", 1)
	await _settle()
	var cut = game.get_node_or_null("BondCinematic")
	_check(cut != null and cut.foes.size() == 2 and cut.foe_falls == [true, false],
		"Only direct knockouts animate and AoE still includes all targets.")
	_check(int(battle.enemies[1]["hp"]) == 0, "Separate enemy phase scorch remains authoritative.")
	if is_instance_valid(cut):
		cut._finish()
	view.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var definitions: Array = Content.read_dictionary("res://data/bonds/love_beyond.json")["definitions"]
	for reduced in [false, true]:
		for i in definitions.size():
			await _verify(definitions[i], i, reduced)
	await _verify_direct_knockout()
	print("BOND CINEMATIC ACCEPTANCE failures: ", failures)
	quit(int(failures > 0))
