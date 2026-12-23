extends SceneTree
const SaveStore := preload("res://scripts/core/save_store.gd")
const Story := preload("res://scenes/prototype_story_v29.tscn")

const EXPECTED := {
	"10/palace_stair/0": "palace_stair",
	"10/azrael_chamber/0": "azrael_bound",
	"15/cave_capture/5": "cave_gravity",
	"16/call_azazel/6": "azazel_arrives",
	"16/tower_standoff/4": "tower_defiance",
	"16/tower_standoff/20": "tower_embrace",
	"17/heaven_office_confrontation/16": "office_clash",
	"17/heaven_bridge_duel/5": "bridge_fracture",
	"17/heaven_banquet_duel/2": "banquet_collision",
	"17/heaven_father_rises/1": "father_intervention",
	"17/father_speaks/13": "father_rises",
}

const ENVIRONMENT_ONLY := {
	"12/forest_overhear/0": "forest_overlook",
	"12/forest_overhear/6": "forest_overlook",
	"14/walk_toren_home/0": "cliffside_streets",
	"14/shopping_walk/0": "cliffside_streets",
	"17/heaven_banquet_duel/11": "father_wall_reveal",
	"17/heaven_father_rises/0": "father_wall_reveal",
	"17/heaven_father_rises/2": "father_chamber",
}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var completed := 0
	var failures := _check_catalog()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(420, 780)
	root.add_child(viewport)
	for key in EXPECTED:
		var stage: String = EXPECTED[key]
		var texture_path := "res://assets/love_beyond/curated_chapters/arc1_continuation/" + stage + ".webp"
		if not ResourceLoader.exists(texture_path):
			push_error("Missing required plate for " + key)
			failures += 1
			continue
		var save := SaveStore.new_save()
		var part := int(key.get_slice("/",0))
		save["campaigns"]["love_beyond"] = {
			"opening_parts_completed": part - 1, "arc1_continuation_checkpoint": key,
		}
		if not SaveStore.write_save(save):
			quit(3)
			return
		var game := Story.instantiate()
		viewport.add_child(game)
		game.call("_show_love_campaign")
		var button := game.get("frontend_body").find_child("ArcOneContinueStory", true, false) as Button
		if button == null:
			push_error("No Continue button: " + key)
			failures += 1
			game.free()
			continue
		button.pressed.emit()
		var idx := int(game.get("event_index"))
		var beat: Dictionary = game.get("story_events")[idx]
		var tex: TextureRect = game.get("scene_image")
		var state: Dictionary = game.call("_portrait_state_at", idx)
		var illustration := game.find_child("AuthoredStoryIllustration", true, false) as TextureRect
		var shown := illustration if stage != "palace_stair" else tex
		if str(beat.get("arc_key")) != key or shown == null or not shown.is_visible_in_tree() or shown.texture == null or shown.texture.resource_path != texture_path:
			push_error("Wrong loaded asset for " + key + " expected " + texture_path)
			failures += 1
		if stage != "palace_stair" and (state.get("left") != "" or state.get("right") != "" or state.get("active") != ""
				or illustration == null or illustration.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				or tex.texture == null or tex.texture.resource_path == texture_path):
			push_error("Cinematic cast/foreground fit not respected at " + key)
			failures += 1
		game.call("_arc_bookmark_and_exit")
		if tex.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_COVERED or (illustration != null and illustration.is_visible_in_tree()):
			push_error("Fit leaked from cinematics to campaign after " + key)
			failures += 1
		completed += 1
		game.free()
	viewport.free()
	failures += await _check_environment_backdrops()
	failures += await _check_outing_and_battle()
	print("Arc 1 visuals: %s (%d images loaded via playtest Continue button)" % ["PASS" if failures == 0 and completed == EXPECTED.size() else "FAIL", completed])
	quit(0 if failures == 0 and completed == EXPECTED.size() else 1)


