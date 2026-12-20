extends "res://scripts/prototype_story_v28.gd"
## Arc One art pass. Decorative controls never alter input, saves, or combat.

const POLISH_ICONS := "res://assets/love_beyond/ui_polish/"
const POLISH_OUTINGS := "res://assets/love_beyond/field_outings/"
const POLISH_CAST := "res://assets/love_beyond/pixel_battles/actions/"
const IntroDuelStage := preload("res://scripts/core/first_duel_stage.gd")
const CombatPoseFX := preload("res://scripts/core/combat_pose_fx.gd")
const EnemyMotion := preload("res://scripts/core/enemy_sprite_motion.gd")
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const CombatMotion := preload("res://scripts/core/battler_motion.gd")
const POLISH_DATA := "res://data/exploration/visuals.json"

var visual_catalog: Dictionary = {}
var visual_catalog_loaded := false
var _collect_move_overlays := false
var _move_overlays: Array = []
var _effects_percent := CombatAudio.DEFAULT_PERCENT
var _audio_save_timer: Timer
var _shallow_story_layout := false
var _story_log_scroll: ScrollContainer
var _original_story_box: StyleBoxFlat
var _small_story_box: StyleBoxFlat
var _intro_duel: IntroDuelStage
var _intro_move_id := ""


func _ready() -> void:
	_effects_percent = CombatAudio.saved_percent()
	CombatAudio.apply_percent(_effects_percent)
	super._ready()
	# Android runs with a 380-unit baseline, even in a very wide floating
	# game window. Width-only detection misses the old authored duel HUD.
	get_viewport().size_changed.connect(_fit_story_controls)
	haniel_hp.value_changed.connect(_refresh_intro_hp)
	asmodeus_hp.value_changed.connect(_refresh_intro_hp)
	_fit_story_controls()


func _fit_story_controls() -> void:
	var viewport := get_viewport_rect().size
	var compact := viewport.y < 520.0 or viewport.x < 690.0
	var short := viewport.y < 430.0
	_shallow_story_layout = compact
	if _intro_duel != null:
		_intro_duel.custom_minimum_size.y = 86.0 if short else (115.0 if compact else 195.0)
	var text_stack := speaker.get_parent() as VBoxContainer
	var panel := text_stack.get_parent() as PanelContainer
	var stack := portraits.get_parent() as VBoxContainer
	var edge := stack.get_parent() as MarginContainer
	if _original_story_box == null:
		_original_story_box = panel.get_theme_stylebox("panel") as StyleBoxFlat
		_small_story_box = _original_story_box.duplicate() as StyleBoxFlat
		_small_story_box.set_content_margin_all(8)
		_story_log_scroll = ScrollContainer.new()
		_story_log_scroll.name = "CompactStoryLog"
		_story_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_story_log_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		text_stack.add_child(_story_log_scroll)
		text_stack.move_child(_story_log_scroll, message.get_index())
		message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_log_scroll.visible = compact
	if compact and message.get_parent() != _story_log_scroll:
		message.reparent(_story_log_scroll, false)
	elif not compact and message.get_parent() != text_stack:
		message.reparent(text_stack, false)
		text_stack.move_child(message, action_row.get_index())
	for side in ["left", "top", "right", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, 8 if compact else 18)
	stack.add_theme_constant_override("separation", 5 if compact else 10)
	text_stack.add_theme_constant_override("separation", 4 if compact else 8)
	action_row.add_theme_constant_override("separation", 5 if compact else 8)
	panel.add_theme_stylebox_override("panel", _small_story_box if compact else _original_story_box)
	heading.add_theme_font_size_override("font_size", 20 if compact else 29)
	subheading.add_theme_font_size_override("font_size", 12 if compact else 15)
	subheading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	speaker.add_theme_font_size_override("font_size", 14 if compact else 18)
	message.add_theme_font_size_override("font_size", 15 if compact else 20)
	message.custom_minimum_size.y = 0.0 if compact else 74.0
	_story_log_scroll.custom_minimum_size.y = clampf(viewport.y * 0.17 - 6.0, 44.0, 116.0)
	# Compact portrait cards display faces and HP without reserving the same
	# vertical space as the desktop artwork. Keep the existing FX anchors.
	portraits.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if compact else Control.SIZE_EXPAND_FILL
	for hp in [haniel_hp, asmodeus_hp]:
		var column: VBoxContainer = hp.get_parent()
		var card := column.get_parent() as PanelContainer
		var picture := column.get_child(0) as TextureRect
		var name_label := column.get_child(1) as Label
		var hp_label := column.get_node("HPText") as Label
		var width := clampf(viewport.x * 0.29, 94.0, 174.0)
		card.custom_minimum_size = Vector2(width, 0) if compact else Vector2(235, 220)
		picture.custom_minimum_size = Vector2(width - 6.0, clampf(viewport.y * 0.15 - 4.0, 35.0, 57.0) if short else 92.0) if compact else Vector2(230, 145)
		column.add_theme_constant_override("separation", 3 if compact else 5)
		name_label.add_theme_font_size_override("font_size", 14 if compact else 20)
		hp_label.add_theme_font_size_override("font_size", 12 if compact else 16)
		hp.custom_minimum_size.y = 9.0 if compact else 14.0
	for control in action_row.get_children():
		if control is Button:
			_fit_story_button(control)
	# Refresh full-rect margins after a child minimum size was reduced.
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _fit_story_button(button: Button) -> void:
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _shallow_story_layout else TextServer.AUTOWRAP_OFF
	button.add_theme_font_size_override("font_size", 14 if _shallow_story_layout else 16)


