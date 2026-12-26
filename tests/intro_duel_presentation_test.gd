extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Content := preload("res://scripts/core/content_store.gd")
const Duel := preload("res://scripts/core/episode_zero_duel.gd")
const Art := preload("res://scripts/core/first_duel_stage.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _layout() -> void:
	await process_frame
	await process_frame
	await process_frame


func _click(view: SubViewport, button: Button) -> void:
	for pressed in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = button.get_global_rect().get_center()
		mouse.global_position = mouse.position
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		mouse.pressed = pressed
		view.push_input(mouse, true)


func _until_idle(game: Node, limit: int = 2500) -> void:
	var until := Time.get_ticks_msec() + limit
	while game.get("busy_animating") and Time.get_ticks_msec() < until:
		await process_frame
	await _layout()


func _exercise(size: Vector2i, hero: String) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	game.set("story_mode", true)
	(game.get("frontend") as Control).hide()
	var enemy := "Asmodeus" if hero == "Haniel" else "Haniel"
	var hero_id := hero.to_lower()
	var enemy_id := enemy.to_lower()
	var move_id := "heavenpiercer" if hero == "Haniel" else "obsidian_cataclysm"
	game.call("_start_battle", hero, enemy)
	await _layout()
	var stage := game.find_child("FirstDuelStage", true, false) as Control
	_expect(stage != null and stage.is_visible_in_tree(), "First Duel draws its own arena at %s." % size)
	if stage == null:
		view.free()
		return
	var old_faces: Control = game.get("portraits")
	var old_stage: Control = game.get("pixel_layer")
	_expect(not old_faces.visible and not old_stage.visible, "Legacy portrait cards and duplicate sprites are hidden during the duel.")
	var left := stage.find_child("IntroDuelSprite_" + hero_id, true, false) as TextureRect
	var right := stage.find_child("IntroDuelSprite_" + enemy_id, true, false) as TextureRect
	var hero_bar := stage.find_child("IntroDuelHP_" + hero_id, true, false) as ProgressBar
	var enemy_bar := stage.find_child("IntroDuelHP_" + enemy_id, true, false) as ProgressBar
	_expect(left != null and right != null and not left.flip_h and right.flip_h,
		"Both characters' in-game sprites face one another in either POV.")
	if left == null or right == null or hero_bar == null or enemy_bar == null:
		_expect(false, "One of the new battlers or its HP bar is missing.")
		view.free()
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
	for node in [left, right, hero_bar, enemy_bar]:
		_expect(bounds.encloses(node.get_global_rect()), "%s is entirely on screen: %s." % [node.name, node.get_global_rect()])
	for i in [0, 1]:
		var sprite: TextureRect = [left, right][i]
		var hp: ProgressBar = [hero_bar, enemy_bar][i]
		var berth := sprite.get_parent() as Control
		_expect(absf(berth.get_global_rect().get_center().x - hp.get_global_rect().get_center().x) < 3.0,
			"The small HP gauge is centered above its own fighter's slot, even as the art moves.")
		_expect(hp.get_global_rect().end.y <= berth.get_global_rect().position.y + 4.0
			and hp.size.x < 145.0 and hp.size.y <= 5.0, "HP sits directly overhead without stealing the combat area.")
	var row: HBoxContainer = game.get("action_row")
	for child in row.get_children():
		_expect(bounds.encloses(child.get_global_rect()), "Command is clickable at %s." % size)
	var model: RefCounted = game.get("duel")
	var comparison := Duel.new()
	comparison.setup(Content.load_character(hero_id), Content.load_character(enemy_id), game.get("selected_profile"))
	var expected := comparison.take_turn(move_id)
	_click(view, row.get_child(1))
	_expect(int(model.enemy_hp) == int(expected["enemy_hp"]) and int(model.player_hp) == int(expected["player_hp"]),
		"Running the visual battle uses the Episode Zero encounter rules.")
	_expect(left.texture != null and left.texture.resource_path.ends_with(hero_id + "_ready.png"),
		"The wind-up starts in the authored anticipation frame before the cast.")
	var wait_pose := Time.get_ticks_msec() + 500
	while left.texture != null and not left.texture.resource_path.ends_with(hero_id + "_cast.png") and Time.get_ticks_msec() < wait_pose:
		await process_frame
	_expect(left.texture != null and left.texture.resource_path.ends_with(hero_id + "_cast.png"),
		"The selected signature move uses its new cast pose from the live scene.")
	_expect(stage.find_child("IntroDuelImpact", true, false) != null, "The impact is staged during the windup.")
	var reply_seen := false
	var recovery_seen := false
	var receiver_skid := false
	var reply_deadline := Time.get_ticks_msec() + 1400
	while game.get("busy_animating") and Time.get_ticks_msec() < reply_deadline:
		reply_seen = reply_seen or (right.texture != null and right.texture.resource_path.ends_with(enemy_id + "_cast.png"))
		recovery_seen = recovery_seen or (left.texture != null and left.texture.resource_path.ends_with(hero_id + "_recover.png"))
		receiver_skid = receiver_skid or (right.has_meta(&"intro_recoil") and right.position.x >= 7.0)
		await process_frame
	_expect(reply_seen, "The opponent's real response switches to its own attack frame.")
	_expect(recovery_seen, "The fighter follows through in an authored recovery frame before returning idle.")
	_expect(receiver_skid, "The target visibly staggers away from the hit.")
	_expect((left.material as ShaderMaterial).get_shader_parameter("is_wing") == (hero_id == "haniel"),
		"Each lead uses different idle deformation without changing their reference art.")
	await _until_idle(game)
	_expect(left.texture != null and left.texture.resource_path.ends_with(hero_id + "_idle.png"),
		"The fighter returns to their opening idle frame.")
	_expect(roundi(enemy_bar.value) == model.enemy_hp and roundi(hero_bar.value) == model.player_hp,
		"The compact health display reflects the real turn results.")
	if size.x > 1000 or hero_id == "asmodeus":
		_click(view, row.get_child(0))
		var dash := stage.find_children("*", "Node2D", true, false).any(func(node: Node):
			return str(node.name).begins_with("CombatMoveTrail") and str(node.get("style")) == "duel_dash")
		_expect(dash, "A basic Attack has a separate dash trail.")
		var furthest := 0.0
		var deadline := Time.get_ticks_msec() + 460
		while Time.get_ticks_msec() < deadline and game.get("busy_animating"):
			furthest = maxf(furthest, left.position.x)
			await process_frame
		_expect(furthest >= stage.size.x * 0.24, "The normal attack crosses much of the arena, independently of the action buttons.")
		await _until_idle(game)
		_expect(not left.has_meta(&"intro_motion") and not left.has_meta(&"intro_recoil"),
			"The dash and any counter-hit skid both settle before commands return.")
		# Sample the largest legal idle sway too; runner cadence must not
		# be able to tip this assertion over an arbitrary 5 px cutoff.
		var idle_allowance := 5.2 if hero_id == "asmodeus" else 2.5
		stage.set("phase", (TAU + PI * 0.5 - (1.7 if hero_id == "asmodeus" else 0.0)) / 1.5)
		stage.call("_process", 0.0)
		_expect(absf(left.position.x) <= idle_allowance, "Dash returns to the original visual slot.")
	if size.x > 1000:
		model.enemy_hp = 1
		game.call("_update_hp")
		var music = game.get_node_or_null("BattleMusic")
		_expect(music != null and music.has_method("stop_immediate"), "Live music director exists.")
		_click(view, row.get_child(1))
		await _layout()
		var cutin := game.get_node_or_null("EpisodeZeroClash") as Control
		var skip := cutin.get_node_or_null("SkipClash") as Button if cutin != null else null
		_expect(skip != null and game.get("busy_animating"), "Final attack opens a skippable clash, not a knockout.")
		_expect(left.is_visible_in_tree() and right.is_visible_in_tree(), "Neither lead disappears from the duel on the final attack.")
		if skip != null:
			_click(view, skip)
		var coda_deadline := Time.get_ticks_msec() + 1200
		while is_instance_valid(stage) and stage.get_node_or_null("DuelStormFade") == null and Time.get_ticks_msec() < coda_deadline:
			await process_frame
		_expect(is_instance_valid(stage) and stage.get_node_or_null("DuelStormFade") != null and game.get("busy_animating"),
			"Final hit leaves a distinct storm beat before the cave.")
		await process_frame
		var quiet: bool = music != null and music.music_key.is_empty() and not music.music_players[0].playing and not music.music_players[1].playing
		_expect(quiet and is_instance_valid(stage) and stage.get_node_or_null("CombatSfx_duel_storm") != null,
			"Clash ends the optional music and starts the original storm effect.")
		await _until_idle(game)
		_expect(game.find_child("FirstDuelStage", true, false) == null, "Finishing the duel removes all its visual layers.")
		_expect((game.get("message") as Label).text.contains("damp cave"), "Story continuation is still the canonical cave ending.")
	else:
		_click(view, row.get_child(3))
		game.call("_show_menu")
		await _layout()
		_expect(not is_instance_valid(stage) and not game.get("busy_animating"), "Exit during support cancels the old duel presentation.")
	view.free()
	await process_frame


func _compact_entry() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(420, 380)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.call("_show_love_extras")
	# Scrollable title menus keep both choices reachable on a short device.
	game.call("_choose_fighter")
	await _layout()
	var choice := game.find_child("IntroChoose_asmodeus", true, false) as Button
	if choice == null:
		_expect(false, "The new narrow fighter picker can select Asmodeus.")
		view.free()
		return
	_click(view, choice)
	await _layout()
	var normal := game.find_child("IntroDifficulty_normal", true, false) as Button
	if normal == null:
		_expect(false, "Normal difficulty is available in the compact picker.")
		view.free()
		return
	_click(view, normal)
	await _layout()
	_expect(game.find_child("FirstDuelStage", true, false) != null and game.get("fighter") == "Asmodeus",
		"Mobile interaction reaches the correct duel using the real menu callbacks.")
	view.free()
	await process_frame


func _exercise_log() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(390, 380)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	game.set("story_mode", true)
	(game.get("frontend") as Control).hide()
	game.call("_start_battle", "Haniel", "Asmodeus")
	await _layout()
	var source := game.get("message") as Label
	var commands := game.get("action_row") as HBoxContainer
	source.text = "Opening shot. " + "Haniel draws her bow. ".repeat(10) + "\nThe test transcript ends here."
	await _layout()
	var open_log := game.find_child("FirstDuelLog", true, false) as Control
	var page := open_log.get_node("FirstDuelLogText") as Label
	var next := game.find_child("FirstDuelLogNext", true, false) as Button
	var original := page.text
	_expect(not source.is_visible_in_tree() and next.is_visible_in_tree(),
		"The long combat transcript exposes page controls instead of a scrollbar.")
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.0)
	_expect(bounds.encloses(next.get_global_rect()) and bounds.encloses(commands.get_global_rect()),
		"Paging and all combat buttons fit the narrow view at once.")
	_click(view, next)
	await _layout()
	_expect(page.text != original, "The real Next tap opens the subsequent log page.")
	for i in range(16):
		if next.disabled:
			break
		_click(view, next)
		await process_frame
	_expect(next.disabled and page.text.ends_with("ends here."),
		"All the transcript text is available through discrete pages.")
	view.size = Vector2i(1280, 720)
	await _layout()
	_expect(not source.is_visible_in_tree() and commands.get_global_rect().end.y <= 720.5,
		"Rotating to PC width does not reveal a second log or hide the attack row.")
	game.call("_clear_intro_duel")
	await _layout()
	_expect(game.find_child("FirstDuelLog", true, false) == null and source.visible,
		"Leaving the duel restores the canonical story label for the next scene.")
	view.free()
	await process_frame


