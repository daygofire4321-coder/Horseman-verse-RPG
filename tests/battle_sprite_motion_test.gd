extends SceneTree
## Exercises the same scene opened by F5, including real viewport input.
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Motion := preload("res://scripts/core/combat_pose_fx.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1


func _posename(sprite: TextureRect) -> String:
	return sprite.texture.resource_path.get_file() if is_instance_valid(sprite) and sprite.texture != null else ""


func _wait_pose(sprite: TextureRect, name: String, limit_ms: int) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while is_instance_valid(sprite) and Time.get_ticks_msec() < until:
		if _posename(sprite) == name:
			return true
		await process_frame
	return false


func _click(viewport: SubViewport, point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		viewport.push_input(event, true)


func _layout() -> void:
	await process_frame
	await process_frame


func _exercise(size: Vector2i, exit_mid_move: bool) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var game := Game.instantiate()
	viewport.add_child(game)
	var fixture := Save.new_save()
	fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 16,
		"party": {"active": ["haniel", "asmodeus", "alric"]}}
	game.set("save_data", fixture)
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_party_battle_start", "forest_clearing")
	var fight: RefCounted = game.get("party_battle")
	var body: Control = game.get("frontend_body")
	game.call("_party_battle_pick_target", "divine_arrow")
	await _layout()
	# Redraw the actual target menus after a live resize.
	viewport.size = size + Vector2i(20, 0)
	game.call("_party_battle_pick_target", "divine_arrow")
	await _layout()
	var target := body.find_child("CombatSpriteTarget_Enemy_0", true, false) as Control
	var haniel := body.find_child("BattlerSprite_haniel", true, false) as TextureRect
	var asmo := body.find_child("BattlerSprite_asmodeus", true, false) as TextureRect
	if not is_instance_valid(target) or not is_instance_valid(haniel) or not is_instance_valid(asmo):
		_expect(false, "Could not locate live battle art and target at %s." % size)
		viewport.free()
		return
	var original := _posename(haniel)
	var initial_rect := haniel.get_global_rect()
	var click_rect := target.get_global_rect()
	var hp := int(fight.enemies[0]["hp"])
	var untargeted_hp := int(fight.enemies[1]["hp"]) if fight.enemies.size() > 1 else -1
	var round_before := [fight.round_number, fight.cursor]
	if not exit_mid_move:
		_expect(await _wait_pose(asmo, "asmodeus_idle_alt.png", 2300), "Asmodeus's alternate idle appears.")
		_expect(_posename(haniel) != "haniel_idle_alt.png", "Fighters do not breathe in lockstep.")
		_expect(await _wait_pose(haniel, "haniel_idle_alt.png", 1400), "Haniel's alternate idle appears.")
		_expect(target.get_global_rect().is_equal_approx(click_rect), "Idle changed the target hitbox.")
		_expect(haniel.get_global_rect().is_equal_approx(initial_rect), "Idle changed sprite geometry.")
		_expect(await _wait_pose(haniel, original, 1700), "Idle returns to the existing base.")
	_expect(round_before == [fight.round_number, fight.cursor], "Idle or resizing changed the turn.")
	game.call("_party_battle_use", "divine_arrow", -200)
	_expect(round_before == [fight.round_number, fight.cursor], "Bad target should not advance turn.")
	_expect(body.find_child("CombatMoveGlyph", true, false) == null, "Bad target animated a move.")
	# After the failed action Godot may recreate target UI, so re-open it.
	game.call("_party_battle_pick_target", "divine_arrow")
	await _layout()
	target = body.find_child("CombatSpriteTarget_Enemy_0", true, false) as Control
	if target == null:
		_expect(false, "Target disappeared after rejected input.")
		viewport.free()
		return
	_click(viewport, target.get_global_rect().get_center())
	_expect(int(fight.enemies[0]["hp"]) < hp, "Damage is resolved synchronously on click.")
	if untargeted_hp >= 0:
		_expect(int(fight.enemies[1]["hp"]) == untargeted_hp, "Animation changed which enemy was targeted.")
	haniel = body.find_child("BattlerSprite_haniel", true, false) as TextureRect
	var glow := body.find_child("CombatMoveGlyph", true, false) as Node2D
	var windup_art := Motion._motion_frame("haniel", ["bow_ready", "ready", "windup"])
	var windup_name := windup_art.resource_path.get_file() if windup_art != null else "haniel_windup.png"
	_expect(_posename(haniel) == windup_name, "Click starts with the compatible windup art.")
	_expect(glow != null and is_zero_approx(glow.modulate.a), "Impact cue is mounted but not yet visible during windup.")
	if not exit_mid_move:
		var shot_art := Motion._motion_frame("haniel", ["bow", "release", "attack"])
		var shot_name := shot_art.resource_path.get_file() if shot_art != null else "haniel_attack.png"
		_expect(await _wait_pose(haniel, shot_name, 1000), "Windup leads to the authored bow release.")
		var trail := body.find_child("CombatMoveTrail", true, false) as Node2D
		_expect(trail != null and trail.visible, "Projectile is released with the strike.")
		_expect(is_instance_valid(glow) and glow.modulate.a == 0.0, "The hit waits for the projectile.")
		var limit := Time.get_ticks_msec() + 370
		while is_instance_valid(glow) and glow.modulate.a == 0.0 and Time.get_ticks_msec() < limit:
			await process_frame
		_expect(is_instance_valid(glow) and glow.modulate.a > 0.0, "The hit appears on arrival.")
		_expect(await _wait_pose(haniel, original, 950), "Strike goes back to recovery pose.")
		_expect(await _wait_pose(haniel, "haniel_idle_alt.png", 2600), "Idle resumes after recovery.")
		var stance := haniel.material as ShaderMaterial
		_expect(stance != null and stance.get_shader_parameter("party_pixels") == Vector2.ZERO,
			"The action offset clears without losing the idle stance.")
	viewport.free()
	await _layout()



func _hammer_footwork() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(818, 380)
	root.add_child(viewport)
	var game := Game.instantiate()
	viewport.add_child(game)
	var fixture := Save.new_save()
	fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 16,
		"party": {"active": ["haniel", "asmodeus", "alric"]}}
	game.set("save_data", fixture)
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_party_battle_start", "cliffside_alley")
	var fight: RefCounted = game.get("party_battle")
	fight.cursor = fight.order.find("alric")
	game.call("_party_battle_draw")
	await _layout()
	var hp := int(fight.enemies[0]["hp"])
	game.call("_party_battle_use", "hammer", 0)
	var body: Control = game.get("frontend_body")
	var alric := body.find_child("BattlerSprite_alric", true, false) as TextureRect
	_expect(alric != null and int(fight.enemies[0]["hp"]) < hp, "Hammer damage resolves before the presentation.")
	if alric != null:
		# The accepted turn rebuilds the dock; wait for containers to place
		# the new art, then compare the pinned rectangle through the motion.
		await _layout()
		await _layout()
		var origin := alric.get_global_rect()
		var reach := 0.0
		var pinned := true
		var deadline := Time.get_ticks_msec() + 550
		while Time.get_ticks_msec() < deadline:
			var material := alric.material as ShaderMaterial
			var travel: Variant = material.get_shader_parameter("party_pixels") if material != null else null
			if travel is Vector2:
				reach = maxf(reach, travel.x)
			pinned = pinned and alric.get_global_rect().is_equal_approx(origin)
			await process_frame
		_expect(pinned, "Hammer animation leaves its control in place.")
		_expect(reach > 48.0, "Alric crosses a visible part of the field to swing the hammer.")
		_expect((alric.material as ShaderMaterial).get_shader_parameter("party_pixels") == Vector2.ZERO,
			"Alric returns to his formation slot.")
	viewport.free()
	await _layout()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	for actor in Motion.FIGHTERS:
		var secret: bool = actor in ["uriel", "michael"]
		var poses: Array = ["idle", "attack"] if secret else ["windup", "idle_alt", "idle_base"]
		for pose in poses:
			var asset_root: String = "res://assets/sprites/secret/" if secret else Motion.ROOT
			var path: String = asset_root + actor + "_" + pose + ".png"
			var art: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
			_expect(art != null and art.get_size() == Vector2(204, 204),
				"Invalid 204×204 motion art for %s (%s)." % [actor, pose])
	await _exercise(Vector2i(420, 780), false)
	await _exercise(Vector2i(1280, 720), true)
	await _hammer_footwork()
	print("Party motion: %s (idle cadence, windup/strike/recovery, untouched turns and targets, mid-move exit)." % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
