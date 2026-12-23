extends "res://scripts/prototype_story_v17.gd"
## Prototype 018 — user-supplied transparent dialogue portraits plus
## facing battlefield sprites with HP/status panels on their own sides.
## Art is OPTIONAL. If the portrait ZIP is not installed, dialogue runs
## normally and no portrait texture is required.

const DIALOGUE_PORTRAITS_DATA := "res://data/portraits/love_beyond.json"

var portrait_catalog: Dictionary = {}
var dialogue_portrait_layer: Control = null
var dialogue_lower_spacer: Control = null
var portrait_left: TextureRect = null
var portrait_right: TextureRect = null
var last_portrait_speaker := ""


func _build_ui() -> void:
	super._build_ui()
	# The legacy face-card row used to reserve vertical space. Hiding it for
	# transparent portraits made the dialogue panel jump into the actors.
	# Reserve that space independently, pushing the text/buttons to the bottom.
	var dialogue_panel: Node = message.get_parent().get_parent()
	var stack: VBoxContainer = dialogue_panel.get_parent() as VBoxContainer
	dialogue_lower_spacer = Control.new()
	dialogue_lower_spacer.name = "DialogueLowerSpacer"
	dialogue_lower_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_lower_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(dialogue_lower_spacer)
	stack.move_child(dialogue_lower_spacer, dialogue_panel.get_index())
	dialogue_lower_spacer.hide()
	# The root scene order is background, darkening shade, then legacy UI.
	# Put the transparent full-height portraits ABOVE the backgrounds but
	# BELOW the existing dialogue box and advance/skip controls.
	dialogue_portrait_layer = Control.new()
	dialogue_portrait_layer.name = "DialoguePortraitLayer"
	dialogue_portrait_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue_portrait_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialogue_portrait_layer)
	move_child(dialogue_portrait_layer, scene_image.get_index() + 2)
	# Keep speaking faces away from the dialogue panel's central/lower area.
	portrait_left = _new_speaking_portrait("LeftSpeakingPortrait", 0.01, 0.35, false)
	portrait_right = _new_speaking_portrait("RightSpeakingPortrait", 0.65, 0.99, true)
	get_viewport().size_changed.connect(_layout_signing_portraits)
	dialogue_portrait_layer.hide()


func _new_speaking_portrait(node_name: String, start_x: float, end_x: float, flip: bool) -> TextureRect:
	var visual := TextureRect.new()
	visual.name = node_name
	visual.anchor_left = start_x
	visual.anchor_right = end_x
	# Dialogue takes the lower screen; never let tall portrait art compete
	# with the speech text or its advance controls.
	visual.anchor_top = 0.025
	visual.anchor_bottom = 0.67
	visual.offset_left = 0
	visual.offset_right = 0
	visual.offset_top = 0
	visual.offset_bottom = 0
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.flip_h = flip
	dialogue_portrait_layer.add_child(visual)
	visual.hide()
	return visual


func _load_portrait_catalog() -> void:
	if portrait_catalog.is_empty():
		portrait_catalog = ContentStore.read_dictionary(DIALOGUE_PORTRAITS_DATA)


func _portrait_speaker_id(speaker_text: String) -> String:
	_load_portrait_catalog()
	var uppercase := speaker_text.strip_edges().to_upper()
	for id in portrait_catalog.get("characters", {}):
		var data: Dictionary = portrait_catalog.get("characters", {}).get(id, {})
		for alias in data.get("aliases", []):
			if uppercase == str(alias).to_upper():
				return str(id)
	return ""


func _portrait_default(character_id: String) -> String:
	_load_portrait_catalog()
	var data: Dictionary = portrait_catalog.get("characters", {}).get(character_id, {})
	return str(data.get("default", "neutral"))


func _portrait_resource(character_id: String, expression: String) -> String:
	_load_portrait_catalog()
	var definition: Dictionary = portrait_catalog.get("characters", {}).get(character_id, {})
	var images: Dictionary = definition.get("expressions", {})
	var default_name := str(definition.get("default", "neutral"))
	var relative: String = str(images.get(expression, images.get(default_name, "")))
	if relative == "" or relative.begins_with("/") or relative.contains(".."):
		return ""
	return str(portrait_catalog.get("asset_root", "")) + relative


