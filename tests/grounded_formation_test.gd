extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const EngineScript := preload("res://scripts/core/party_battle_engine.gd")
const Facing := preload("res://scripts/core/sprite_facing.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _settle() -> void:
	for i in range(6):
		await process_frame


func _layout(game: Node, allies: Array, enemies: Array) -> void:
	var seed := Store.new_save()
	seed.campaigns["love_beyond"] = {"opening_parts_completed": 17, "party": {"active": allies}}
	game.save_data = seed
	# This direct mature-save fixture simulates loading an existing campaign.
	game._seed_power_recoveries()
	game.selected_campaign = "love_beyond"
	game._party_load()
	var sheets := {}
	for id: String in allies:
		sheets[id] = game.party_engine.sheet(id, seed)
	var battle := EngineScript.new()
	battle.setup(allies, [], sheets, enemies)
	game.party_battle = battle
	game.party_battle_area = "cliffside_alley"
	game.party_battle_active = true
	game._party_battle_draw()


func _check_field(view: SubViewport, game: Node, marker: String) -> void:
	var stage = game.find_child("BattlefieldStage", true, false)
	var dock := game.find_child("CombatCommandDock", true, false) as Control
	var scroller := game.find_child("PartyPanelScroll", true, false) as ScrollContainer
	_check(stage != null and dock != null and scroller != null, "Actual battle layout exists: " + marker)
	if stage == null or dock == null or scroller == null:
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.5)
	var play: Rect2 = stage.get_global_rect().grow(2.0)
	var deck := dock.get_global_rect()
	_check(scroller.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and bounds.encloses(deck),
		"Deck fits without scrolling: %s: %s" % [marker, deck])
	var floors := [-1.0, -1.0]
	var frames: Array[Rect2] = []
	for entry: Dictionary in stage.units:
		var box: Control = entry["frame"]
		var hud: Control = entry["hud"]
		if not box.is_visible_in_tree():
			continue
		var rect := box.get_global_rect()
		var head := hud.get_global_rect()
		var is_enemy := bool(entry["enemy"])
		var side := int(is_enemy)
		floors[side] = maxf(floors[side], rect.end.y)
		_check(play.encloses(rect) and play.encloses(head), "Fighter and overhead HP stay in field: %s / %s" % [marker, box.name])
		var head_y: float = rect.position.y + (float(stage._wyvern_visible_head_offset(box)) if entry.get("large", false) else 0.0)
		_check(head_y - head.end.y >= -2.0 and head_y - head.end.y <= 15.0,
			"HP stays just over its own fighter: %s / %s" % [marker, box.name])
		_check(absf(head.get_center().x - rect.get_center().x) <= 2.0, "Overhead HP stays centered under resize.")
		_check(rect.get_center().x > play.get_center().x if is_enemy else rect.get_center().x < play.get_center().x,
			"Allies left and enemies right: " + marker)
		var sprite := box.find_child("BattlerSprite_*", true, false) as TextureRect
		_check(sprite != null and Facing.direction(sprite) == (-1.0 if is_enemy else 1.0), "Direction faces the other team.")
		for previous: Rect2 in frames:
			_check(not previous.grow(-1.0).intersects(rect.grow(-1.0)), "Battle sprites stay separated: " + marker)
		frames.append(rect)
	for side in range(2):
		if floors[side] >= 0.0:
			var gap: float = deck.position.y - floors[side]
			_check(gap >= 2.0 and gap <= 23.0, "Bottom row is close to deck without overlap (%s, gap %.1f)." % [marker, gap])
	if floors[0] >= 0.0 and floors[1] >= 0.0:
		_check(absf(floors[0] - floors[1]) <= 2.0, "Both sides (including the wyvern) share the floor.")
	for button: Button in dock.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			_check(bounds.encloses(button.get_global_rect()), "Actual battle command fits: %s / %s" % [marker, button.name])


func _click_target(view: SubViewport, game: Node) -> void:
	game._party_battle_pick_target("divine_arrow")
	await _settle()
	var click := game.find_child("CombatSpriteTarget_Enemy_0", true, false) as Control
	_check(click != null and click.is_visible_in_tree(), "Grounded target retains a real pointer region.")
	if click == null or not click.is_visible_in_tree():
		return
	var fight = game.party_battle
	var hp := int(fight.enemies[0]["hp"])
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		input.position = click.get_global_rect().get_center()
		input.global_position = input.position
		view.push_input(input, true)
	await _settle()
	_check(int(fight.enemies[0]["hp"]) < hp, "Real pointer hits the intended enemy with grounded geometry.")