func _button(label_text: String, callback: Callable) -> void:
	super._button(label_text, callback)
	_fit_story_button(action_row.get_child(action_row.get_child_count() - 1) as Button)


func _clear_buttons() -> void:
	super._clear_buttons()
	if is_instance_valid(_story_log_scroll):
		_story_log_scroll.scroll_vertical = 0


func _choose_fighter() -> void:
	if not _shallow_story_layout:
		super._choose_fighter()
		return
	var content := _title_panel("CHOOSE YOUR FIGHTER", "The First Duel  •  Choose whose side to play.")
	for fighter_info in [["Haniel", "Asmodeus", "Divine Arrow  •  Heal"], ["Asmodeus", "Haniel", "Black Ice  •  Ice Guard"]]:
		var selected := _front_button(content, "PLAY AS " + str(fighter_info[0]).to_upper(),
			Callable(self, "_show_difficulty_picker").bind(fighter_info[0], fighter_info[1]), 48.0)
		selected.name = "IntroChoose_" + str(fighter_info[0]).to_lower()
		_front_label(content, fighter_info[2], 14, UI_ICE)
	_front_button(content, "BACK TO TITLE", _show_menu, 44.0)


func _show_difficulty_picker(chosen: String, enemy_name: String) -> void:
	if not _shallow_story_layout:
		super._show_difficulty_picker(chosen, enemy_name)
		return
	var content := _title_panel("CHOOSE DIFFICULTY", "Fighting as %s  •  Your choice is remembered." % chosen)
	for profile in difficulty_data.get("profiles", []):
		var difficulty_id := str(profile.get("id", "normal"))
		var caption := "%s  ·  Enemy HP %d%%  ·  Damage %d%%" % [str(profile.get("name", "Normal")),
			roundi(float(profile.get("enemy_hp_multiplier", 1.0)) * 100.0),
			roundi(float(profile.get("enemy_damage_multiplier", 1.0)) * 100.0)]
		var button := _front_button(content, caption,
			Callable(self, "_begin_with_difficulty").bind(chosen, enemy_name, difficulty_id), 46.0)
		button.name = "IntroDifficulty_" + difficulty_id
	_front_button(content, "BACK TO FIGHTERS", _choose_fighter, 44.0)


func _show_campaign_select() -> void:
	super._show_campaign_select()
	var content := frontend_body.find_child("CampaignMenuContent", true, false)
	if content != null:
		var button := _front_button(content, "AUDIO SETTINGS", _show_audio_settings, 44.0)
		button.name = "OpenAudioSettings"


func _show_audio_settings() -> void:
	var content := _title_panel("AUDIO SETTINGS", "Combat effects have their own volume. Set it to zero to mute them.")
	var value := _front_label(content, "Sound effects: %d%%" % _effects_percent, 18, UI_TEXT)
	value.name = "EffectsVolumeLabel"
	var slider := HSlider.new()
	slider.name = "EffectsVolumeSlider"
	slider.custom_minimum_size.y = 46.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = _effects_percent
	content.add_child(slider)
	slider.value_changed.connect(_set_effects_volume.bind(value))
	var preview := _front_button(content, "PREVIEW: BLACK ICE", CombatAudio.play.bind(content, "ice"), 46.0)
	preview.name = "EffectsVolumePreview"
	var back := _front_button(content, "BACK TO CAMPAIGNS", _close_audio_settings, 46.0)
	back.name = "EffectsVolumeBack"


func _set_effects_volume(raw: float, value: Label) -> void:
	_effects_percent = clampi(roundi(raw), 0, 100)
	CombatAudio.apply_percent(_effects_percent)
	value.text = "Sound effects: %d%%" % _effects_percent
	if _audio_save_timer == null:
		_audio_save_timer = Timer.new()
		_audio_save_timer.one_shot = true
		_audio_save_timer.timeout.connect(_save_effects_volume)
		add_child(_audio_save_timer)
	_audio_save_timer.start(0.3)