func _portrait_state_at(index: int) -> Dictionary:
	# Rebuild each scene state deterministically. This supports skipping,
	# chapter boundaries and continuing at mid-scene save checkpoints.
	_load_portrait_catalog()
	var left_id := "asmodeus"
	var right_id := "haniel"
	var expressions: Dictionary = {}
	for id in portrait_catalog.get("characters", {}):
		expressions[id] = _portrait_default(str(id))
	var active := ""
	if index < 0 or index >= story_events.size():
		return {"left":left_id, "right":right_id, "expressions":expressions, "active":active}
	for i in range(index + 1):
		var event: Dictionary = story_events[i]
		var kind := str(event.get("kind", ""))
		if kind == "title":
			left_id = "asmodeus"
			right_id = "haniel"
			for id in expressions:
				expressions[id] = _portrait_default(str(id))
		# Optional future scene overrides are supported without new code.
		if event.has("portrait_left"):
			left_id = str(event["portrait_left"])
		if event.has("portrait_right"):
			right_id = str(event["portrait_right"])
		var who := _portrait_speaker_id(str(event.get("speaker", "")))
		if who != "":
			var definition: Dictionary = portrait_catalog.get("characters", {}).get(who, {})
			if str(definition.get("default_side", "left")) == "right":
				right_id = who
			else:
				left_id = who
			var named := str(event.get("portrait_expression", ""))
			if named != "":
				expressions[who] = named
		if i == index:
			active = who if kind == "line" else ""
	return {"left":left_id, "right":right_id, "expressions":expressions, "active":active}


func _set_speaking_visual(rect: TextureRect, id: String, expression: String, speaking: bool) -> void:
	if not is_instance_valid(rect):
		return
	var path := _portrait_resource(id, expression)
	var tex: Texture2D = OptionalArt.texture(path)
	if tex == null:
		rect.texture = null
		rect.hide()
		return
	rect.texture = tex
	rect.set_meta("signing_fit", expression.begins_with("sign_"))
	_layout_signing_portrait(rect)
	rect.show()
	# Active speaker lights up; their companion remains present but muted.
	rect.modulate = Color(1.0, 1.0, 1.0, 0.95) if speaking else Color(0.60, 0.68, 0.81, 0.60)


func _layout_signing_portraits() -> void:
	_layout_signing_portrait(portrait_left)
	_layout_signing_portrait(portrait_right)


func _layout_signing_portrait(rect: TextureRect) -> void:
	if not is_instance_valid(rect):
		return
	# Short landscape dialogue retains its usual height (212 px in compact
	# view). Fit signing art above it, keeping an extra 8 px for breathing room.
	var height := get_viewport_rect().size.y
	var signing := bool(rect.get_meta("signing_fit", false))
	rect.anchor_bottom = clampf((height - 220.0) / height, 0.32, 0.67) if signing and height > 0.0 else 0.67


func _present_speakers(left_id: String, right_id: String, expressions: Dictionary, active_id: String) -> void:
	if not is_instance_valid(dialogue_portrait_layer):
		return
	_set_speaking_visual(portrait_left, left_id, str(expressions.get(left_id, _portrait_default(left_id))), active_id == left_id)
	_set_speaking_visual(portrait_right, right_id, str(expressions.get(right_id, _portrait_default(right_id))), active_id == right_id)
	last_portrait_speaker = active_id
	dialogue_portrait_layer.visible = portrait_left.visible or portrait_right.visible
	if is_instance_valid(dialogue_lower_spacer):
		dialogue_lower_spacer.show()


func _hide_speaking_portraits() -> void:
	if is_instance_valid(dialogue_portrait_layer):
		dialogue_portrait_layer.hide()
	if is_instance_valid(dialogue_lower_spacer):
		dialogue_lower_spacer.hide()