func _loss_clash() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(360, 700)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	game.set("story_mode", true)
	(game.get("frontend") as Control).hide()
	var preference := "paleverse/accessibility/reduced_motion"
	var previous: Variant = ProjectSettings.get_setting(preference, false)
	ProjectSettings.set_setting(preference, true)
	game.call("_start_battle", "Asmodeus", "Haniel")
	await _layout()
	var trial = game.get("duel")
	trial.player_hp = 1
	var moves := game.get("action_row") as HBoxContainer
	for child in moves.get_children():
		_expect(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.0).encloses(child.get_global_rect()),
			"All four commands fit a narrow portrait screen.")
	_click(view, moves.get_child(0))
	await _layout()
	var clash := game.get_node_or_null("EpisodeZeroClash") as Control
	_expect(clash != null and clash.get("reduced_motion") and trial.ended and not trial.won,
		"A defeat uses the same reduced-motion clash without reversing the result.")
	if clash != null:
		var skip := clash.get_node("SkipClash") as Button
		_expect(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(skip.get_global_rect()), "Skip stays reachable on a phone.")
		_click(view, skip)
	await _until_idle(game)
	_expect(game.find_child("FirstDuelStage", true, false) == null, "Loss safely clears the stage.")
	_expect((game.get("message") as Label).text.contains("damp cave"), "A loss also preserves the canonical cave transition.")
	ProjectSettings.set_setting(preference, previous)
	view.free()
	await process_frame


