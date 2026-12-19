extends SceneTree
## Exercise actual Godot mouse input, not direct target signal emission.
const Game = preload("res://scenes/prototype_story_v26.tscn")
const Save = preload("res://scripts/core/save_store.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	if not condition:
		failures.append(reason)
		push_error(reason)


func _click(viewport: Viewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		viewport.push_input(event, true)


func _button(game: Node, id: String) -> Button:
	return game.get("frontend_body").find_child(id, true, false) as Button


func _ready_game(viewport: SubViewport) -> Node:
	var game := Game.instantiate()
	viewport.add_child(game)
	game.set("party_disable_disk_writes", true)
	var save := Save.new_save()
	save["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16,
		"party": {"active": ["asmodeus", "haniel", "alric"]},
		"progression": {"alric": {"hp": 40, "max_hp": 124, "level": 4}},
		"training": {"haniel": {"learned": ["angelic_ward"]}},
		"inventory": {"starter_granted": true, "backpack": {}, "slots": {"haniel": ["herbal_poultice", "", ""]}}
	}}
	game.set("save_data", save)
	game.call("_party_battle_start", "forest_clearing")
	return game


func _rect(game: Node, id: String) -> Rect2:
	var control := game.get("frontend_body").find_child(id, true, false) as Control
	_check(control != null, id + " exists.")
	return control.get_global_rect() if control != null else Rect2()


func _attack_case(viewport: SubViewport, index: int) -> void:
	var game := _ready_game(viewport)
	game.call("_party_battle_pick_target", "divine_arrow")
	await process_frame
	await process_frame
	var viewport_bounds := Rect2(Vector2.ZERO, Vector2(viewport.size))
	var left := _rect(game, "EnemyBattler_0")
	var right := _rect(game, "EnemyBattler_1")
	var hit_zero := _rect(game, "CombatSpriteTarget_Enemy_0")
	var hit_one := _rect(game, "CombatSpriteTarget_Enemy_1")
	_check(viewport_bounds.encloses(left) and viewport_bounds.encloses(right), "Enemy sprites fit inside the desktop viewport.")
	_check(not left.intersects(right) and not hit_zero.intersects(hit_one), "Enemy sprites and mouse targets do not overlap.")
	_check(not left.intersects(_rect(game, "EnemyWing")), "The enemy HUD does not cover the left sprite.")
	var other := 1 - index
	var engine: Variant = game.get("party_battle")
	var initial := int(engine.enemies[index]["hp"])
	var untouched := int(engine.enemies[other]["hp"])
	# Near the lower edge where the old row's second button stole this click.
	var hit := hit_zero if index == 0 else hit_one
	_click(viewport, hit.position + Vector2(hit.size.x / 2.0, hit.size.y - 13.0))
	await process_frame
	_check(int(engine.enemies[index]["hp"]) < initial and int(engine.enemies[other]["hp"]) == untouched,
		"Mouse clicking enemy %d only damages that enemy." % index)
	var sprite := game.get("frontend_body").find_child("EnemyBattler_" + str(index), true, false) as Control
	var popup := sprite.find_child("CombatFloatingValue", true, false) as Label
	_check(popup != null and popup.position.y < 0 and popup.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Damage text floats above its sprite, outside the clickable layer.")
	game.free()


func _ally_case(viewport: SubViewport) -> void:
	var game := _ready_game(viewport)
	game.call("_party_battle_food_targets", 0)
	await process_frame
	await process_frame
	var ally0 := _rect(game, "AllyBattler_0")
	var ally1 := _rect(game, "AllyBattler_1")
	var ally2 := _rect(game, "AllyBattler_2")
	_check(not ally0.intersects(ally1) and not ally0.intersects(ally2) and not ally1.intersects(ally2), "Three active ally sprites are independently visible.")
	_check(not ally0.intersects(_rect(game, "AllyWing")), "The ally HUD does not cover the right sprite.")
	var target := _button(game, "CombatSpriteTarget_Ally_2")
	_check(target != null and _button(game, "PartyTarget_Ally_2") != null, "A wounded third ally is selectable by sprite and fallback card.")
	_check(_button(game, "CombatSpriteTarget_Ally_0") == null, "A full-health ally does not receive an item hitbox.")
	var engine: Variant = game.get("party_battle")
	var hp := int(engine.allies[2]["hp"])
	if target != null:
		_click(viewport, target.get_global_rect().get_center())
	await process_frame
	_check(int(engine.allies[2]["hp"]) == hp + 28, "The mouse-selected ally receives the poultice.")
	_check(game.get("save_data")["campaigns"]["love_beyond"]["inventory"]["slots"]["haniel"][0] == "herbal_poultice",
		"Practice still does not spend the equipped item in the save.")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use a disposable XDG_DATA_HOME for combat pointer tests.")
		quit(1)
		return
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var viewport := SubViewport.new()
		viewport.size = resolution
		root.add_child(viewport)
		await _attack_case(viewport, 0)
		await _attack_case(viewport, 1)
		await _ally_case(viewport)
		viewport.free()
	if failures.is_empty():
		print("COMBAT POINTER PASS: independent targets, real enemy/ally clicks, HUD clearance and floating feedback at both desktop sizes.")
	quit(0 if failures.is_empty() else 1)