func _show_dialogue() -> void:
	super._show_dialogue()
	# The old 235x220 face cards were built for Prototype 001. The new
	# transparent speaker portraits replace them during opening dialogue.
	# Keep those cards available for the interactive duel's HP display.
	if is_instance_valid(portraits):
		portraits.hide()
	# The opening tutorial exists outside the six-part story-event stream.
	var actor := _portrait_speaker_id(str(speaker.text))
	var expressions := {"asmodeus":"neutral", "haniel":"neutral"}
	if actor == "asmodeus" and line_index > 0:
		expressions["asmodeus"] = "smile"
	# In the prologue duel Haniel stands on the left, Asmodeus on the right.
	_present_speakers("haniel", "asmodeus", expressions, actor)


func _choose_fighter() -> void:
	# The fighter-selection UI already has its own intentional character
	# choices, so don't also display the old oversized portrait row behind it.
	super._choose_fighter()
	if is_instance_valid(portraits):
		portraits.hide()


func _show_event() -> void:
	super._show_event()
	if not story_mode or bear_mode or bear_busy or hunt_mode or alley_mode or interlude_mode or battle_demo:
		_hide_speaking_portraits()
		return
	if event_index < 0 or event_index >= story_events.size():
		_hide_speaking_portraits()
		return
	var current: Dictionary = story_events[event_index]
	if str(current.get("kind", "")) != "line":
		_hide_speaking_portraits()
		return
	var state: Dictionary = _portrait_state_at(event_index)
	var expressions: Dictionary = state.get("expressions", {})
	var active := str(state.get("active", ""))
	# Apply signing art only to the actual signed line, never to later narration,
	# the listening portrait, or Haniel's internal thoughts.
	if active == "haniel" and str(current.get("speaker", "")).strip_edges().to_upper() == "HANIEL [SIGNING]":
		var named := str(current.get("portrait_expression", ""))
		var pose := "sign_neutral"
		if named in ["sad", "sign_sad"]:
			pose = "sign_sad"
		elif named == "sign_relieved":
			pose = "sign_relieved"
		elif named in ["smile", "sign_reassurance"]:
			pose = "sign_reassurance"
		elif named in ["mad", "sign_urgent"]:
			pose = "sign_urgent"
		expressions["haniel"] = pose
	else:
		# Explicit signing poses stored on prior authored lines must not carry over.
		if str(expressions.get("haniel", "")).begins_with("sign_"):
			expressions["haniel"] = _portrait_default("haniel")
	_present_speakers(str(state.get("left", "")), str(state.get("right", "")), expressions, active)


func _show_menu() -> void:
	_hide_speaking_portraits()
	super._show_menu()


func _prepare_campaign_screen() -> void:
	_hide_speaking_portraits()
	super._prepare_campaign_screen()


func _draw_interlude() -> void:
	_hide_speaking_portraits()
	super._draw_interlude()


func _party_panel(title_text: String, subtitle: String) -> VBoxContainer:
	_hide_speaking_portraits()
	return super._party_panel(title_text, subtitle)


func _draw_battle() -> void:
	_hide_speaking_portraits()
	# Prologue/quick-duel still uses the original HP bars and hit-effect
	# anchors. Restore those only for that actual duel (not dialogue).
	if is_instance_valid(portraits) and not bear_mode and not hunt_mode and not alley_mode and not battle_demo:
		portraits.show()
	super._draw_battle()


func _battle_panel(title_text: String) -> VBoxContainer:
	_hide_speaking_portraits()
	return super._battle_panel(title_text)