func _save_effects_volume() -> void:
	CombatAudio.save_percent(_effects_percent)


func _close_audio_settings() -> void:
	if _audio_save_timer != null and not _audio_save_timer.is_stopped():
		_audio_save_timer.stop()
		_save_effects_volume()
	_show_campaign_select()



func _polish_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path, "Texture2D"):
		return null
	return load(path) as Texture2D


func _polish_icon(id: String) -> Texture2D:
	return _polish_texture(POLISH_ICONS + id + ".svg")


func _visuals() -> Dictionary:
	if not visual_catalog_loaded:
		visual_catalog = ContentStore.read_dictionary(POLISH_DATA)
		visual_catalog_loaded = true
	return visual_catalog


func _outing_texture(id: String, wave: int = 0) -> Texture2D:
	var catalog := _visuals()
	var file := str(catalog.get("plates", {}).get(id, ""))
	if wave > 0:
		file = str(catalog.get("later_waves", {}).get(id, file))
	if file.is_empty() or file.contains("/") or file.contains(".."):
		return null
	return _polish_texture(POLISH_OUTINGS + file)


func _apply_outing_art(id: String, wave: int = 0) -> void:
	var texture := _outing_texture(id, wave)
	if texture != null:
		scene_image.texture = texture
		scene_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _open_field_story(ticket: int, key: String) -> void:
	var previous := field_visit
	super._open_field_story(ticket, key)
	if field_visit != previous:
		_apply_outing_art(key)
		_outing_insert(key)


func _show_adventure_story(ticket: int, key: String) -> void:
	var previous := field_visit
	super._show_adventure_story(ticket, key)
	if field_visit != previous:
		_apply_outing_art(key)
		_outing_insert(key)


func _outing_insert(id: String) -> void:
	var catalog := _visuals()
	var pov := str(current_profile.get("pov", ""))
	var file := str(catalog.get("inserts_by_pov", {}).get(id, {}).get(pov,
		catalog.get("inserts", {}).get(id, "")))
	if file.is_empty() or file.contains("/") or file.contains(".."):
		return
	var image := _polish_texture(POLISH_OUTINGS + file)
	var button := frontend_body.find_child("AdventureBack", true, false) as Button
	if button == null:
		button = frontend_body.find_child("FieldBack", true, false) as Button
	if image == null or button == null:
		return
	var panel := button.get_parent()
	var view := _polish_badge(panel, "OutingArt", image, Vector2(112, 82))
	panel.move_child(view, mini(2, panel.get_child_count() - 1))


func _battle_roster_row(content: VBoxContainer) -> void:
	var stage := preload("res://scripts/core/party_field_layout.gd").new()
	stage.build(self, content, party_battle.allies, party_battle.enemies,
		str(party_battle.current_actor().get("id", "")))
	var panel := content.get_parent() as PanelContainer
	stage.bind_view(panel.get_parent() as ScrollContainer, panel, frontend_body)
	content.add_theme_constant_override("separation", 5)


func _battle_panel(title_text: String) -> VBoxContainer:
	var content := super._battle_panel(title_text)
	var duplicate := content.get_node_or_null("BattlePartyStatus") as Control
	if duplicate != null:
		duplicate.hide()
	return content


func _draw_command_dock(content: VBoxContainer, actor: Dictionary) -> void:
	super._draw_command_dock(content, actor)
	var dock := content.get_node_or_null("CombatCommandDock") as PanelContainer
	var log_box := content.get_node_or_null("CombatLogPanel") as Control
	if dock == null or log_box == null:
		return
	var commands := dock.find_child("CombatCategories", true, false) as VBoxContainer
	if commands != null:
		var status := commands.get_child(0) as Label
		status.name = "CombatTurnCue"
		var next: String = party_battle.next_ally_name()
		status.text = "%s's turn  ·  Next: %s" % [str(actor.get("name", "")), next if not next.is_empty() else "Enemies"]
		status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Put commands above the long battle log so the important taps are found
	# without scrolling through narration, especially in landscape.
	if _uses_compact_ui() or get_viewport_rect().size.y <= 510.0:
		content.move_child(dock, log_box.get_index())
		for panel in [dock, dock.find_child("CombatDetailPanel", true, false)]:
			var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			if style != null:
				style.set_content_margin_all(6.0)
				panel.add_theme_stylebox_override("panel", style)
		(dock.get_child(0) as BoxContainer).add_theme_constant_override("separation", 6)
	var stage := content.get_node_or_null("BattlefieldStage")
	if stage != null:
		stage.bind_dock(dock)


func _party_battle_draw() -> void:
	super._party_battle_draw()
	if adventure_battling and party_battle_active:
		var trip: Dictionary = _adventure_read().get("outing", {})
		_apply_outing_art(str(trip.get("entry", {}).get("id", "")), int(trip.get("wave", 0)))