func _reduced_motion_turn() -> void:
	# Open Episode Zero the same way as a player, then verify that the
	# accessibility setting affects regular turns, not only the final cut-in.
	var view := SubViewport.new()
	view.size = Vector2i(420, 780)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	game.set("story_mode", true)
	(game.get("frontend") as Control).hide()
	var preference := "paleverse/accessibility/reduced_motion"
	var previous: Variant = ProjectSettings.get_setting(preference, false)
	ProjectSettings.set_setting(preference, true)
	game.call("_start_battle", "Asmodeus", "Haniel")
	await _layout()
	var stage := game.find_child("FirstDuelStage", true, false) as Control
	var left := stage.find_child("IntroDuelSprite_asmodeus", true, false) as TextureRect
	var right := stage.find_child("IntroDuelSprite_haniel", true, false) as TextureRect
	var duel: RefCounted = game.get("duel")
	var hp_before := int(duel.enemy_hp)
	var row := game.get("action_row") as HBoxContainer
	_click(view, row.get_child(0))
	_expect(int(duel.enemy_hp) < hp_before, "Reduced-motion attack still deals actual damage.")
	var still := true
	var feedback := false
	var deadline := Time.get_ticks_msec() + 2400
	while game.get("busy_animating") and Time.get_ticks_msec() < deadline:
		if not is_instance_valid(left) or not is_instance_valid(right):
			still = false
			break
		for sprite in [left, right]:
			still = still and sprite.position.is_equal_approx(Vector2.ZERO) and is_zero_approx(sprite.rotation) and sprite.scale.is_equal_approx(Vector2.ONE) and not sprite.has_meta(&"intro_motion")
		feedback = feedback or stage.find_child("IntroDuelDelta", true, false) != null
		await process_frame
	_expect(still, "Reduced-motion intro fighters stay still during regular moves and counters.")
	_expect(feedback, "Fixed-position damage numbers remain visible.")
	await _until_idle(game)
	_expect(not game.get("busy_animating"), "Reduced-motion fighter can take the next turn.")
	ProjectSettings.set_setting(preference, previous)
	view.free()
	await process_frame


func _run() -> void:
	for id in ["asmodeus", "haniel"]:
		for pose in ["idle", "cast"]:
			var path: String = Art.ArtRoot + id + "_" + pose + ".png"
			var texture := load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
			_expect(texture != null and texture.get_size() == Vector2(256, 256), "Missing or mis-sized intro sprite: " + path)
	await _compact_entry()
	await _exercise_log()
	await _exercise(Vector2i(1280, 720), "Haniel")
	await _exercise(Vector2i(858, 380), "Asmodeus")
	await _exercise(Vector2i(420, 380), "Haniel")
	await _reduced_motion_turn()
	await _loss_clash()
	# Let the mixer retire the last effect after the stage has been freed.
	await create_timer(0.48).timeout
	if failures == 0:
		print("First Duel presentation: PASS (sprite size and facing, actual combat, HP, cave outcome, cleanup).")
	quit(1 if failures > 0 else 0)