func _field_battler_sprite(parent: Control, id: String, index: int, enemy_side: bool, x: float, y: float) -> void:
	_read_pixel_data()
	var art_id := preload("res://scripts/core/episode_zero_forms.gd").base_form(id)
	var image_path := str(pixel_data.get("sprites", {}).get(art_id, ""))
	if id == "joren" and not enemy_side:
		image_path = "joren_idle.png"
	var path := AREA_ART_ROOT + image_path
	var frame := PanelContainer.new()
	frame.name = ("EnemyBattler_" if enemy_side else "AllyBattler_") + str(index)
	frame.position = Vector2(x, y)
	frame.custom_minimum_size = Vector2(118, 111)
	frame.size = Vector2(118, 111)
	var is_current := not enemy_side and str(party_battle.current_actor().get("id", "")) == id
	var border := HUD_RED if enemy_side else (HUD_GOLD if is_current else HUD_AQUA)
	frame.add_theme_stylebox_override("panel", _new_hud_box(0.12, border, 12))
	parent.add_child(frame)
	var image := TextureRect.new()
	image.name = "BattlerSprite_" + id
	image.custom_minimum_size = Vector2(108, 105)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Enemies face right, allied sprites face left toward one another.
	image.flip_h = not enemy_side
	if image_path != "" and ResourceLoader.exists(path):
		image.texture = load(path)
	frame.add_child(image)
	if image.texture == null:
		var fallback := Label.new()
		fallback.text = id.replace("_", " ").capitalize()
		fallback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(fallback)
	var effects := Control.new()
	effects.name = "BattlerEffects"
	effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(effects)
	var unit: Dictionary = {}
	var pool: Array = party_battle.enemies if enemy_side else party_battle.allies
	if index < pool.size():
		unit = pool[index]
	if int(unit.get("hp", 1)) <= 0:
		frame.modulate = Color(0.40, 0.40, 0.50, 0.55)