func _adventure_break(trip: Dictionary) -> void:
	super._adventure_break(trip)
	_apply_outing_art(str(trip.get("entry", {}).get("id", "")), int(trip.get("wave", 0)))


func _portrait_state_at(index: int) -> Dictionary:
	var state := super._portrait_state_at(index)
	if index < 0 or index >= story_events.size():
		return state
	var beat: Dictionary = story_events[index]
	if bool(beat.get("visual_clean_plate", false)):
		return {"left": "", "right": "", "active": "", "expressions": {}}
	if str(beat.get("arc_key", "")).begins_with("17/heaven_father_rises/"):
		state["expressions"]["gabriel"] = "serious"
	return state


func _polish_badge(parent: Node, name_text: String, texture: Texture2D, bounds: Vector2) -> TextureRect:
	var visual := TextureRect.new()
	visual.name = name_text
	visual.texture = texture
	visual.custom_minimum_size = bounds
	visual.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	visual.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(visual)
	return visual


func _field_target_markers(enemy_side: bool, indices: Array) -> void:
	super._field_target_markers(enemy_side, indices)
	for i in indices:
		var frame_name := ("EnemyBattler_" if enemy_side else "AllyBattler_") + str(i)
		var frame := frontend_body.find_child(frame_name, true, false) as Control
		if frame == null:
			continue
		var effects := frame.get_node_or_null("BattlerEffects") as Control
		if effects == null:
			continue
		var marker := _polish_badge(effects, "PolishTargetRing", _polish_icon("target"), Vector2(30, 30))
		marker.position = Vector2(44, 74)
		var inherited := effects.get_node_or_null("FieldTarget_" + str(i)) as Control
		if inherited != null:
			inherited.hide()


func _field_battler_sprite(parent: Control, id: String, index: int, enemy_side: bool, x: float, y: float) -> void:
	super._field_battler_sprite(parent, id, index, enemy_side, x, y)
	var frame_name := ("EnemyBattler_" if enemy_side else "AllyBattler_") + str(index)
	var frame := parent.get_node_or_null(frame_name) as Control
	var pool: Array = party_battle.enemies if enemy_side else party_battle.allies
	if frame == null or index >= pool.size():
		return
	var unit: Dictionary = pool[index]
	if int(unit.get("hp", 0)) <= 0:
		CombatMotion.knock_out(frame, not enemy_side)
		return
	var effects := frame.get_node("BattlerEffects")
	var badges := HBoxContainer.new()
	badges.name = "CombatConditionBadges"
	badges.position = Vector2(5, 89)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_theme_constant_override("separation", 2)
	effects.add_child(badges)
	if bool(unit.get("guard", false)):
		_set_action_pose(frame, id, "guard")
		_polish_badge(badges, "Guard", _polish_icon("guard"), Vector2(19, 19))
	elif enemy_side:
		var sprite := frame.get_node_or_null("BattlerSprite_" + id) as TextureRect
		EnemyMotion.configure(sprite, id, index, 1.0)
	else:
		CombatPoseFX.start_idle(frame, id)
	if int(unit.get("ward", 0)) > 0:
		_polish_badge(badges, "Ward", _polish_icon("ward"), Vector2(19, 19))
	if int(unit.get("expose", 0)) > 0:
		_polish_badge(badges, "ArmorExposed", _polish_icon("expose"), Vector2(19, 19))
	if int(unit.get("weaken_percent", 0)) > 0:
		_polish_badge(badges, "Weaken", _polish_icon("weaken"), Vector2(19, 19))
	if int(unit.get("scorch", 0)) > 0:
		_polish_badge(badges, "Burn", _polish_icon("burn"), Vector2(19, 19))


func _combat_result_overlay(frame: PanelContainer, delta: int, is_enemy: bool) -> void:
	if frame == null or delta == 0:
		return
	if _collect_move_overlays:
		_move_overlays.append([frame, delta, is_enemy])
		return
	_show_combat_overlay(frame, delta, is_enemy)


func _show_combat_overlay(frame: PanelContainer, delta: int, is_enemy: bool) -> void:
	if not is_instance_valid(frame) or not frame.is_inside_tree():
		return
	super._combat_result_overlay(frame, delta, is_enemy)
	if frame == null or delta == 0:
		return
	var effects := frame.get_node_or_null("BattlerEffects") as Control
	if effects == null:
		return
	var number := effects.get_node_or_null("CombatFloatingValue") as Label
	if number != null:
		number.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.1, 0.95))
		number.add_theme_constant_override("outline_size", 6)
	var badge := _polish_badge(effects, "ResultSymbol", _polish_icon("heal" if delta > 0 else "hit"), Vector2(24, 24))
	badge.position = Vector2(3, 45)
	var tween := badge.create_tween().set_parallel()
	tween.tween_property(badge, "position:y", 9.0, 0.65)
	tween.tween_property(badge, "modulate:a", 0.0, 0.65)
	tween.chain().tween_callback(badge.queue_free)

