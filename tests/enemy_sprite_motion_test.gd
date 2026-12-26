extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Adventure := preload("res://scripts/core/field_adventure.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _sprite(game: Node, side: String, index: int, id: String) -> TextureRect:
	var body: Control = game.get("frontend_body")
	var frame := body.find_child(side + "Battler_" + str(index), true, false)
	return frame.get_node_or_null("BattlerSprite_" + id) as TextureRect if frame != null else null


func _visible_attack(sprite: TextureRect) -> bool:
	return is_instance_valid(sprite) and sprite.has_meta(&"enemy_motion_tween")


func _mouse_click(view: SubViewport, position: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = position
		click.global_position = position
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.pressed = pressed
		view.push_input(click, true)


func _test_party(game: Node, view: SubViewport) -> void:
	game.call("_party_battle_start", "cliffside_alley")
	var battle: RefCounted = game.get("party_battle")
	var body: Control = game.get("frontend_body")
	var first := _sprite(game, "Enemy", 0, "bandit_thug")
	var second := _sprite(game, "Enemy", 1, "bandit_thug")
	if first == null or second == null or first.material == null or second.material == null:
		_expect(false, "Both opponents have independent animated art.")
		return
	var first_mat := first.material as ShaderMaterial
	var second_mat := second.material as ShaderMaterial
	_expect(first_mat != second_mat and first_mat.get_shader_parameter("phase") != second_mat.get_shader_parameter("phase"),
		"Identical thugs should not breathe in sync.")
	for foe in battle.enemies:
		foe["hp"] = 250
		foe["max_hp"] = 250
	var initial: Dictionary = Adventure.capture(battle)
	_expect(not initial.has("last_enemy_strikes"), "The combat cues should not be saved.")
	var move_id := str(battle.current_moves()[0]["id"])
	game.call("_party_battle_use", move_id, 0)
	_expect(battle.last_enemy_strikes.is_empty(), "Enemies should wait for the end of the round.")
	_expect(not _visible_attack(_sprite(game, "Enemy", 0, "bandit_thug")), "Enemy anticipated its turn.")
	while battle.cursor < battle.order.size() - 1:
		game.call("_party_battle_use", str(battle.current_moves()[0]["id"]), 0)
	move_id = str(battle.current_moves()[0]["id"])
	game.call("_party_battle_pick_target", move_id)
	await process_frame
	await process_frame
	var target := body.find_child("CombatSpriteTarget_Enemy_1", true, false) as Control
	if target == null:
		_expect(false, "Tap target is missing at %s." % view.size)
		return
	var original_x := int(battle.enemies[0]["hp"])
	var original_y := int(battle.enemies[1]["hp"])
	_mouse_click(view, target.get_global_rect().get_center())
	_expect(int(battle.enemies[0]["hp"]) == original_x and int(battle.enemies[1]["hp"]) < original_y,
		"Click on the second opponent should hit only that opponent.")
	_expect(battle.last_enemy_strikes == [Vector2i(0, 0), Vector2i(1, 1)] and battle.round_number == 2,
		"Both identical foes should have distinct strikes in one synchronous enemy phase.")
	first = _sprite(game, "Enemy", 0, "bandit_thug")
	second = _sprite(game, "Enemy", 1, "bandit_thug")
	_expect(_visible_attack(first) and _visible_attack(second), "Both enemy counter animations should be scheduled.")
	for index in [0, 1]:
		var victim := body.find_child("AllyBattler_" + str(index), true, false)
		var hit := victim.find_child("EnemyMoveImpact", true, false) if victim != null else null
		_expect(hit != null and hit.get("glyph") == "knife", "Only the actual targets get the thugs’ knife impacts.")
	if first == null or second == null:
		return
	await process_frame
	var pinned_rect := first.get_global_rect()
	var mat := first.material as ShaderMaterial
	var maximum_travel := 0.0
	var saw_windup := false
	var saw_attack := false
	_expect(not first.flip_h, "A native left-facing thug must not be flipped away from the party.")
	var until := Time.get_ticks_msec() + 800
	while _visible_attack(first) and Time.get_ticks_msec() < until:
		var frame_key := first.texture.resource_path.get_file()
		saw_windup = saw_windup or frame_key == "bandit_knife_windup.png"
		saw_attack = saw_attack or frame_key == "bandit_knife_attack.png"
		_expect(not first.flip_h, "New thug frames keep facing the party.")
		var travel: Variant = mat.get_shader_parameter("travel")
		maximum_travel = maxf(maximum_travel, float(travel) if travel != null else 0.0)
		_expect(first.get_global_rect().is_equal_approx(pinned_rect), "Enemy motion moved a combat rectangle.")
		await process_frame
	_expect(maximum_travel > 18.0 and not _visible_attack(first) and is_zero_approx(float(mat.get_shader_parameter("travel"))),
		"An actual counter should wind up, shift the rendering, and settle back to idle.")
	_expect(saw_windup and saw_attack and first.texture.resource_path.ends_with("/bandit_knife.png"),
		"An actual counter plays the authored windup and strike, then restores the original idle frame.")
	var current: Dictionary = Adventure.capture(battle)
	game.call("_party_battle_use", str(battle.current_moves()[0]["id"]), -99)
	_expect(current["allies"] == battle.allies and int(current["cursor"]) == battle.cursor,
		"Rejected input should not change combat.")
	_expect(not _visible_attack(_sprite(game, "Enemy", 0, "bandit_thug")), "Rejected move replayed a previous counter.")
	battle.enemies[0]["scorch"] = 1
	battle.enemies[0]["hp"] = 1
	battle.cursor = battle.order.size() - 1
	game.call("_party_battle_use", str(battle.current_moves()[0]["id"]), 1)
	_expect(battle.last_enemy_strikes.size() == 1 and battle.last_enemy_strikes[0].x == 1, "A foe knocked out by scorch did not strike.")
	_expect(not _visible_attack(_sprite(game, "Enemy", 0, "bandit_thug"))
		and _visible_attack(_sprite(game, "Enemy", 1, "bandit_thug")), "A KO foe must not animate a counter.")
	var ko := body.find_child("EnemyBattler_0", true, false) as Control
	var card := body.find_child("EnemyOverhead_0", true, false) as Control
	var survivor := body.find_child("EnemyBattler_1", true, false) as Control
	_expect(card != null and not card.is_visible_in_tree(), "A KO foe never shows an overhead HP card.")
	_expect(ko != null and ko.mouse_filter == Control.MOUSE_FILTER_IGNORE, "A KO foe cannot intercept a tap while fading.")
	if ko != null and survivor != null:
		await process_frame
		await process_frame
		var hold_position := survivor.position
		await create_timer(1.18).timeout
		_expect(not ko.is_visible_in_tree(), "The defeated sprite vanishes after its finishing-hit feedback.")
		_expect(survivor.is_visible_in_tree() and survivor.position == hold_position,
			"The remaining target stays in its original position after the fall-away.")
		game.call("_party_battle_pick_target", str(battle.current_moves()[0]["id"]))
		await process_frame
		_expect(body.find_child("CombatSpriteTarget_Enemy_0", true, false) == null
			and body.find_child("CombatSpriteTarget_Enemy_1", true, false) != null, "Living target indices are preserved when a defeated foe is hidden.")
	Adventure.restore(battle, current)
	_expect(battle.last_enemy_strikes.is_empty(), "Restoring combat should never replay a transient cue.")


func _test_story_travel(sprite: TextureRect, minimum_step: float) -> void:
	await process_frame
	var original := sprite.get_global_rect()
	var material := sprite.material as ShaderMaterial
	_expect(material != null and _visible_attack(sprite), "Legacy animation was not queued.")
	if material == null:
		return
	var furthest := 0.0
	var deadline := Time.get_ticks_msec() + 750
	while _visible_attack(sprite) and Time.get_ticks_msec() < deadline:
		furthest = maxf(furthest, absf(float(material.get_shader_parameter("travel"))))
		_expect(original.is_equal_approx(sprite.get_global_rect()), "Legacy movement altered the stage layout.")
		await process_frame
	_expect(furthest >= minimum_step and not _visible_attack(sprite)
		and is_zero_approx(float(material.get_shader_parameter("travel"))),
		"Legacy move travels visibly and returns to its unchanged slot.")


func _run() -> void:
	for size in [Vector2i(1280, 720), Vector2i(420, 780)]:
		var view := SubViewport.new()
		view.size = size
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		var fixture := Save.new_save()
		fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 16,
			"party": {"active": ["haniel", "asmodeus", "alric"]}}
		game.set("save_data", fixture)
		game.set("party_disable_disk_writes", true)
		game.call("_enter_homestead", "haniel")
		await _test_party(game, view)
		game.call("_start_battle_preview")
		var enemy: TextureRect = game.get("enemy_sprite")
		_expect(enemy != null and enemy.has_meta(&"enemy_motion_style"), "Legacy boar stages get motion, too.")
		game.call("_preview_turn", "black_ice")
		var actor: TextureRect = game.get("actor_sprite")
		_expect(actor.has_meta(&"story_pose_tween"), "Legacy fighters use authored wind-up and attack frames, not just idle sprite movement.")
		_expect(_visible_attack(enemy) and _visible_attack(actor) and enemy.has_meta(&"story_stagger_tween"),
			"The preview should show a cast, stagger, and boar counter.")
		await _test_story_travel(enemy, 12.0)
		# Accessibility should stop hit displacement in the legacy story
		# stages as well as the enemy windup/idle animation.
		var preference := "paleverse/accessibility/reduced_motion"
		var previous: Variant = ProjectSettings.get_setting(preference, false)
		ProjectSettings.set_setting(preference, true)
		preload("res://scripts/core/enemy_sprite_motion.gd").stagger(enemy, 0.0, true)
		_expect(not enemy.has_meta(&"story_stagger_tween") and is_zero_approx(float((enemy.material as ShaderMaterial).get_shader_parameter("stagger"))), "Reduced-motion status has no hit displacement.")
		ProjectSettings.set_setting(preference, previous)
		game.call("_preview_turn", "attack")
		game.call("_exit_preview")
		_expect(not _visible_attack(enemy) and enemy.material == null, "Leaving the old stage must cancel the cue.")
		game.call("_enter_homestead", "asmodeus")
		game.call("_start_hunt")
		var hunt: RefCounted = game.get("duel")
		_expect(game.get("hunt_mode") and hunt != null, "The daily hunt uses the real campaign entry path.")
		if game.get("hunt_mode") and hunt != null:
			var prior_hunt_hp := int(hunt.enemy_hp)
			game.call("_hunt_turn", "attack")
			_expect(int(hunt.enemy_hp) < prior_hunt_hp and _visible_attack(actor) and _visible_attack(enemy),
				"Hunt damage resolves immediately while both visible sprites animate.")
			game.call("_retreat_balanced_hunt")
			_expect(not _visible_attack(actor) and actor.material == null and enemy.material == null,
				"Retreat cancels motion on both sides.")
		game.call("_start_bear_battle", {})
		_expect(enemy.get_meta(&"enemy_motion_style", "") == "bear", "The grizzly has its own lower, heavier charge.")
		game.call("_bear_turn", "ice_guard")
		_expect(_visible_attack(actor) and not enemy.has_meta(&"story_stagger_tween"), "Guard crouches the actor but does not damage the bear.")
		await _test_story_travel(enemy, 10.0)
		game.set("bear_mode", false)
		game.call("_start_alley_wave", 2, "cliffside_alley.jpg")
		var joren: TextureRect = game.get("joren_boss_sprite")
		var other: TextureRect = game.get("extra_thug_sprite")
		var wave: RefCounted = game.get("wave_engine")
		_expect(joren.get_meta(&"enemy_motion_style", "") == "ranged", "Boss Joren should have a short ranged windup.")
		wave.enemies[0]["hp"] = 1
		game.call("_alley_turn", "black_ice", 0)
		_expect(int(wave.enemies[0]["hp"]) == 0 and enemy.has_meta(&"story_ko_tween") and not _visible_attack(enemy),
			"A thug put out of the alley fight plays its fall-away but does not counter.")
		_expect(not wave.enemy_summary().contains("Thug 1:"), "The defeated thug is removed from the active HP summary.")
		_expect(_visible_attack(other) and _visible_attack(joren), "The other thug and Joren should counter.")
		var ally: TextureRect = game.get("ally_sprite")
		_expect(_visible_attack(ally) and other.has_meta(&"story_stagger_tween"), "Alric steps in to strike the actual surviving target.")
		_expect(not joren.has_meta(&"story_stagger_tween"), "A distant, undamaged Joren should not flinch.")
		await create_timer(0.65).timeout
		_expect(not enemy.visible and other.visible and joren.visible, "The defeated thug leaves its original slot without hiding survivors.")
		await process_frame
		game.call("_hide_pixel_stage")
		_expect(other.material == null and joren.material == null and ally.material == null,
			"Alley animation leaked into a story scene.")
		view.free()
		await process_frame
	# Let the mixer retire playback canceled by the immediate scene transitions.
	await create_timer(0.45).timeout
	if failures == 0:
		print("Enemy motion: PASS (duplicate foes, counters, KO, invalid input, desktop and compact targeting, old stage cleanup).")
	quit(0 if failures == 0 else 1)
