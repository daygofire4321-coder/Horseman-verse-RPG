extends SceneTree
## Exercise the real F5 scene, including live viewport resize and click routing.
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures.append(reason)
		push_error(reason)


func _find(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control


func _click(view: SubViewport, position: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = position
		event.global_position = position
		view.push_input(event, true)


func _layout() -> void:
	await process_frame
	await process_frame
	await process_frame


func _assert_layout(view: SubViewport, game: Node) -> void:
	var stage := _find(game, "BattlefieldStage")
	_check(stage != null, "The battle stage is present.")
	if stage == null:
		return
	var center := stage.get_global_rect().get_center().x
	var view_rect := Rect2(Vector2.ZERO, Vector2(view.size))
	var hitboxes: Array[Rect2] = []
	var engine: Variant = game.get("party_battle")
	var outline := _find(game, "ActiveFighterOutline")
	_check(outline != null and outline.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Active fighter gets a non-blocking outline.")
	var cue := _find(game, "CombatTurnCue") as Label
	if cue != null:
		var expected: String = engine.next_ally_name()
		_check(cue.text.contains(str(engine.current_actor()["name"])) and cue.text.ends_with(expected if not expected.is_empty() else "Enemies"),
			"The command cue follows the actual engine order.")
	for side: String in ["Ally", "Enemy"]:
		var members: Array = engine.allies if side == "Ally" else engine.enemies
		for i in range(members.size()):
			var fighter := _find(game, side + "Battler_" + str(i))
			var hud := _find(game, side + "Overhead_" + str(i))
			_check(fighter != null and hud != null, "Each battler has an overhead HP bar.")
			if fighter == null or hud == null:
				continue
			var hit := fighter.get_global_rect()
			if outline != null and side == "Ally" and str(members[i]["id"]) == str(engine.current_actor().get("id", "")):
				_check(outline.get_global_rect().get_center().distance_to(hit.get_center()) < 3.0, "The outline follows the actual actor after rotation and moves.")
			var label := hud.get_global_rect()
			_check(view_rect.encloses(hit) and view_rect.encloses(label), "The sprite and HP fit at " + str(view.size))
			_check((hit.end.x <= center if side == "Ally" else hit.position.x >= center), side + " battler is on the correct side.")
			_check(absf(hit.get_center().x - label.get_center().x) <= 5.0 and label.end.y <= hit.position.y + 2.0,
				"The sprite does not cover its overhead HP UI: %s -> %s" % [str(label), str(hit)])
			var sprite := fighter.find_child("BattlerSprite_" + str(members[i]["id"]), true, false) as TextureRect
			_check(sprite != null and sprite.flip_h == (side == "Enemy"), "Sprites face the opposite side.")
			var bar := hud.get_node("OverheadHP") as ProgressBar
			_check(bar.value == int(members[i]["hp"]) and bar.max_value == int(members[i]["max_hp"]),
				"Overhead bars use actual current and maximum HP.")
			_check(bar.mouse_filter == Control.MOUSE_FILTER_IGNORE and bar.get_global_rect().size.y <= 8.0, "The bar is small and does not intercept targeting.")
			for other in hitboxes:
				_check(not other.intersects(hit), "No sprite hit areas overlap at %s: %s vs %s." % [str(view.size), str(other), str(hit)])
			hitboxes.append(hit)


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		push_error("Use disposable user data for mobile formation testing.")
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(420, 780)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var save := Save.new_save()
	save["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16,
		"party": {"active": ["asmodeus", "haniel", "alric"]},
		"progression": {"alric": {"hp": 40, "max_hp": 124, "level": 4}},
		"inventory": {"starter_granted": true, "backpack": {}, "slots": {"haniel": ["herbal_poultice", "", ""]}}
	}}
	game.set("save_data", save)
	game.call("_party_battle_start", "forest_clearing")
	await _layout()
	_assert_layout(view, game)
	var dock := _find(game, "CombatCommandDock")
	var log_box := _find(game, "CombatLogPanel")
	_check(dock != null and log_box != null and dock.position.y < log_box.position.y, "Mobile commands are presented before the log.")
	for dimensions in [Vector2i(740, 420), Vector2i(818, 320), Vector2i(1280, 720), Vector2i(420, 380)]:
		view.size = dimensions
		await _layout()
		_assert_layout(view, game)
		var live_dock := _find(game, "CombatCommandDock")
		_check(live_dock != null and (live_dock.get_child(0) is VBoxContainer) == (view.size.x < 625),
			"The command layout reflows on a live orientation change.")
		if dimensions.y <= 380:
			var action := _find(game, "CombatAction_Skill_divine_arrow")
			var window := Rect2(Vector2.ZERO, Vector2(view.size)).grow(0.5)
			_check(action != null and window.encloses(action.get_global_rect()),
				"First attack skill is visible without scrolling at %s: %s." % [str(view.size), str(action.get_global_rect()) if action != null else "missing"])
	# Select the second enemy by its live sprite hitbox, rather than that card's signal.
	game.call("_party_battle_pick_target", "divine_arrow")
	await _layout()
	var engine: Variant = game.get("party_battle")
	var initial := int(engine.enemies[1]["hp"])
	var other := int(engine.enemies[0]["hp"])
	var target := _find(game, "CombatSpriteTarget_Enemy_1")
	_check(target != null and target.get_global_rect().size.x >= 48.0, "The compact sprite keeps a useful tap area.")
	if target != null:
		_click(view, target.get_global_rect().get_center())
	await _layout()
	_check(int(engine.enemies[1]["hp"]) < initial and int(engine.enemies[0]["hp"]) == other, "The selected right-side enemy, and no other, takes the hit.")
	_assert_layout(view, game)
	view.free()
	await create_timer(0.45).timeout
	if failures.is_empty():
		print("Party mobile formation: PASS (resize, sprite facing, HP, commands and real pointer targeting).")
	quit(int(not failures.is_empty()))