func _set_action_pose(frame: Control, id: String, pose: String, seconds: float = 0.0) -> void:
	var sprite := frame.get_node_or_null("BattlerSprite_" + id) as TextureRect
	var asset := _polish_texture(POLISH_CAST + id + "_" + pose + ".png")
	if sprite == null or asset == null:
		return
	var previous := sprite.texture
	sprite.texture = asset
	if seconds > 0:
		var tween := sprite.create_tween()
		tween.tween_interval(seconds)
		tween.tween_callback(func():
			if sprite.texture == asset:
				sprite.texture = previous)


func _daily_add_action_card(grid: GridContainer, button: Button, id: String, number: int) -> void:
	super._daily_add_action_card(grid, button, id, number)
	var key := str({"hunt": "hunt", "train": "train", "gather": "supplies", "explore": "explore",
		"explore_safely": "explore", "rest": "heal", "craft": "weapon"}.get(id, ""))
	var icon := _polish_icon(key)
	var shell := grid.find_child("DailyBubbleIcon_" + id, true, false) as Control
	if icon == null or shell == null or shell.get_child_count() == 0:
		return
	var stamp := shell.get_child(0) as Control
	if stamp == null or stamp.get_child_count() == 0:
		return
	stamp.get_child(0).hide()
	_polish_badge(stamp, "ActivitySymbol", icon, Vector2(25, 25))


func _draw_interlude() -> void:
	super._draw_interlude()
	var meal := frontend_body.find_child("HouseholdShareMeal", true, false) as Button
	if meal != null:
		_button_polish_icon(meal, "food")
	var market := frontend_body.find_child("Daily_VisitMarket", true, false) as Button
	if market != null:
		_button_polish_icon(market, "market")


func _button_polish_icon(button: Button, key: String) -> void:
	var graphic := _polish_icon(key)
	if graphic == null:
		return
	button.icon = graphic
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _market_menu() -> void:
	super._market_menu()
	var sell := frontend_body.find_child("MarketSell", true, false) as Button
	if sell != null:
		_button_polish_icon(sell, "gold")


func _market_buy_menu(merchant_id: String) -> void:
	super._market_buy_menu(merchant_id)
	var merchant: Dictionary = economy_engine.merchant(merchant_id)
	for offer in merchant.get("offers", []):
		var id := str(offer.get("item_id", ""))
		var button := frontend_body.find_child("MarketBuy_" + id, true, false) as Button
		if button == null:
			continue
		var item: Dictionary = inventory_engine.definition(id)
		var slot := str(item.get("slot_type", ""))
		var key := "accessory"
		match slot:
			"focus": key = "focus"
			"armor": key = "armor"
			"tool_upgrade", "weapon": key = "weapon"
			"food": key = "food"
		if str(item.get("category", "")) == "consumable" and slot != "food":
			key = "heal"
		_button_polish_icon(button, key)



var sculpture_preview: TextureRect


func _show_event() -> void:
	if is_instance_valid(sculpture_preview):
		sculpture_preview.hide()
	scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	super._show_event()
	if not story_mode or event_index < 0 or event_index >= story_events.size():
		return
	var event: Dictionary = story_events[event_index]
	if bool(event.get("visual_clean_plate", false)) and _uses_compact_ui():
		scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _prepare_campaign_screen() -> void:
	if is_instance_valid(sculpture_preview):
		sculpture_preview.hide()
	scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	super._prepare_campaign_screen()


func _arc_interaction(beat: Dictionary, inspection: String = "") -> void:
	super._arc_interaction(beat, inspection)
	if str(beat.get("interaction", "")) != "buy_sculpture" or inspection.is_empty():
		return
	if not is_instance_valid(sculpture_preview):
		var tex := _polish_texture(ARC_BASE + "curated_chapters/arc1_continuation/gift_prop.webp")
		if tex == null:
			return
		sculpture_preview = _polish_badge(self, "SculptureInspectionProp", tex, Vector2.ZERO)
		move_child(sculpture_preview, dialogue_portrait_layer.get_index())
		sculpture_preview.anchor_left = 0.32
		sculpture_preview.anchor_right = 0.68
		sculpture_preview.anchor_top = 0.10
		sculpture_preview.anchor_bottom = 0.42
	sculpture_preview.show()


func _combat_actor_lunge(_id: String) -> void:
	# Prototype 021 moved the interactive panel. Frame swaps now provide
	# motion without displacing targets, condition badges, or focus.
	pass


