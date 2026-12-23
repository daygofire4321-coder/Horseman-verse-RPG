extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Motion := preload("res://scripts/core/combat_pose_fx.gd")
const Save := preload("res://scripts/core/save_store.gd")
const Store := preload("res://scripts/core/content_store.gd")

var failed := 0

func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed += 1


func _node(game: Node, name: String) -> Node:
	return game.get("frontend_body").find_child(name, true, false)


func _wait_visible(fx: Node2D, timeout_ms: int) -> bool:
	var until := Time.get_ticks_msec() + timeout_ms
	while is_instance_valid(fx) and Time.get_ticks_msec() < until:
		if fx.visible and fx.modulate.a > 0.0:
			return true
		await process_frame
	return false


func _start(game: Node, party: Array, training: Dictionary) -> RefCounted:
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 17,
		"party": {"active": party}, "training": training}
	game.set("save_data", save)
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_party_battle_start", "cliffside_alley")
	return game.get("party_battle")


func _test_ricochet(game: Node, training: Dictionary) -> void:
	var fight := _start(game, ["joren", "haniel", "asmodeus"], training)
	var hp_second := int(fight.enemies[1]["hp"])
	game.call("_party_battle_use", "ricochet", 0)
	var first := _node(game, "EnemyBattler_0")
	var second := _node(game, "EnemyBattler_1")
	var primary := first.find_child("CombatMoveGlyph", true, false) as Node2D
	var spill := second.find_child("CombatMoveSpill", true, false) as Node2D
	_check(int(fight.enemies[1]["hp"]) == hp_second - 7, "Splash damage is still synchronous.")
	_check(first.find_child("CombatMoveTrail", true, false) != null and second.find_child("CombatMoveTrail", true, false) != null,
		"Ricochet launches one trail toward the target, then bounces toward the actual splash foe.")
	if primary == null or spill == null:
		_check(false, "Ricochet is missing a hit cue.")
		return
	_check(primary.get("glyph") == "ricochet" and spill.get("glyph") == "ricochet", "Ricochet has its own stone-and-ring effect.")
	_check(await _wait_visible(primary, 950), "First ricochet impact appears.")
	_check(is_instance_valid(spill) and spill.modulate.a == 0.0, "Secondary impact should not appear before the stone bounces.")
	_check(await _wait_visible(spill, 950), "The splash target's impact follows the bounce.")
	# Hit both targets, then leave before the trails fade. The scene should
	# own every tween, so no FX can leak into the menu or a future battle.
	game.call("_show_menu")
	await process_frame
	await process_frame
	_check(not is_instance_valid(primary) and not is_instance_valid(spill), "Leaving combat cancels live effects.")


func _test_support(game: Node, training: Dictionary) -> void:
	var fight := _start(game, ["haniel", "asmodeus", "alric"], training)
	fight.allies[1]["hp"] = int(fight.allies[1]["max_hp"]) - 35
	var original := int(fight.allies[1]["hp"])
	game.call("_party_battle_use", "angelic_ward", 1)
	_check(int(fight.allies[1]["ward"]) == 60 and int(fight.allies[1]["hp"]) == original, "Ward still shields without healing.")
	var face := _node(game, "AllyBattler_1")
	var shield := face.find_child("CombatMoveGlyph", true, false)
	_check(shield != null and shield.get("glyph") == "ward", "Shield draws on the recipient, not the caster.")
	fight = _start(game, ["haniel", "asmodeus", "alric"], training)
	fight.allies[1]["hp"] = int(fight.allies[1]["max_hp"]) - 35
	original = int(fight.allies[1]["hp"])
	game.call("_party_battle_use", "mercy_light", 1)
	_check(int(fight.allies[1]["hp"]) > original, "Mercy still heals immediately.")
	face = _node(game, "AllyBattler_1")
	var heal := face.find_child("CombatMoveGlyph", true, false)
	_check(heal != null and heal.get("glyph") == "mercy", "Mercy draws rising heal sparks, distinct from a shield.")
	var haniel := _node(game, "BattlerSprite_haniel") as TextureRect
	_check(haniel != null and haniel.texture != null and haniel.texture.resource_path.ends_with("haniel_healing_windup.png"),
		"Haniel uses her original design in a dedicated open-hand healing pose.")



func _test_impact_hold(game: Node, training: Dictionary) -> void:
	var fight := _start(game, ["asmodeus", "haniel", "alric"], training)
	var frame := _node(game, "EnemyBattler_0") as Control
	var hp := int(fight.enemies[0]["hp"])
	var speed := Engine.time_scale
	for style in ["hammer", "ice", "arrow"]:
		Motion._impact(frame, style, Color.WHITE, 0.0, false, "Timing_" + style)
		var fx := frame.find_child("Timing_" + style, true, false)
		var hold := float(fx.get_meta(&"impact_hold", -1.0)) if fx != null else -1.0
		_check(hold == (0.0 if style == "arrow" else Motion.HEAVY_HOLD), "%s uses the intended visual-only timing." % style)
	_check(Engine.time_scale == speed and int(fight.enemies[0]["hp"]) == hp,
		"Visual-only hit-stop cannot touch the game clock or the battle model.")