func _tap(view: SubViewport, button: Button) -> void:
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		view.push_input(event, true)
	await _settle()


func _check_legacy_hunt(view: SubViewport, game: Node) -> void:
	game.party_battle_active = false
	game._enter_forest_road("asmodeus")
	await _settle()
	var hunt := game.find_child("Daily_Hunt", true, false) as Button
	for page in range(5):
		if hunt != null and hunt.is_visible_in_tree():
			break
		var next := game.find_child("RoutineNextPage", true, false) as Button
		if next == null or next.disabled:
			break
		await _tap(view, next)
		hunt = game.find_child("Daily_Hunt", true, false) as Button
	_check(hunt != null and hunt.is_visible_in_tree() and not hunt.disabled, "Real forest Hunt action in %s." % str(view.size))
	await _tap(view, hunt)
	_check(game.hunt_mode and game.action_row.is_visible_in_tree(), "Entering the actual solo hunt restores all controls: %s." % str(view.size))
	if not game.hunt_mode or not game.action_row.is_visible_in_tree():
		return
	_check(game.save_data.get("campaigns",{}).get("love_beyond",{}).get("enemy_intel",{}).has(str(game.duel.enemy.get("id",""))), "Actual solo hunt records its enemy.")
	var inspect: Button
	for action in game.action_row.get_children():
		if action is Button and action.text == "Inspect": inspect = action
	var initial_hp: int = game.duel.enemy_hp
	await _tap(view, inspect)
	_check(game.duel.enemy_hp == initial_hp, "Solo inspect does not change HP.")
	await _tap(view, game.action_row.get_child(0) as Button)
	var retire: Button
	var attack: Button
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(2)
	for action in game.action_row.get_children():
		if action is Button:
			_check(bounds.encloses(action.get_global_rect()), "Legacy action '%s' fits: %s." % [action.text, str(view.size)])
			if action.text.begins_with("Retreat"):
				retire = action
			elif action.text == "Attack":
				attack = action
	_check(game.actor_sprite.get_global_rect().end.y <= game._legacy_dialogue_frame().get_global_rect().position.y, "Solo sprite is above the restored action panel.")
	var hp: int = game.duel.enemy_hp
	await _tap(view, attack)
	_check(game.duel.enemy_hp < hp or not game.hunt_mode, "A real attack click still deals hunt damage.")
	retire = null
	for action in game.action_row.get_children():
		if action is Button and action.text.begins_with("Retreat"):
			retire = action
			break
	await _tap(view, retire)
	_check(not game.hunt_mode and not game.actor_sprite.has_meta(&"legacy_ground_offsets"),
		"Exiting the legacy hunt restores the inherited sprite anchors.")


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for dims in [Vector2i(1280,720), Vector2i(360,640), Vector2i(818,360)]:
		var view := SubViewport.new()
		view.size = dims
		root.add_child(view)
		var game = Game.instantiate()
		view.add_child(game)
		await _settle()
		_layout(game, ["haniel"], ["wild_boar"])
		await _settle()
		_check_field(view, game, "%s solo" % str(dims))
		await _click_target(view, game)
		_layout(game, ["haniel","asmodeus","alric"], ["bandit_thug","bandit_heavy","bandit_veteran"])
		await _settle()
		_check_field(view, game, "%s 3 vs 3" % str(dims))
		_layout(game, ["haniel","asmodeus","alric"], ["cliffside_wyvern"])
		await _settle()
		_check_field(view, game, "%s wyvern" % str(dims))
		var wyvern := game.find_child("BattlerSprite_cliffside_wyvern", true, false) as TextureRect
		game._set_wyvern_pose(wyvern, "grounded")
		await _settle()
		_check_field(view, game, "%s grounded wyvern" % str(dims))
		await _check_legacy_hunt(view, game)
		view.free()
	print("GROUNDED FORMATION failures: ", failures)
	quit(int(failures > 0))