func _party_battle_use(move_id: String, target_index: int) -> void:
	var engine: RefCounted = party_battle
	var move: Dictionary = {}
	var actor_id := ""
	var old := _party_enemy_checkpoint()
	var spill_index := -1
	if not old.is_empty():
		actor_id = str(engine.current_actor().get("id", ""))
		for candidate in engine.current_moves():
			if str(candidate.get("id", "")) == move_id:
				move = candidate
				break
		if int(move.get("splash", 0)) > 0:
			# First other living enemy before the action, just like the engine.
			# Post-turn HP may already include a KO or enemy-phase scorch.
			for index in range(engine.enemies.size()):
				if index != target_index and int(engine.enemies[index]["hp"]) > 0:
					spill_index = index
					break
	_move_overlays.clear()
	_collect_move_overlays = true
	super._party_battle_use(move_id, target_index)
	_collect_move_overlays = false
	var overlays := _move_overlays.duplicate()
	_move_overlays.clear()
	if move.is_empty() or not party_battle_active or party_battle != engine:
		return
	# Invalid/repeated actions and failed transactional saves do not play FX.
	if old == [engine.round_number, engine.cursor] and not engine.finished:
		return
	var actor_frame: Control
	for i in range(engine.allies.size()):
		if str(engine.allies[i].get("id", "")) == actor_id:
			actor_frame = frontend_body.find_child("AllyBattler_" + str(i), true, false) as Control
			break
	var kind := str(move.get("kind", ""))
	var recipient: Control = actor_frame
	if target_index >= 0:
		recipient = frontend_body.find_child(("EnemyBattler_" if kind == "damage" else "AllyBattler_") + str(target_index), true, false) as Control
	var spill := frontend_body.find_child("EnemyBattler_" + str(spill_index), true, false) as Control if spill_index >= 0 else null
	var impact_times := CombatPoseFX.play(actor_frame, recipient, actor_id, move_id, kind, move, spill)
	var reply_start := maxf(0.18, impact_times.y + 0.06)
	var reply_times: Dictionary = {}
	for strike: Vector2i in engine.last_enemy_strikes:
		var key := "AllyBattler_" + str(strike.y)
		if not reply_times.has(key):
			reply_times[key] = reply_start + 0.15
		reply_start += 0.105
	_play_party_enemy_replies(engine, old, maxf(0.18, impact_times.y + 0.06))
	for entry in overlays:
		var frame := entry[0] as PanelContainer
		if not is_instance_valid(frame) or not frame.is_inside_tree():
			continue
		var hit := impact_times.x
		if frame == spill:
			hit = impact_times.y
		elif not bool(entry[2]) and int(entry[1]) < 0:
			hit = float(reply_times.get(str(frame.name), hit))
		if hit <= 0.0:
			_show_combat_overlay(frame, entry[1], entry[2])
		else:
			var timing := frame.create_tween()
			timing.tween_interval(hit)
			timing.tween_callback(_show_combat_overlay.bind(frame, entry[1], entry[2]))


func _party_enemy_checkpoint() -> Array:
	return [party_battle.round_number, party_battle.cursor] if party_battle_active and party_battle != null and not party_battle.finished else []


func _play_party_enemy_replies(engine: RefCounted, old: Array, delay: float = 0.18) -> void:
	if old.is_empty() or not party_battle_active or party_battle != engine:
		return
	if not engine.finished and old == [engine.round_number, engine.cursor]:
		return
	for strike: Vector2i in engine.last_enemy_strikes:
		var index := strike.x
		var frame := frontend_body.find_child("EnemyBattler_" + str(index), true, false) as Control
		if frame == null:
			continue
		var foe: Dictionary = engine.enemies[index]
		var victim := frontend_body.find_child("AllyBattler_" + str(strike.y), true, false) as Control
		CombatPoseFX.party_enemy_reply(frame, victim, str(foe["id"]), delay)
		delay += 0.105


func _party_battle_use_food(slot_index: int, target_index: int) -> void:
	var engine: RefCounted = party_battle
	var old := _party_enemy_checkpoint()
	super._party_battle_use_food(slot_index, target_index)
	_play_party_enemy_replies(engine, old)


func _party_battle_switch(reserve_id: String) -> void:
	var engine: RefCounted = party_battle
	var old := _party_enemy_checkpoint()
	super._party_battle_switch(reserve_id)
	_play_party_enemy_replies(engine, old)


func _show_pixel_stage(area_id: String, actor_id: String, target_id: String, player_name: String, enemy_name: String) -> void:
	super._show_pixel_stage(area_id, actor_id, target_id, player_name, enemy_name)
	if area_id == "thundercloud" and actor_id in ["haniel", "asmodeus"] and target_id in ["haniel", "asmodeus"]:
		_show_intro_duel(actor_id, target_id)
	else:
		_clear_intro_duel()
		EnemyMotion.configure(actor_sprite, actor_id, 0, 1.0, true)
		EnemyMotion.configure(enemy_sprite, target_id, 0, -1.0, true)