func _test_new_choreography(game: Node, training: Dictionary) -> void:
	var fight := _start(game, ["azazel", "azrael", "haniel"], training)
	fight.order.erase("azazel")
	fight.order.push_front("azazel")
	var old_hp := int(fight.enemies[0]["hp"])
	game.call("_party_battle_use", "crimson_seal", 0)
	var from := _node(game, "AllyBattler_0") as Control
	var to := _node(game, "EnemyBattler_0") as Control
	var anticipation := from.find_child("CombatMoveWindup", true, false) as Node2D
	var seal := to.find_child("CombatMoveGlyph", true, false) as Node2D
	var trail := to.find_child("CombatMoveTrail", true, false) as Node2D
	_check(anticipation != null and bool(anticipation.get("windup")), "The caster has a dedicated anticipation beat.")
	_check(trail != null and seal != null and seal.get("detail") == "crimson_seal", "Crimson Seal carries its own projectile and seal choreography.")
	_check(int(fight.enemies[0]["hp"]) < old_hp, "Animation does not delay damage resolution.")
	if seal != null:
		_check(seal.modulate.a == 0.0, "Impact waits for the projectile.")
		_check(await _wait_visible(seal, 1000), "The new impact takes over after launch.")
	game.call("_show_menu")
	await process_frame
	await process_frame
	_check(not is_instance_valid(seal) and not is_instance_valid(trail), "Leaving during follow-through releases all effect nodes.")


func _test_hellfire_pose(game: Node, training: Dictionary) -> void:
	var fight := _start(game, ["asmodeus", "haniel", "alric"], training)
	fight.order.erase("asmodeus")
	fight.order.push_front("asmodeus")
	game.call("_party_battle_use", "hellfire_ember", 0)
	var sprite := _node(game, "BattlerSprite_asmodeus") as TextureRect
	_check(sprite != null and sprite.texture != null and sprite.texture.resource_path.ends_with("asmodeus_hellfire_windup.png"),
		"Hellfire has its own stance instead of borrowing an ice pose.")
	if sprite == null:
		return
	var until := Time.get_ticks_msec() + 1100
	var changed := false
	while Time.get_ticks_msec() < until and is_instance_valid(sprite):
		if sprite.texture != null and sprite.texture.resource_path.ends_with("asmodeus_hellfire_attack.png"):
			changed = true
			break
		await process_frame
	_check(changed, "Asmodeus moves from a low windup to his open-palm release frame.")


func _test_reduced_motion(game: Node, training: Dictionary) -> void:
	var setting := "paleverse/accessibility/reduced_motion"
	var old: Variant = ProjectSettings.get_setting(setting, null)
	ProjectSettings.set_setting(setting, true)
	var fight := _start(game, ["asmodeus", "haniel", "alric"], training)
	fight.order.erase("asmodeus")
	fight.order.push_front("asmodeus")
	var before := int(fight.enemies[0]["hp"])
	game.call("_party_battle_use", "black_ice_lance", 0)
	var actor := _node(game, "AllyBattler_0")
	var enemy := _node(game, "EnemyBattler_0")
	var impact := enemy.find_child("CombatMoveGlyph", true, false)
	_check(actor.find_child("CombatMoveWindup", true, false) == null, "Reduced motion suppresses anticipation particles.")
	_check(enemy.find_child("CombatMoveTrail", true, false) == null and impact != null and bool(impact.get("reduced")),
		"Reduced motion keeps a stationary impact cue with no projectile sweep.")
	_check(int(fight.enemies[0]["hp"]) < before, "Reduced-motion presentation leaves damage unchanged.")
	ProjectSettings.set_setting(setting, old)


func _run() -> void:
	var training: Dictionary = {}
	var paths: Dictionary = Store.read_dictionary("res://data/training/love_beyond.json")["paths"]
	var count := 0
	for id in paths:
		var learned: Array = []
		for move in paths[id]:
			var move_id := str(move["id"])
			learned.append(move_id)
			count += 1
			_check(Motion.STYLES.get(id, {}).has(move_id), "Unmapped technique: " + move_id)
		for move in Store.load_character(id).get("moves", []):
			_check(Motion.STYLES.get(id, {}).has(move["id"]), "Unmapped starter move: " + str(move["id"]))
		training[id] = {"points": 0, "learned": learned}
	_check(count == 29 and Motion.STYLES["joren"]["sling_attack"][0] == "sling", "All 29 learned moves and Joren’s starter sling need art.")
	for size in [Vector2i(1280, 720), Vector2i(420, 780)]:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var game := Game.instantiate()
		viewport.add_child(game)
		await _test_ricochet(game, training)
		_test_support(game, training)
		_test_impact_hold(game, training)
		await _test_new_choreography(game, training)
		await _test_hellfire_pose(game, training)
		_test_reduced_motion(game, training)
		viewport.free()
		await process_frame
	if failed == 0:
		print("Technique VFX: PASS (starter and learned catalog, true splash targets and timing, ward vs heal, cleanup).")
	quit(0 if failed == 0 else 1)