func _field_hp_card(parent: Node, member: Dictionary, index: int, enemy_side: bool) -> void:
	var card := PanelContainer.new()
	card.name = ("EnemyMini_" if enemy_side else "AllyMini_") + str(index)
	card.add_theme_stylebox_override("panel", _new_hud_box(
		0.86, Color(0.69, 0.36, 0.43, 0.76) if enemy_side else Color(0.38, 0.73, 0.78, 0.76), 9))
	card.custom_minimum_size = Vector2(201, 61)
	parent.add_child(card)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	card.add_child(info)
	var name_label := _front_label(info, str(member.get("name", "Enemy")), 12,
		HUD_RED if enemy_side else UI_ICE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compact_hp(info, int(member.get("hp", 0)), int(member.get("max_hp", 1)), enemy_side, 173)
	var status := "%d / %d HP" % [
		int(member.get("hp", 0)), int(member.get("max_hp", 1))]
	if not enemy_side and str(party_battle.current_actor().get("id", "")) == str(member.get("id", "")):
		status += "  ◈ TURN"
	if int(member.get("hp", 0)) <= 0:
		status += "  KO"
	_front_label(info, status, 11, UI_TEXT)


func _compact_battlefield(content: VBoxContainer) -> void:
	var stage := Control.new()
	stage.name = "BattlefieldStage"
	stage.custom_minimum_size.y = 266.0
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(stage)
	var battlers := Control.new()
	battlers.name = "FacingBattlers"
	battlers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battlers.size = Vector2(minf(620.0, get_viewport_rect().size.x - 82.0), 266.0)
	stage.add_child(battlers)
	for group in ["enemies", "allies"]:
		var enemy: bool = group == "enemies"
		var members: Array = party_battle.enemies if enemy else party_battle.allies
		var lane := battlers.size.x / maxf(1.0, float(members.size()))
		var top := 6.0 if enemy else 136.0
		for i in range(members.size()):
			var member: Dictionary = members[i]
			var left := lane * i + (lane - 88.2) / 2.0
			_field_battler_sprite(battlers, str(member["id"]), i, enemy, left, top)
			var frame := battlers.get_child(battlers.get_child_count() - 1) as PanelContainer
			frame.scale = Vector2(0.70, 0.70)
			var caption := _front_label(battlers, "%s\n%d / %d HP" % [
				str(member["name"]), int(member["hp"]), int(member["max_hp"])], 11, HUD_RED if enemy else UI_ICE)
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			caption.position = Vector2(lane * i + 2.0, top + 88.0)
			caption.size = Vector2(lane - 4.0, 40.0)


func _battle_roster_row(content: VBoxContainer) -> void:
	if _uses_compact_ui():
		_compact_battlefield(content)
		return
	# A genuine opposing battlefield instead of tiny sprites embedded
	# inside info cards. Enemies LEFT / allies RIGHT, with side HUDs.
	var stage := Control.new()
	stage.name = "BattlefieldStage"
	var row_count := maxi(party_battle.enemies.size(), party_battle.allies.size())
	var stage_height := maxf(252.0, 138.0 + (row_count - 1) * 66.0)
	stage.custom_minimum_size = Vector2(1040, stage_height)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(stage)
	var viewport_width := get_viewport_rect().size.x
	var stage_width: float = minf(1150.0, maxf(1040.0, viewport_width - 90.0))

	var left_info := VBoxContainer.new()
	left_info.name = "EnemyWing"
	left_info.position = Vector2(0, 4)
	left_info.size = Vector2(206, 224)
	left_info.add_theme_constant_override("separation", 6)
	stage.add_child(left_info)
	_front_label(left_info, "ENEMIES", 13, HUD_RED)
	for i in range(party_battle.enemies.size()):
		_field_hp_card(left_info, party_battle.enemies[i], i, true)

	var right_info := VBoxContainer.new()
	right_info.name = "AllyWing"
	right_info.position = Vector2(stage_width - 210, 4)
	right_info.size = Vector2(205, 224)
	right_info.add_theme_constant_override("separation", 5)
	stage.add_child(right_info)
	_front_label(right_info, "YOUR PARTY", 13, HUD_AQUA)
	for i in range(party_battle.allies.size()):
		_field_hp_card(right_info, party_battle.allies[i], i, false)

	var battlers := Control.new()
	battlers.name = "FacingBattlers"
	battlers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battlers.size = Vector2(stage_width, stage_height)
	stage.add_child(battlers)
	# Alternate between two lanes on each side. Adjacent vertical steps are
	# shorter than a sprite, so the horizontal gap must fit the full target,
	# plus the ally's attack lunge. Even rows still clear one another vertically.
	var outer_x := 216.0 + (stage_width - 1040.0) * 0.20
	var lane_gap := 162.0
	for i in range(party_battle.enemies.size()):
		var foe: Dictionary = party_battle.enemies[i]
		_field_battler_sprite(battlers, str(foe.get("id", "")), i, true,
			outer_x + float(i % 2) * lane_gap, 12.0 + float(i) * 66.0)
	for i in range(party_battle.allies.size()):
		var ally: Dictionary = party_battle.allies[i]
		_field_battler_sprite(battlers, str(ally.get("id", "")), i, false,
			stage_width - 126.0 - outer_x - float(i % 2) * lane_gap, 12.0 + float(i) * 66.0)


func _field_target_markers(enemy_side: bool, indices: Array) -> void:
	var battlers: Control = frontend_body.find_child("FacingBattlers", true, false) as Control
	if battlers == null:
		return
	for i in indices:
		var frame_name := ("EnemyBattler_" if enemy_side else "AllyBattler_") + str(i)
		var frame: PanelContainer = battlers.find_child(frame_name, false, false) as PanelContainer
		if frame == null:
			continue
		var marker := Label.new()
		marker.name = "FieldTarget_" + str(i)
		marker.text = "◆"
		marker.position = Vector2(39, -14)
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.custom_minimum_size.x = 30
		marker.add_theme_font_size_override("font_size", 25)
		marker.add_theme_color_override("font_color", HUD_GOLD)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.get_node("BattlerEffects").add_child(marker)


func _party_battle_pick_target(move_id: String) -> void:
	super._party_battle_pick_target(move_id)
	if party_battle == null or party_battle.finished:
		return
	var heal := false
	for raw in party_battle.current_moves():
		var move: Dictionary = raw
		if str(move.get("id", "")) == move_id:
			heal = str(move.get("kind", "")) == "heal"
			break
	_field_target_markers(not heal, party_battle.targets(move_id))


func _party_battle_food_targets(slot_index: int) -> void:
	super._party_battle_food_targets(slot_index)
	if party_battle != null and not party_battle.finished:
		_field_target_markers(false, party_battle.food_targets(slot_index))



func _show_love_extras() -> void:
	super._show_love_extras()
	var content: VBoxContainer = frontend_body.find_child("CampaignMenuContent", true, false) as VBoxContainer
	if content == null:
		return
	var check := _front_button(content, "CHECK INSTALLED STORY & PORTRAIT ART",
		_show_art_check, 44.0)
	check.name = "LoveArtCheck"
	for child in content.get_children():
		if child is Button and child.text == "BACK TO LOVE BEYOND":
			content.move_child(check, child.get_index())
			break


func _art_counts() -> Dictionary:
	_load_story_if_needed()
	_load_portrait_catalog()
	var scenes: Dictionary = {}
	for event_raw in story_events:
		var event: Dictionary = event_raw
		var relative := str(event.get("curated_image", ""))
		if relative != "":
			scenes[relative] = true
	var scene_found := 0
	for relative in scenes:
		if OptionalArt.available(CURATED_STORY_ROOT + str(relative)):
			scene_found += 1
	var portraits_found := 0
	var portraits_total := 0
	for raw_character in portrait_catalog.get("characters", {}):
		var definition: Dictionary = portrait_catalog.get("characters", {})[raw_character]
		var expressions: Dictionary = definition.get("expressions", {})
		for expression in expressions:
			portraits_total += 1
			var path := _portrait_resource(str(raw_character), str(expression))
			if OptionalArt.available(path):
				portraits_found += 1
	return {
		"chapters_found":scene_found, "chapters_total":scenes.size(),
		"portraits_found":portraits_found, "portraits_total":portraits_total
	}


func _show_art_check() -> void:
	var counts := _art_counts()
	var content := _title_panel("ART INSTALLATION CHECK",
		"Confirm that Godot can find the chapter illustrations and speaker portraits.")
	var chapter_count: int = int(counts.get("chapters_found", 0))
	var chapter_total: int = int(counts.get("chapters_total", 22))
	var portrait_count: int = int(counts.get("portraits_found", 0))
	var portrait_total: int = int(counts.get("portraits_total", 16))
	var chapter_good := chapter_count == chapter_total and chapter_total > 0
	var portrait_good := portrait_count == portrait_total and portrait_total > 0
	_front_label(content, "CHAPTER BACKGROUNDS: %d / %d FOUND" % [
		chapter_count, chapter_total], 19,
		HUD_AQUA if chapter_good else HUD_GOLD)
	_front_label(content, "SPEAKING PORTRAITS: %d / %d FOUND" % [
		portrait_count, portrait_total], 19,
		HUD_AQUA if portrait_good else HUD_GOLD)
	var instructions := "Installed! The next story scenes should use the selected images." if chapter_good and portrait_good else (
		"Missing assets: open the GitHub Desktop project folder in Explorer (it contains project.godot). " +
		"Copy the ASSETS folder from the combined art ZIP into that folder, merging with the existing assets. " +
		"Don't leave the ZIP in Downloads or extract it next to the project instead.")
	_front_label(content, instructions, 15, UI_TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_front_label(content, "Expected paths inside the Godot project:", 14, UI_ICE)
	_front_label(content,
		"assets/love_beyond/curated_chapters/part_01/01_cave_truce.webp", 13,
		Color(0.79, 0.84, 0.91)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_front_label(content,
		"assets/love_beyond/dialogue_portraits/haniel/neutral.webp", 13,
		Color(0.79, 0.84, 0.91)).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Visual previews confirm that the discovered files are actually
	# loadable pictures, not just filenames in the wrong format.
	var sample_background: Texture2D = OptionalArt.texture(
		CURATED_STORY_ROOT + "part_01/01_cave_truce.webp")
	if sample_background != null:
		var preview := TextureRect.new()
		preview.name = "ArtCheckChapterPreview"
		preview.texture = sample_background
		preview.custom_minimum_size = Vector2(300, 145)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		content.add_child(preview)
	var sample_portrait: Texture2D = OptionalArt.texture(_portrait_resource("haniel", "neutral"))
	if sample_portrait != null:
		var preview_portrait := TextureRect.new()
		preview_portrait.name = "ArtCheckPortraitPreview"
		preview_portrait.texture = sample_portrait
		preview_portrait.custom_minimum_size = Vector2(250, 180)
		preview_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		content.add_child(preview_portrait)
	_front_button(content, "RECHECK INSTALLED ART", _show_art_check, 44.0)
	_front_button(content, "BACK TO EXTRAS", _show_love_extras, 44.0)