func _hide_pixel_stage() -> void:
	_clear_intro_duel()
	for sprite in [actor_sprite, ally_sprite, enemy_sprite, extra_thug_sprite, joren_boss_sprite]:
		EnemyMotion.stop(sprite)
	super._hide_pixel_stage()


func _legacy_action_style(move_id: String) -> String:
	match move_id:
		"divine_arrow": return "ranged"
		"ice_guard": return "guard"
		"black_ice", "heal": return "cast"
		_: return "strike"


func _has_legacy_move(moves: Array, id: String) -> bool:
	for move in moves:
		if str(move.get("id", "")) == id:
			return true
	return false


func _play_duel_enemy_reply(move_id: String, delay: float) -> void:
	if duel == null or not is_instance_valid(pixel_layer) or not pixel_layer.visible:
		return
	EnemyMotion.reply(actor_sprite, 0.0, move_id == "heal", _legacy_action_style(move_id))
	if duel.last_player_delta < 0:
		EnemyMotion.stagger(enemy_sprite, 0.12, move_id == "black_ice")
	if duel.last_enemy_action != "":
		EnemyMotion.reply(enemy_sprite, delay, duel.last_enemy_action == "heal")
		if duel.last_enemy_delta < 0:
			EnemyMotion.stagger(actor_sprite, delay + 0.13)


func _turn(move_id: String) -> void:
	var was_busy := busy_animating
	if not was_busy and is_instance_valid(_story_log_scroll):
		_story_log_scroll.scroll_vertical = 0
	if not was_busy:
		_intro_move_id = move_id
	super._turn(move_id)
	if not was_busy and busy_animating and _intro_duel == null:
		_play_duel_enemy_reply(move_id, 0.16)


func _bear_visual_effect(move_id: String) -> void:
	super._bear_visual_effect(move_id)
	_play_duel_enemy_reply(move_id, 0.18)


func _hunt_turn(move_id: String) -> void:
	var started: bool = hunt_mode and duel != null and _has_legacy_move(duel.player_moves(), move_id)
	super._hunt_turn(move_id)
	if started and hunt_mode:
		_play_duel_enemy_reply(move_id, 0.14)


func _preview_turn(move_id: String) -> void:
	var started: bool = battle_demo and duel != null and _has_legacy_move(duel.player_moves(), move_id)
	super._preview_turn(move_id)
	if started and battle_demo:
		_play_duel_enemy_reply(move_id, 0.14)


func _alley_enemy_motion() -> void:
	var sprites := [enemy_sprite, extra_thug_sprite, joren_boss_sprite]
	var ids := ["bandit_thug", "bandit_club", "joren"]
	EnemyMotion.configure(actor_sprite, "haniel" if int(wave_engine.wave) == 1 else "asmodeus", 0, 1.0, true)
	EnemyMotion.configure(ally_sprite, "alric", 1, 1.0, true)
	for index in range(sprites.size()):
		if index < wave_engine.enemies.size() and int(wave_engine.enemies[index]["hp"]) > 0:
			EnemyMotion.configure(sprites[index], ids[index], index, -1.0, true)
		else:
			EnemyMotion.stop(sprites[index])


func _draw_alley() -> void:
	super._draw_alley()
	if alley_mode and wave_engine != null:
		_alley_enemy_motion()


func _hit_feedback(target: TextureRect) -> void:
	# The inherited alley feedback always flashes the first thug. Let actual
	# HP deltas pick the recipients instead.
	if not alley_mode:
		super._hit_feedback(target)