func _check_environment_backdrops() -> int:
	var failures := 0
	for dims in [Vector2i(360, 640), Vector2i(740, 360), Vector2i(1280, 720)]:
		var view := SubViewport.new()
		view.size = dims
		root.add_child(view)
		var game := Story.instantiate()
		view.add_child(game)
		await process_frame
		for key in ENVIRONMENT_ONLY:
			var save := SaveStore.new_save()
			save["campaigns"]["love_beyond"] = {
				"opening_parts_completed": int(key.get_slice("/", 0)) - 1,
				"arc1_continuation_checkpoint": key,
			}
			if not SaveStore.write_save(save):
				failures += 1
				continue
			game.set("save_data", save)
			game.call("_show_love_campaign")
			var button := game.get("frontend_body").find_child("ArcOneContinueStory", true, false) as Button
			if button == null:
				failures += 1
				continue
			button.pressed.emit()
			await process_frame
			var tex: TextureRect = game.get("scene_image")
			var expected: String = ENVIRONMENT_ONLY[key] + ".webp"
			if tex.texture == null or tex.texture.resource_path.get_file() != expected or tex.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_COVERED:
				push_error("Missing environment-only backdrop %s (%s) at %s" % [expected, key, dims])
				failures += 1
		view.free()
	return failures


func _check_catalog() -> int:
	var failures := 0
	var visuals: Dictionary = preload("res://scripts/core/content_store.gd").read_dictionary("res://data/exploration/visuals.json")
	var events: Dictionary = preload("res://scripts/core/content_store.gd").read_dictionary("res://data/exploration/love_beyond.json")
	for region in ["forest", "cliffside", "homestead", "followups"]:
		for event in events[region]:
			if not visuals["plates"].has(event["id"]):
				push_error("Missing visual map for " + event["id"])
				failures += 1
	for layer in ["plates", "later_waves", "inserts"]:
		for file in visuals[layer].values():
			if not ResourceLoader.exists("res://assets/love_beyond/field_outings/" + file, "Texture2D"):
				push_error("Missing outing art " + file)
				failures += 1
	for variants in visuals.get("inserts_by_pov", {}).values():
		for file in variants.values():
			if not ResourceLoader.exists("res://assets/love_beyond/field_outings/" + file, "Texture2D"):
				push_error("Missing POV outing art " + file)
				failures += 1
	for file in ["00_cliffside_lure", "01_cliffside_alric_braces", "02_cliffside_aftermath"]:
		if not ResourceLoader.exists("res://assets/love_beyond/curated_chapters/part_06/" + file + ".webp", "Texture2D"):
			push_error("Missing Part 6 cutscene plate " + file)
			failures += 1
	return failures


func _check_outing_and_battle() -> int:
	var failures := 0
	var viewport := SubViewport.new()
	viewport.size = Vector2i(420, 780)
	root.add_child(viewport)
	var game := Story.instantiate()
	viewport.add_child(game)
	var fixture := SaveStore.new_save()
	fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 16,
		"party": {"active": ["haniel", "asmodeus", "alric"]}}
	game.set("save_data", fixture)
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_take_interlude_action", "explore")
	var body: Control = game.get("frontend_body")
	var action := body.find_child("FieldStory_field_edge", true, false) as Button
	if action == null:
		push_error("Could not open Homestead Field Edge.")
		failures += 1
	else:
		action.pressed.emit()
		var scene: TextureRect = game.get("scene_image")
		if not scene.texture.resource_path.ends_with("homestead_creek_bank.webp"):
			push_error("Field Edge does not use the new backdrop.")
			failures += 1
	game.call("_party_battle_start", "forest_clearing")
	var fight: RefCounted = game.get("party_battle")
	if fight == null:
		push_error("Could not start UI regression battle.")
		viewport.free()
		return failures + 1
	game.call("_party_battle_pick_target", "divine_arrow")
	await process_frame
	await process_frame
	var target := body.find_child("CombatSpriteTarget_Enemy_0", true, false) as Control
	var glyph := body.find_child("PolishTargetRing", true, false) as Control
	if target == null or glyph == null or glyph.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		push_error("Target rings and existing target buttons must coexist.")
		failures += 1
	else:
		var hp := int(fight.enemies[0]["hp"])
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = target.get_global_rect().get_center()
			click.global_position = click.position
			click.button_index = MOUSE_BUTTON_LEFT
			click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			click.pressed = down
			viewport.push_input(click, true)
		if int(fight.enemies[0]["hp"]) >= hp:
			push_error("A new visual swallowed a combat pointer event.")
			failures += 1
		var combat_fx := body.find_child("CombatMoveGlyph", true, false)
		if combat_fx == null:
			push_error("Accepted attack did not draw the technique FX.")
			failures += 1
	viewport.free()
	return failures