func _alley_turn(move_id: String, target_index: int = -1) -> void:
	var old_round := int(wave_engine.round_number) if alley_mode and wave_engine != null else -1
	var enemy_hp_before: Array[int] = []
	var player_before := 0
	var alric_before := 0
	var attack_power := 0
	var alric_target := -1
	var hero_target := target_index
	if old_round >= 0:
		player_before = int(wave_engine.player_hp)
		alric_before = int(wave_engine.alric_hp)
		for move in wave_engine.player_moves():
			if str(move.get("id", "")) == move_id and str(move.get("kind", "")) == "damage":
				attack_power = int(move.get("power", 0))
		for foe in wave_engine.enemies:
			enemy_hp_before.append(int(foe["hp"]))
		if attack_power > 0 and hero_target < 0:
			for index in range(enemy_hp_before.size()):
				if enemy_hp_before[index] > 0:
					hero_target = index
					break
		# Alric assists the first foe left alive after the lead's move.
		if alric_before > 0:
			for index in range(enemy_hp_before.size()):
				if enemy_hp_before[index] > (attack_power if index == hero_target else 0):
					alric_target = index
					break
	super._alley_turn(move_id, target_index)
	if not alley_mode or wave_engine == null or old_round == int(wave_engine.round_number):
		return
	_alley_enemy_motion()
	EnemyMotion.reply(actor_sprite, 0.0, move_id == "heal", _legacy_action_style(move_id))
	if alric_target >= 0:
		EnemyMotion.reply(ally_sprite, 0.09, false, "hammer")
	var sprites := [enemy_sprite, extra_thug_sprite, joren_boss_sprite]
	var delay := 0.22
	for index in range(wave_engine.enemies.size()):
		var hp_now := int(wave_engine.enemies[index]["hp"])
		if hp_now < enemy_hp_before[index] and hp_now > 0:
			var by_hammer := index == alric_target
			EnemyMotion.stagger(sprites[index], 0.20 if by_hammer else 0.12, by_hammer or move_id == "black_ice")
		if hp_now > 0:
			EnemyMotion.reply(sprites[index], delay)
			delay += 0.083
	if int(wave_engine.player_hp) < player_before:
		EnemyMotion.stagger(actor_sprite, 0.36, true)
	if int(wave_engine.alric_hp) < alric_before:
		EnemyMotion.stagger(ally_sprite, 0.36, true)


func _show_intro_duel(actor_id: String, target_id: String) -> void:
	portraits.hide()
	pixel_layer.hide()
	stage_spacer.hide()
	if _shallow_story_layout:
		subheading.text = "%s vs %s  ·  %s" % [actor_id.capitalize(), target_id.capitalize(),
			str(selected_profile.get("name", "Normal")).capitalize()]
	if _intro_duel == null or _intro_duel.player_id != actor_id:
		_clear_intro_duel()
		var stack := portraits.get_parent() as VBoxContainer
		_intro_duel = IntroDuelStage.new()
		_intro_duel.configure(actor_id, target_id)
		_intro_duel.custom_minimum_size.y = 86.0 if get_viewport_rect().size.y < 430.0 else (115.0 if _shallow_story_layout else 195.0)
		stack.add_child(_intro_duel)
		stack.move_child(_intro_duel, portraits.get_index() + 1)
	_refresh_intro_hp()


func _clear_intro_duel() -> void:
	if _intro_duel == null:
		return
	_intro_duel.get_parent().remove_child(_intro_duel)
	_intro_duel.queue_free()
	_intro_duel = null
	busy_animating = false


func _refresh_intro_hp(_value: float = 0.0) -> void:
	if _intro_duel != null:
		_intro_duel.update_health("haniel", haniel_hp.value, haniel_hp.max_value)
		_intro_duel.update_health("asmodeus", asmodeus_hp.value, asmodeus_hp.max_value)


func _play_intro_move(kind: String, outcome: Dictionary) -> void:
	var duration := _intro_duel.present_turn(_intro_move_id, kind, int(duel.last_player_delta),
		str(duel.last_enemy_action), int(duel.last_enemy_delta), bool(outcome.get("finished", false)),
		_stop_duel_music)
	var timing := _intro_duel.create_tween()
	timing.tween_interval(duration)
	timing.tween_callback(_finish_animated_turn.bind(outcome))


func _stop_duel_music() -> void:
	# Also works in the build that doesn't ship the optional soundtrack.
	var player := get_node_or_null("BattleMusic")
	if player != null and player.has_method("request"):
		player.call("request", "")


func _play_projectile(tint: Color, destination: String, outcome: Dictionary) -> void:
	if _intro_duel == null:
		super._play_projectile(tint, destination, outcome)
	else:
		_play_intro_move("damage", outcome)


func _play_black_ice(destination: String, outcome: Dictionary) -> void:
	if _intro_duel == null:
		super._play_black_ice(destination, outcome)
	else:
		_play_intro_move("damage", outcome)


func _play_support(kind: String, outcome: Dictionary) -> void:
	if _intro_duel == null:
		super._play_support(kind, outcome)
	else:
		_play_intro_move(kind, outcome)


func _finish_animated_turn(outcome: Dictionary) -> void:
	if _intro_duel == null:
		super._finish_animated_turn(outcome)
		return
	if not busy_animating:
		return
	animate_hp_next = true
	_update_hp()
	_refresh_intro_hp()
	message.text = str(outcome.get("message", ""))
	speaker.text = "BATTLE"
	# Reuse the original transition and animation timing after the new VFX;
	# binding this tween to the stage cancels any pending redraw on scene exit.
	var transition := _intro_duel.create_tween()
	if bool(outcome.get("finished", false)):
		transition.tween_interval(IntroDuelStage.STORM_BEAT)
		transition.tween_callback(_finish_battle.bind(bool(outcome.get("victory", false))))
	else:
		transition.tween_interval(0.36)
		transition.tween_callback(_resume_battle)
