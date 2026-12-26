extends "res://scripts/prototype_story_v28.gd"
## Arc One art pass. Decorative controls never alter input, saves, or combat.

const RoutineScreens := preload("res://scripts/core/routine_screens.gd")
const POLISH_ICONS := "res://assets/love_beyond/ui_polish/"
const POLISH_OUTINGS := "res://assets/love_beyond/field_outings/"
const POLISH_CAST := "res://assets/love_beyond/pixel_battles/actions/"
const EpisodeZeroDuel := preload("res://scripts/core/episode_zero_duel.gd")
const EpisodeZeroClash := preload("res://scripts/core/episode_zero_clash.gd")
const IntroDuelStage := preload("res://scripts/core/first_duel_stage.gd")
const IntroDuelLog := preload("res://scripts/core/first_duel_log.gd")
const CombatPoseFX := preload("res://scripts/core/combat_pose_fx.gd")
const EnemyMotion := preload("res://scripts/core/enemy_sprite_motion.gd")
const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const GameAudio := preload("res://scripts/core/game_audio.gd")
const CombatMotion := preload("res://scripts/core/battler_motion.gd")
const BondCinematic := preload("res://scripts/core/bond_cinematic.gd")
const POLISH_DATA := "res://data/exploration/visuals.json"
const WYVERN_ART := "res://assets/love_beyond/pixel_battles/bosses/"
const PortraitStage := preload("res://scripts/core/portrait_stage.gd")
const StoryReaderUI := preload("res://scripts/core/story_reader_ui.gd")
const CampaignMenuDeck := preload("res://scripts/core/campaign_menu_deck.gd")
const BladesOpening := preload("res://scripts/blades/blades_opening.gd")
const PauseOverlay := preload("res://scripts/core/pause_menu.gd")
const ArcFinale := preload("res://scripts/core/arc_finale_presentation.gd")
const TitleHome := preload("res://scripts/core/title_home.gd")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
const BladesBinder := preload("res://scripts/blades/tremor_binder.gd")
const BladesRelicVault := preload("res://scripts/blades/relic_vault.gd")
const UnlockScroll := preload("res://scripts/core/unlock_scroll.gd")
const BondConversations := preload("res://scripts/core/bond_conversations.gd")
const SaveSlots := preload("res://scripts/core/save_slots.gd")
const VnArchive := preload("res://scripts/core/vn_archive.gd")
const VnArchiveView := preload("res://scripts/core/vn_archive_view.gd")
const LoveAbilities := preload("res://scripts/core/love_abilities.gd")
const LoveAbilityPanel := preload("res://scripts/core/love_ability_panel.gd")
const ChapterReadiness := preload("res://scripts/core/chapter_readiness.gd")

var visual_catalog: Dictionary = {}
var visual_catalog_loaded := false
var _collect_move_overlays := false
var _move_overlays: Array = []
var _shallow_story_layout := false
var _story_log_scroll: ScrollContainer
var _original_story_box: StyleBoxFlat
var _small_story_box: StyleBoxFlat
var _intro_duel: IntroDuelStage
var _intro_move_id := ""
var _episode_zero_clash: EpisodeZeroClash
var _bond_cinematic: BondCinematic
var _reader: StoryReaderUI
var _blades_opening: BladesOpening
var _title_home: TitleHome
var _pause_overlay: PauseOverlay
var _arc_finale: ArcFinale
var _unlock_scroll: UnlockScroll
var _unlock_known := {}
var _unlock_roster_cache := {}
var _game_audio: GameAudio
var _intro_music_stopped := false
var _love_abilities: LoveAbilityPanel
var _ability_seen := {}
var _ability_queue: Array[String] = []
var _ability_showing := ""



func _ready() -> void:
	super._ready()
	_game_audio = GameAudio.new()
	_game_audio.setup(self)
	add_child(_game_audio)
	WyvernCare.ensure_fighter_progress(save_data)
	_unlock_scroll = UnlockScroll.new()
	add_child(_unlock_scroll)
	_seed_unlocks()
	var abilities_layer := CanvasLayer.new()
	abilities_layer.name = "LoveAbilityLayer"
	abilities_layer.layer = 135
	add_child(abilities_layer)
	_love_abilities = LoveAbilityPanel.new()
	abilities_layer.add_child(_love_abilities)
	_love_abilities.closed.connect(_ability_closed)
	_love_abilities.chosen.connect(_ability_chosen)
	_seed_power_recoveries()
	var pause_layer := CanvasLayer.new()
	pause_layer.name = "PauseLayer"
	pause_layer.layer = 120
	add_child(pause_layer)
	_pause_overlay = PauseOverlay.new()
	_pause_overlay.setup(self)
	pause_layer.add_child(_pause_overlay)
	var title_layer := CanvasLayer.new()
	title_layer.name = "TitleHomeLayer"
	title_layer.layer = 90
	add_child(title_layer)
	_title_home = TitleHome.new()
	_title_home.setup(self)
	title_layer.add_child(_title_home)
	_show_title_home()
	# Android runs with a 380-unit baseline, even in a very wide floating
	# game window. Width-only detection misses the old authored duel HUD.
	get_viewport().size_changed.connect(_fit_story_controls)
	haniel_hp.value_changed.connect(_refresh_intro_hp)
	asmodeus_hp.value_changed.connect(_refresh_intro_hp)
	_fit_story_controls()
	_legacy_dialogue_frame().item_rect_changed.connect(_layout_signing_portraits)
	_legacy_dialogue_frame().item_rect_changed.connect(_ground_legacy_duel)


func _touch_layout() -> bool:
	var viewport := get_viewport_rect().size
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or viewport.x <= 820.0 or viewport.y <= 440.0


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
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	subheading.add_theme_font_size_override("font_size", 12 if compact else 15)
	subheading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	speaker.add_theme_font_size_override("font_size", 14 if compact else 18)
	speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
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
	if _reader != null and _reader.active:
		_reader.fit()


func _layout_signing_portrait(rect: TextureRect) -> void:
	if not is_instance_valid(rect) or rect.texture == null:
		return
	var frame := _legacy_dialogue_frame()
	if frame == null or not is_instance_valid(dialogue_portrait_layer):
		return
	var view := dialogue_portrait_layer.size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var panel_top := frame.get_global_rect().position.y - dialogue_portrait_layer.get_global_rect().position.y
	if panel_top <= 1.0:
		panel_top = view.y * 0.69  # Initial layout only; re-dock after the panel's rect resolves.
	var signing := bool(rect.get_meta("signing_fit", false))
	var foot := panel_top - 14.0 if signing else panel_top + 3.0
	var top := 53.0 if view.y <= 440.0 else 72.0
	foot = clampf(foot, top + 16.0, view.y)
	var center := view.x * (0.20 if rect == portrait_left else 0.80)
	PortraitStage.dock(rect, center, foot, view.x * 0.40, foot - top)


func _present_speakers(left_id: String, right_id: String, expressions: Dictionary, active_id: String) -> void:
	super._present_speakers(left_id, right_id, expressions, active_id)
	for rect in [portrait_left, portrait_right]:
		if is_instance_valid(rect) and rect.visible:
			PortraitStage.breathe(rect, rect == portrait_right or bool(rect.get_meta("signing_fit", false)))
		else:
			PortraitStage.stop(rect)


func _hide_speaking_portraits() -> void:
	super._hide_speaking_portraits()
	PortraitStage.stop(portrait_left)
	PortraitStage.stop(portrait_right)


func _fit_story_button(button: Button) -> void:
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _shallow_story_layout else TextServer.AUTOWRAP_OFF
	button.add_theme_font_size_override("font_size", 14 if _shallow_story_layout else 16)


func _button(label_text: String, callback: Callable) -> void:
	var with_audio := func() -> void:
		CombatAudio.play_ui(self,"ui_page" if label_text.to_lower() in ["continue","next"] else "ui_select")
		callback.call()
	super._button("Exit replay" if _replay_part != 0 and label_text == "Save and exit" else label_text, with_audio)
	_fit_story_button(action_row.get_child(action_row.get_child_count() - 1) as Button)


func _clear_buttons() -> void:
	_vn_clear_toolbar()
	_hide_title_home()
	if _reader != null and _reader.active:
		_reader.close()
		_fit_story_controls()
	super._clear_buttons()
	if is_instance_valid(_story_log_scroll):
		_story_log_scroll.scroll_vertical = 0


func _open_story_reader(block_advance := true) -> void:
	if _reader == null:
		_reader = StoryReaderUI.new()
		_reader.setup(self)
	_reader.open(block_advance)


func _show_dialogue() -> void:
	super._show_dialogue()
	_open_story_reader()
	_vn_show_line(true)



func _choose_fighter() -> void:
	_vn_acknowledge()
	_vn_cancel_auto()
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


func _title_panel(header: String, subtitle: String) -> VBoxContainer:
	var content := super._title_panel(header, subtitle)
	var deck := CampaignMenuDeck.new()
	deck.install(self, content)
	return content


func _campaign_available(id: String, record: Dictionary) -> bool:
	return (id == "blades" and record.get("status") == "opening_preview") or super._campaign_available(id, record)


func _open_campaign(id: String) -> void:
	if id != "blades":
		super._open_campaign(id)
		return
	if is_instance_valid(_blades_opening) or not _campaign_available(id, _campaign_definition(id)):
		return
	selected_campaign = id
	_prepare_campaign_screen()
	frontend.hide()
	_blades_opening = BladesOpening.new()
	_blades_opening.setup(self)
	add_child(_blades_opening)


func _close_blades_opening() -> void:
	if not is_instance_valid(_blades_opening):
		return
	remove_child(_blades_opening)
	_blades_opening.queue_free()
	_blades_opening = null
	selected_campaign = ""
	_show_campaign_select()


func _show_campaign_select() -> void:
	if _home_test_active:_home_test_restore()
	_home_hub_active=false
	selected_campaign = ""
	super._show_campaign_select()
	var content := frontend_body.find_child("CampaignMenuContent", true, false)
	if content != null:
		var button := _front_button(content, "BACK TO TITLE", _show_title_home, 45.0)
		button.name = "TitleFromCampaigns"


func _clear_frontend() -> void:
	_hide_title_home()
	super._clear_frontend()


func _show_title_home() -> void:
	if is_instance_valid(_love_abilities) and _love_abilities.visible:
		_love_abilities.dismiss()
	if _home_test_active:_home_test_restore()
	_home_hub_active=false
	_devotee_banter_clear()
	_vn_cancel_auto()
	_clear_story_illustration()
	_clear_arc_finale()
	if not is_instance_valid(_title_home):
		return
	frontend.hide()
	selected_campaign = ""
	_title_home.open()
	if is_instance_valid(_pause_overlay):
		_pause_overlay.set_title_surface(true)


func _hide_title_home() -> void:
	if not is_instance_valid(_title_home) or not _title_home.visible:
		return
	_title_home.hide()
	if is_instance_valid(_pause_overlay):
		_pause_overlay.set_title_surface(false)


func _title_campaigns() -> void:
	_show_campaign_select()


func _title_settings() -> void:
	_pause_overlay.open_title_options()


func _title_available_saves() -> Array:
	var saves: Array = []
	if SaveStore.save_block_reason() == "" and (_has_resumable_interlude() or _completed_story_part() > 0):
		saves.append({"id": "love_beyond", "name": "Love Beyond Heaven or Hell"})
	if not BladesSave.is_blocked() and str(BladesSave.read().get("checkpoint", "")) != "":
		saves.append({"id": "blades", "name": "Blades of Courage and Ferocity"})
	return saves


func _title_continue(id: String) -> void:
	if not _title_available_saves().any(func(row: Dictionary) -> bool: return row["id"] == id):
		if is_instance_valid(_title_home):
			_title_home.refresh()
		return
	_hide_title_home()
	_open_campaign(id)
	if id == "blades" and is_instance_valid(_blades_opening):
		_blades_opening.resume_from_title()
		return
	if id == "love_beyond":
		if _has_resumable_interlude():
			_resume_adventure()
		elif _arc_next_part() > 0:
			_arc_begin_or_resume()
		elif _current_story_part() in [6, 7, 8]:
			_continue_next_chapter()
		# If the chapter arc is complete, keep its existing campaign hub open.


func _title_collection() -> Array:
	var entries: Array = []
	var roster := _pause_team_roster(save_data)
	for id in roster.unlocked:
		var record := ContentStore.load_character(id)
		if not record.is_empty():
			var label := PartyEngine.display_name(id,save_data)
			if id in ["asmodeus", "haniel"]:
				label += " · Survival Arc"
			entries.append({"name": label, "campaign": "Love Beyond"})
	if EpisodeZeroForms.unlocked(_completed_story_part()):
		for id in EpisodeZeroForms.FORM_IDS:
			var form := ContentStore.load_character(id)
			if not form.is_empty():
				entries.append({"name": str(form["name"]), "campaign": "Love Beyond", "level": int(form["level"])})
	var checkpoint := str(BladesSave.read().get("checkpoint", ""))
	if checkpoint == "":
		return entries
	var leads: Array[String] = []
	var matched := false
	for section: Dictionary in ContentStore.read_dictionary(BladesOpening.STORY_PATH).get("sections", []):
		var lead := str(section.get("lead", ""))
		if lead in ["calysta", "clover"] and not leads.has(lead):
			leads.append(lead)
		if section.get("pages", []).any(func(beat: Dictionary) -> bool: return beat.get("id") == checkpoint):
			matched = true
			break
	if matched or checkpoint == BladesOpening.COMPLETE:
		for lead in leads:
			entries.append({"name": lead.capitalize(), "campaign": "Blades"})
	return entries


# Guidance describes optional preparation, not gates or scripted fighter strength.
func _chapter_readiness(part: int, replay := false) -> String:
	var difficulty := str(save_data.get("settings", {}).get("difficulty", "normal"))
	return ChapterReadiness.guidance(part, difficulty, save_data, replay)


func _arc_menu_button(parent: VBoxContainer) -> Button:
	var button := super._arc_menu_button(parent)
	if button != null:
		button.tooltip_text += "\n" + _chapter_readiness(_arc_next_part())
		var label := str(button.get_meta("routine_story_label", "Continue Story"))
		var difficulty := str(save_data.get("settings", {}).get("difficulty", "normal"))
		var suggested := ChapterReadiness.recommended(_arc_next_part(), difficulty)
		button.text += " · Rec Lv %d" % suggested
		button.set_meta("routine_story_label", label.replace("  ›", " · Rec Lv %d" % suggested))
	return button


func _show_love_campaign() -> void:
	if _home_test_active:_home_test_restore()
	_home_hub_active=false
	super._show_love_campaign()
	var continuation := frontend_body.find_child("LoveContinuePartSeven", true, false) as Button
	if continuation != null:
		continuation.tooltip_text = _chapter_readiness(_current_story_part() + 1)
		continuation.text += " · Rec Lv %d" % ChapterReadiness.recommended(_current_story_part() + 1, str(save_data.get("settings", {}).get("difficulty", "normal")))
	var back := frontend_body.find_child("LoveBackToCampaigns", true, false)
	if is_instance_valid(back):
		back.hide()
		var content := back.get_parent()
		var chapters := _front_button(content, "CHAPTER SELECT", _show_love_chapters, 48.0)
		chapters.name = "LoveChapterSelect"
		var begin := content.get_node("LoveBegin")
		content.move_child(chapters, begin.get_index() + 1)
		if not LoveAbilities.pending(save_data).is_empty():
			var recover := _front_button(content, "RECOVER POWER", _open_pending_power, 45)
			recover.name = "LoveRecoverPower"
			content.move_child(recover, chapters.get_index() + 1)
	call_deferred("_offer_queued_power")


const EARLY_CHAPTER_TITLES := [
	"PART ONE", "PART TWO", "PART THREE", "PART FOUR", "PART FIVE",
	"PART SIX", "PART SEVEN", "PART EIGHT", "PART NINE"
]
var _replay_part := 0
var _replay_end := -1
var _replay_original_save: Dictionary
var _replay_original_cursor := 0


func _love_chapters() -> Array[Dictionary]:
	_load_story_if_needed()
	var rows: Array[Dictionary] = []
	for i in story_events.size():
		var beat: Dictionary = story_events[i]
		if beat.get("kind") != "title":
			continue
		var part := int(beat.get("arc_part", 0))
		if part == 0:
			part = EARLY_CHAPTER_TITLES.find(beat.get("part", "")) + 1
		if part == 0:
			continue
		var stop := i + 1
		while stop < story_events.size() and str(story_events[stop].get("kind")) not in [
			"title", "checkpoint", "interlude", "arc_end"
		]:
			stop += 1
		rows.append({"part": part, "start": i, "stop": stop, "title": str(beat["title"]).capitalize()})
	return rows


func _love_cleared_through() -> int:
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	var count := maxi(_completed_story_part(), int(love.get("early_replay_clear", 0)))
	var checkpoint: Dictionary = love.get("interlude_checkpoint", {})
	var routines: Dictionary = love.get("interludes", {})
	for step in [[4, "after_part_four"], [5, "after_part_five"]]:
		if checkpoint.get("id") == step[1] or routines.has(step[1]):
			count = maxi(count, int(step[0]))
	return count


func _show_love_chapters(finished := false) -> void:
	var cleared := _love_cleared_through() if SaveStore.save_block_reason() == "" else 0
	var hint := "Replay finished. Main-story progress and inventory are unchanged." if finished else "Story progress and inventory are unchanged. Secret records and unlocks carry over."
	var content := _title_panel("CHAPTER SELECT", "Love Beyond  •  " + hint)
	_front_label(content, "Only cleared chapters appear." if cleared else "Finish a chapter to unlock it here.", 15, UI_ICE)
	_front_button(content, "SECRET SUBCHAPTERS", _secret_archive_show, 44).name = "SecretArchive"
	for row in _love_chapters():
		var part: int = row["part"]
		if part <= cleared:
			var button := _front_button(content, "Part %d  •  %s" % [part, row["title"]], _start_love_replay.bind(part), 48.0)
			button.name = "LoveReplayPart%d" % part
	var back := _front_button(content, "BACK TO LOVE BEYOND", _show_love_campaign, 44.0)
	back.name = "ChapterSelectBack"


func _mark_early_replay_clear(beat: Dictionary) -> void:
	if not story_mode or _replay_part != 0 or beat.get("kind") != "title":
		return
	var count := EARLY_CHAPTER_TITLES.find(beat.get("part", ""))
	if count not in [1, 2] or _love_cleared_through() >= count:
		return
	var candidate := save_data.duplicate(true)
	var campaigns: Dictionary = candidate["campaigns"]
	var love: Dictionary = campaigns.get("love_beyond", {})
	love["early_replay_clear"] = count
	campaigns["love_beyond"] = love
	if _write_campaign_save(candidate):
		save_data.get("campaigns", {}).get_or_add("love_beyond", {})["early_replay_clear"] = count


func _story_title_skipped(beat: Dictionary) -> void:
	_mark_early_replay_clear(beat)


func _write_campaign_save(data: Dictionary) -> bool:
	# All inherited Love Beyond campaign mutations use this gate. Replay
	# receives a disposable copy and can't write to the live or backup file.
	if _replay_part != 0 or _home_test_active:
		return true
	var committed := super._write_campaign_save(data)
	if committed and is_instance_valid(_unlock_scroll):
		_note_committed_unlocks(data)
	if committed and is_instance_valid(_love_abilities) and selected_campaign == "love_beyond":
		for who in LoveAbilities.LEADS:
			if int(data.get("campaigns",{}).get("love_beyond",{}).get("opening_parts_completed",0)) < 3 and not LoveAbilities.eligible(data,who) and LoveAbilities.inherited(data,who).is_empty():
				_ability_seen.erase(who)
				_ability_queue.erase(who)
		for who in LoveAbilities.pending(data):
			if not _ability_seen.has(who):
				_ability_seen[who] = true
				_ability_queue.append(who)
	return committed


func _start_love_replay(part: int) -> void:
	if _replay_part != 0 or selected_campaign != "love_beyond" or SaveStore.save_block_reason() != "" or part > _love_cleared_through():
		return
	for row in _love_chapters():
		if row["part"] != part:
			continue
		_replay_secret_seen = _secret_seen.duplicate()
		_secret_seen.clear()
		_replay_original_save = save_data
		_replay_original_cursor = event_index
		save_data = save_data.duplicate(true)
		_replay_part = part
		_replay_end = int(row["stop"])
		event_index = int(row["start"])
		story_mode = true
		interlude_mode = false
		bear_mode = false
		hunt_mode = false
		alley_mode = false
		battle_demo = false
		_show_event()
		return


func _leave_love_replay(finished := false) -> void:
	_devotee_banter_clear()
	if _replay_part == 0:
		return
	save_data = _replay_original_save
	_replay_original_save = {}
	_secret_seen = _replay_secret_seen.duplicate()
	_replay_secret_seen.clear()
	event_index = _replay_original_cursor
	_replay_part = 0
	_replay_end = -1
	story_mode = false
	bear_mode = false
	bear_busy = false
	alley_mode = false
	duel = null
	wave_engine = null
	_arc_scene_effect("")
	_show_love_chapters(finished)


func _arc_save_event(beat: Dictionary, force: bool = false) -> void:
	if _replay_part == 0:
		super._arc_save_event(beat, force)


func _arc_bookmark_and_exit() -> void:
	if _replay_part != 0:
		_leave_love_replay()
	else:
		super._arc_bookmark_and_exit()


func _skip_story_dialogue() -> void:
	_devotee_banter_clear()
	_vn_cancel_auto()
	if _replay_part == 0:
		super._skip_story_dialogue()
		return
	if not story_mode or bear_mode or bear_busy or alley_mode or event_index >= _replay_end:
		return
	if story_events[event_index].get("kind") not in ["line", "title"]:
		return
	event_index += 1
	while event_index < _replay_end and story_events[event_index].get("kind") == "line" and not _story_choice_pending(story_events[event_index]):
		event_index += 1
	_show_event()


func _pause_exit_description() -> Dictionary:
	if _home_test_active:return {"action":"Exit test","note":"Discard temporary minigame progress and return to Extras. Your campaign save is unchanged."}
	if _bounty_battling:
		if is_instance_valid(_bond_cinematic) or busy_animating:
			return {"blocked":true,"action":"Exit","note":"Let the current action finish first."}
		return {"action":"Retreat from Bounty","note":"Wounds and used items are saved. Return to the Guard Station and retry the fight later. No reward for retreat."}
	if not _secret_current.is_empty():
		return {"action":"Leave Challenge","note":"Return without changing the story."}
	if _replay_part != 0 or (is_instance_valid(_blades_opening) and _blades_opening.replaying):
		if bear_busy:
			return {"blocked": true, "action": "Exit Replay", "note": "Let the current action finish first."}
		return {"action": "Exit Replay", "note": "Return to Chapter Select. Story progress and inventory stay unchanged."}
	if is_instance_valid(_blades_opening):
		var mode := _blades_opening.mode
		if (mode == "story" or (mode == "story_battle" and not _blades_opening.street_battle)) and not _blades_opening.replaying:
			return {"action": "Exit to Checkpoint", "blades_menu": true,
				"note": "Blades resumes at its last saved story checkpoint, not this exact line."}
		if mode == "adventure" or (mode == "story_battle" and _blades_opening.street_battle):
			return {"action": "Return to Title", "note": "An unfinished outing restarts at its opening. Rewards are saved only when you finish it."}
		if mode in ["practice", "pick"]:
			return {"action": "Return to Title", "blades_menu": mode == "story",
				"note": "This practice is not saved. Your Blades story progress stays as it was."}
		return {"action": "Return to Title", "note": "Any completed routine is already saved in Blades."}
	if busy_animating or bear_busy or is_instance_valid(_bond_cinematic):
		return {"blocked": true, "action": "Exit", "note": "Resume and let the current action finish first."}
	if party_battle_active and adventure_battling:
		return {"action": "Exit to Saved Outing",
			"note": "Your last completed turn is saved. Open this routine again, then choose Explore → Resume Saved Outing."}
	if live_outlaw_active and not live_outlaw_resolved:
		return {"blocked": true, "action": "Exit", "note": "Finish or retreat from the patrol first so wounds and spent items are kept."}
	if hunt_mode or bear_mode or alley_mode or (story_mode and is_instance_valid(_intro_duel)):
		return {"action": "Exit to Checkpoint",
			"note": "This battle can’t resume mid-fight. Return from the last story checkpoint or start the opening again."}
	if battle_demo or party_battle_active:
		return {"action": "Return to Title", "note": "Practice doesn’t write to your campaign save."}
	if interlude_mode and interlude_engine != null and is_instance_valid(frontend_body):
		var daily := frontend_body.find_child("DailyActivitiesScroll", true, false) as Control
		if daily != null and daily.is_visible_in_tree():
			return {"action": "Save & Exit", "save_routine": true,
				"note": "Save your current routine and return to the campaign selector."}
	if story_mode:
		return {"action": "Exit to Checkpoint",
			"note": "Continue resumes at the last saved story checkpoint, not this exact line."}
	if selected_campaign == "":
		return {"title": true}
	return {"action": "Return to Title", "note": "Your saved progress stays as it was."}


func _pause_exit() -> String:
	if _home_test_active:
		_home_test_exit();return ""
	if _bounty_battling:
		if _pause_exit_description().get("blocked", false):
			return "Let the current action finish first."
		_bounty_retreat()
		return ""
	if not _secret_current.is_empty():
		_secret_leave()
		return ""
	var policy := _pause_exit_description()
	if policy.get("title", false) or policy.get("blocked", false):
		return str(policy.get("note", "Exit isn’t available here."))
	if _replay_part != 0:
		_leave_love_replay()
		return ""
	if is_instance_valid(_blades_opening) and _blades_opening.replaying:
		_blades_opening.leave_replay()
		return ""
	if is_instance_valid(_blades_opening):
		_close_blades_opening()
		_show_title_home()
		return ""
	if policy.get("save_routine", false):
		var previous := save_data.duplicate(true)
		if not _save_interlude():
			# Protect the active screen and its last good save on failure.
			save_data.clear()
			save_data.merge(previous, true)
			return "Couldn’t save. You’re still in the routine. Cancel to keep playing."
	if adventure_battling:
		# Optional outings commit each successful turn. Do not take the legacy
		# ‘flee’ path, which would consume the already-saved outing.
		adventure_battling = false
		live_outlaw_active = false
		live_outlaw_resolved = false
		field_visit += 1
	_team_refresh_routine = false
	_show_menu()
	_show_title_home()
	return ""


func _pause_blades_menu() -> void:
	if is_instance_valid(_blades_opening):
		_blades_opening.leave_scene_for_menu()


# The editor writes a candidate save only. It never changes an ongoing or
# saved party battle. Scripted one-on-one encounters keep their authored kits.
var _team_refresh_routine := false


func _pause_team_gate() -> Dictionary:
	if _home_test_active or _replay_part != 0:
		return {}
	if is_instance_valid(_blades_opening) or not (selected_campaign == "love_beyond" or interlude_mode or story_mode or party_battle_active or battle_demo):
		return {}
	if party_battle_active or battle_demo or is_instance_valid(_intro_duel) or hunt_mode or bear_mode or alley_mode or busy_animating or is_instance_valid(_bond_cinematic):
		return {"allowed": false, "reason": "Finish the current battle before editing your team."}
	var outing: Variant = _adventure_read().get("outing", {})
	if outing is Dictionary and not outing.is_empty():
		return {"allowed": false, "label": "Team Edit · After Outing",
			"reason": "Finish or withdraw from the saved outing before editing your team."}
	return {"allowed": true}


func _party_load() -> void:
	WyvernCare.ensure_fighter_progress(save_data)
	super._party_load()

func _pause_team_roster(source: Dictionary) -> PartyEngine:
	if party_config.is_empty():
		party_config = ContentStore.read_dictionary(PARTY_CONFIG_PATH)
	var roster := PartyEngine.new()
	roster.begin(source, party_config)
	return roster


func _pause_team_data(fighter: String) -> Dictionary:
	var gate := _pause_team_gate()
	if not gate.get("allowed", false):
		return gate
	var roster := _pause_team_roster(save_data)
	var names := {}
	for id in roster.unlocked:
		names[id] = PartyEngine.display_name(id,save_data)
	return {"allowed": true, "active": roster.active.duplicate(), "roster": roster.unlocked.duplicate(),
		"names": names, "moves": roster.loadout_moves(fighter, save_data)}


func _pause_team_commit(candidate: Dictionary, update_routine := false) -> String:
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		return "Couldn’t save. No changes were made."
	save_data = candidate
	_party_load()
	_team_refresh_routine = _team_refresh_routine or update_routine
	return ""


func _pause_team_assign(slot: int, id: String) -> String:
	if not _pause_team_gate().get("allowed", false):
		return "You can’t edit the team during a battle or saved outing."
	var candidate := save_data.duplicate(true)
	var roster := _pause_team_roster(candidate)
	if not roster.assign(slot, id):
		return roster.error_text
	roster.write_to(candidate)
	return _pause_team_commit(candidate, true)


func _pause_team_toggle(fighter: String, move: String, enabled: bool) -> String:
	if not _pause_team_gate().get("allowed", false):
		return "You can’t edit moves during a battle or saved outing."
	var candidate := save_data.duplicate(true)
	var roster := _pause_team_roster(candidate)
	if not roster.set_loadout_move(fighter, move, enabled, candidate):
		return roster.error_text
	return _pause_team_commit(candidate)


func _pause_team_reset(fighter: String) -> String:
	if not _pause_team_gate().get("allowed", false):
		return "You can’t edit moves during a battle or saved outing."
	var candidate := save_data.duplicate(true)
	var roster := _pause_team_roster(candidate)
	if not roster.reset_loadout(fighter, candidate):
		return roster.error_text
	return _pause_team_commit(candidate)


func _pause_team_refresh() -> void:
	if not _team_refresh_routine:
		return
	_team_refresh_routine = false
	var daily := frontend_body.find_child("DailyActivitiesScroll", true, false) as Control
	if daily != null and daily.is_visible_in_tree() and interlude_mode and interlude_engine != null:
		_draw_interlude()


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
		_routine_paged_screen("FieldBack")


func _show_adventure_story(ticket: int, key: String) -> void:
	var previous := field_visit
	super._show_adventure_story(ticket, key)
	if field_visit != previous:
		_apply_outing_art(key)
		_outing_insert(key)
		_routine_paged_screen("AdventureBack")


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


func _party_panel(title_text: String, subtitle: String) -> VBoxContainer:
	var content := super._party_panel(title_text, subtitle)
	if title_text in ["SHARED BACKPACK", "YOUR PARTY", "THE FOREST ROAD", "CLIFFSIDE — ORDINARY DAYS", "PARTY BATTLE PRACTICE"] \
		or title_text.begins_with("ITEM SLOT ") or title_text.begins_with("EDIT ACTIVE SLOT ") \
		or "  •  LEVEL " in subtitle:
		var deck := CampaignMenuDeck.new()
		deck.install(self, content, true)
	return content


func _render_party_overview() -> void:
	super._render_party_overview()
	var first_slot := frontend_body.find_child("PartySlot_0", true, false) as Button
	if first_slot == null or not first_slot.get_parent().get_parent() is BoxContainer:
		return
	# Keep the three active slots in one readable row, not one long block in
	# a single page. Preserve the original controls, tooltip and callbacks.
	var old := first_slot.get_parent().get_parent() as BoxContainer
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	old.get_parent().add_child(row)
	old.get_parent().move_child(row, old.get_index())
	for card in old.get_children():
		card.reparent(row, false)
		card.custom_minimum_size.x = 0.0
		for button in card.get_children():
			var action := button as Button
			action.custom_minimum_size.y = 44
			action.add_theme_font_size_override("font_size", 13)
			action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	old.get_parent().remove_child(old)
	old.queue_free()


func _battle_roster_row(content: VBoxContainer) -> void:
	var stage := preload("res://scripts/core/party_field_layout.gd").new()
	stage.build(self, content, party_battle.allies, party_battle.enemies,
		str(party_battle.current_actor().get("id", "")), party_battle.boss_rule_hint())
	var panel := content.get_parent() as PanelContainer
	stage.bind_view(panel.get_parent() as ScrollContainer, panel, frontend_body)
	content.add_theme_constant_override("separation", 5)


func _battle_panel(title_text: String) -> VBoxContainer:
	var header := title_text
	if not _secret_current.is_empty() and title_text.begins_with("PARTY BATTLE"):
		header = "%s  ·  ROUND %d" % [str(_secret_current["title"]).to_upper(), party_battle.round_number]
	var content := super._battle_panel(header)
	var duplicate := content.get_node_or_null("BattlePartyStatus") as Control
	if duplicate != null:
		duplicate.hide()
	if _bounty_battling:
		var context := content.get_node_or_null("CombatContext") as Label
		if context != null:
			context.text = "GUARD STATION BOUNTY · THE CRIMSON VANGUARD" if _vanguard_battling else "GUARD STATION BOUNTY · THE QUIET DEATHS"
	return content


func _set_combat_tab(tab_id: String) -> void:
	if tab_id != "bond":
		super._set_combat_tab(tab_id)
		return
	if party_battle == null or party_battle.finished or _bond_menu_options().is_empty():
		return
	combat_tab = "bond"
	_party_battle_draw()


func _bond_menu_options() -> Array:
	if party_battle != null and party_battle.has_method("bond_options"):
		return party_battle.bond_options()
	return []


func _bond_guard_targets() -> Array:
	if party_battle != null and party_battle.has_method("guard_ally_targets"):
		return party_battle.guard_ally_targets()
	return []


func _draw_command_dock(content: VBoxContainer, actor: Dictionary) -> void:
	var bonds := _bond_menu_options()
	if combat_tab == "bond" and bonds.is_empty():
		combat_tab = "skills"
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
		if not bonds.is_empty():
			var tabs := commands.get_child(1) as GridContainer
			var ready := bonds.any(func(entry: Dictionary) -> bool: return bool(entry.get("ready", false)))
			var bond_tab := _tab_button(tabs, "bond", "BOND +" if ready else "BOND")
			bond_tab.tooltip_text = "Bond Ultimate ready" if ready else "View Bond Ultimates and their shared gauges"
			if ready:
				bond_tab.add_theme_color_override("font_color", HUD_GOLD)
			var exit_button := tabs.get_node_or_null("CombatExit")
			if exit_button != null:
				tabs.move_child(bond_tab, exit_button.get_index())
	if commands != null:
		var tabs := commands.get_child(1) as GridContainer
		var inspect := _front_button(tabs, "INSPECT", _inspect_enemy.bind(0), 42.0)
		inspect.name = "CombatInspect"
		inspect.tooltip_text = "Review foe HP, status and tactics without spending a turn."
	var details := dock.find_child("CombatActionList", true, false) as VBoxContainer
	if details != null:
		if combat_tab == "bond":
			details.set_meta("bond_list", true)
			for bond: Dictionary in bonds:
				_draw_bond_card(details, bond, actor)
		elif combat_tab == "guard" and not _bond_guard_targets().is_empty():
			# Keep self-Guard and protective moves as-is; add the explicit team action.
			for child in details.get_children().slice(1):
				if child is Label and child.text == "No guard technique equipped.":
					details.remove_child(child)
					child.queue_free()
			var guard := _front_button(details, "Guard Ally", _pick_guard_ally_target, 41.0)
			guard.name = "CombatAction_GuardAlly"
			guard.tooltip_text = "Spend this turn to block part of the next hit on a teammate. A successful block for your bond partner earns 10 Bond."
			details.move_child(guard, 1)
	# Commands stay above the log in both modes. The field absorbs free
	# space and the log can be read in-place without moving the command deck.
	content.move_child(dock, log_box.get_index())
	for panel in [dock, dock.find_child("CombatDetailPanel", true, false)]:
		var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if style != null:
			style.set_content_margin_all(5.0)
			style.border_color = Color("#8a7049")
			panel.add_theme_stylebox_override("panel", style)
	(dock.get_child(0) as BoxContainer).add_theme_constant_override("separation", 6)
	var stage := content.get_node_or_null("BattlefieldStage")
	if stage != null:
		stage.bind_dock(dock, log_box)


func _draw_bond_card(parent: Control, bond: Dictionary, actor: Dictionary) -> void:
	var id := str(bond.get("id", ""))
	var card := VBoxContainer.new()
	card.name = "CombatBond_" + id
	card.add_theme_constant_override("separation", 2)
	parent.add_child(card)
	var partner := str(bond.get("partner_name", str(bond.get("partner_id", "")).capitalize()))
	var caption := str(bond.get("name", id))
	var compact_partner := partner.left(12) + "…" if bond.get("companion",false) and partner.length() > 12 else partner
	var pair_meter := "%s · %d%%" % [compact_partner, int(bond.get("gauge", 0))]
	var ready := bool(bond.get("ready", false))
	var details := _bond_effect_preview(bond)
	var reason := str(bond.get("reason", "Unavailable"))
	var title_row := HBoxContainer.new()
	title_row.name = "CombatBondTitleRow"
	title_row.add_theme_constant_override("separation", 4)
	card.add_child(title_row)
	var name_label := _front_label(title_row, caption, 14, HUD_GOLD if ready else UI_TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.name = "CombatBondName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = caption
	var meter := _front_label(title_row, pair_meter, 13, HUD_GOLD if ready else HUD_AQUA)
	meter.name = "CombatBondGauge"
	meter.autowrap_mode = TextServer.AUTOWRAP_OFF
	meter.tooltip_text = "Bond gauge shared with " + partner
	var info := _front_label(card, details, 12, UI_ICE)
	info.name = "CombatBondEffects"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.tooltip_text = "%s\n%s" % [details, str(bond.get("preview", bond.get("description", "")))]
	var select := _front_button(card, ("Use · Haniel’s turn" if bond.get("companion", false) else "Use · spends both turns") if ready else reason,
		_pick_bond_target.bind(id, str(actor.get("id", "")), int(party_battle.round_number)), 39.0)
	select.name = "CombatAction_Bond_" + id
	select.disabled = not ready
	select.tooltip_text = ("Only Haniel spends an action. The wyvern is not a party member." if bond.get("companion", false) else "Both fighters must have an unused action this round.") if ready else reason


func _bond_effect_preview(bond: Dictionary) -> String:
	var words := PackedStringArray()
	var power := int(bond.get("power", 0))
	if power > 0:
		words.append("%d power %s" % [power, "to all" if str(bond.get("target", "")) == "all" else "to one"])
	for label in ["ward", "heal", "weaken_percent", "pierce", "expose"]:
		var amount := int(bond.get(label, 0))
		if amount <= 0:
			continue
		match label:
			"ward": words.append("Ward %d%%" % amount)
			"heal": words.append("Heal %d" % amount)
			"weaken_percent": words.append("Weaken %d%%" % amount)
			"pierce": words.append("Pierce %d" % amount)
			"expose": words.append("Expose %d" % amount)
	return " · ".join(words) if not words.is_empty() else str(bond.get("preview", bond.get("description", "")))


func _bond_ui_turn_matches(actor: String, round_number: int) -> bool:
	return party_battle_active and party_battle != null and not party_battle.finished \
		and int(party_battle.round_number) == round_number and str(party_battle.current_actor().get("id", "")) == actor


func _pick_bond_target(bond_id: String, actor: String, round_number: int) -> void:
	if not _bond_ui_turn_matches(actor, round_number):
		return
	for bond: Dictionary in _bond_menu_options():
		if str(bond.get("id", "")) != bond_id or not bool(bond.get("ready", false)):
			continue
		var perform := func(target: int) -> void: call("_party_bond_use", bond_id, target)
		if str(bond.get("target", "")) == "all":
			_bond_ui_commit(-1, actor, round_number, perform)
		else:
			var targets: Array = party_battle.bond_targets(bond_id)
			_show_bond_target_picker(true, targets, str(bond.get("name", "")), "Spends both fighters’ turns",
				actor, round_number, perform)
		return


func _pick_guard_ally_target() -> void:
	var targets := _bond_guard_targets()
	if targets.is_empty():
		return
	var actor := str(party_battle.current_actor().get("id", ""))
	var round_number := int(party_battle.round_number)
	var perform := func(target: int) -> void: call("_party_guard_ally", target)
	_show_bond_target_picker(false, targets, "GUARD ALLY", "Softens one hit · +10 Bond on partner block",
		actor, round_number, perform)


func _bond_ui_commit(target: int, actor: String, round_number: int, perform: Callable) -> void:
	if _bond_ui_turn_matches(actor, round_number):
		perform.call(target)


func _show_bond_target_picker(enemy_side: bool, indices: Array, heading: String, help: String,
		actor: String, round_number: int, perform: Callable) -> void:
	if indices.is_empty():
		return
	var content := _battle_panel(heading)
	var hint := _front_label(content, help, 13, UI_ICE)
	hint.name = "CombatBondTargetHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.tooltip_text = help
	var choices := HBoxContainer.new()
	choices.name = "CombatTargetChoices"
	content.add_child(choices)
	var pool: Array = party_battle.enemies if enemy_side else party_battle.allies
	for target in indices:
		var unit: Dictionary = pool[target]
		_target_card(choices, str(unit.get("name", "")), int(unit.get("hp", 0)), int(unit.get("max_hp", 1)),
			enemy_side, _bond_ui_commit.bind(int(target), actor, round_number, perform), int(target))
	_front_button(content, "BACK TO COMMANDS", _party_battle_draw, 44.0)
	_field_target_markers(enemy_side, indices)
	for target in indices:
		var click_name := ("CombatSpriteTarget_Enemy_" if enemy_side else "CombatSpriteTarget_Ally_") + str(target)
		var hit := frontend_body.find_child(click_name, true, false) as Button
		if hit == null:
			continue
		for connection in hit.pressed.get_connections():
			hit.pressed.disconnect(connection["callable"])
		hit.pressed.connect(_bond_ui_commit.bind(int(target), actor, round_number, perform))
	_pin_combat_targets()


func _party_battle_pick_target(move_id: String) -> void:
	super._party_battle_pick_target(move_id)
	_pin_combat_targets()


func _party_battle_food_targets(slot_index: int) -> void:
	super._party_battle_food_targets(slot_index)
	_pin_combat_targets()


func _pin_combat_targets() -> void:
	var legacy := frontend_body.find_child("CombatTargetChoices", true, false) as Control
	if legacy == null:
		return
	# Preserve the same callbacks on keyboard-accessible name buttons. The
	# full roster and live sprite targeting remain available above them.
	var content := legacy.get_parent() as VBoxContainer
	var strip := HBoxContainer.new()
	strip.name = "CompactTargetStrip"
	strip.add_theme_constant_override("separation", 5)
	content.add_child(strip)
	for button in legacy.find_children("PartyTarget_*", "Button", true, false):
		button.reparent(strip, false)
	for child in content.get_children():
		if child is Button:
			if child.text.begins_with("BACK TO"):
				child.text = "Back"
				child.tooltip_text = "Back to battle commands"
				child.reparent(strip, false)
				break
	legacy.hide()
	var log_panel := content.get_node("CombatLogPanel") as Control
	log_panel.hide()
	for button in strip.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size = Vector2(0, 42)
		button.add_theme_font_size_override("font_size", 13)


func _party_battle_draw() -> void:
	_capture_encounter_intel()
	if party_battle_active and party_battle != null and party_battle.has_meta(&"secret_definition") and party_battle.finished:
		var saved := _secret_write(_secret_current, party_battle.victory)
		var result := _title_panel("CHALLENGE CLEARED" if party_battle.victory else "CHALLENGE ENDED", _secret_current["title"])
		var note: String = {
			"forest_intruders": "The intruders withdraw. Haniel’s camp is safe.",
			"militia_gate": "The captain calls his guards back and lets you through.",
			"uriel_michael": "Michael acknowledges Uriel, but his decision stands.",
			"alric_visitors": "The troublemakers leave. Alric sets his hammer down.",
			"joren_spar": "Alric offers Joren a hand. ‘Not bad, lad. Again sometime?’",
			"trial_resolve": "Azrael lowers his scythe. Haniel has held her ground.",
			"azrael_michael": "The clash continues along the original story path.",
		}.get(_secret_current["id"], "The original story continues.") if party_battle.victory else "The challenge ends. The original story continues."
		if not saved:
			note = "The result could not be saved."
			_front_button(result, "Retry saving", _party_battle_draw, 44)
		elif party_battle.victory and not str(_secret_current.get("unlock", "")).is_empty():
			note += " %s unlocked for optional battles." % str(_secret_current["unlock"]).capitalize()
		if saved and party_battle.victory and _secret_current["id"] == "militia_gate":
			note += " The Guard Station is now open after Part Six."
		_front_label(result, note, 15)
		_front_button(result, "Continue", _secret_leave, 45).name = "SecretContinue"
		return
	super._party_battle_draw()
	_secret_phase_cut_in()
	if adventure_battling and party_battle_active and not _bounty_battling:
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
	if bool(beat.get("visual_clean_plate", false)) or beat.get("curated_image") == "part_09/05_memory_brother.webp":
		return {"left": "", "right": "", "active": "", "expressions": {}}
	var cue := str(beat.get("arc_key", ""))
	if cue == ArcFinale.TOWER_REACTION or cue == ArcFinale.TOWER_SIGN:
		state["left"] = "asmodeus"
		state["right"] = "haniel"
		state["expressions"]["asmodeus"] = "smile"
	if cue.begins_with("17/heaven_father_rises/"):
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
		if enemy_side and i < party_battle.enemies.size() and str(party_battle.enemies[i].get("id", "")) == "cliffside_wyvern":
			var fit_ring := func() -> void:
				if is_instance_valid(marker):
					marker.position = Vector2(frame.size.x * 0.5 - 15.0, maxf(0.0, frame.size.y - 28.0))
			frame.resized.connect(fit_ring)
			fit_ring.call()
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
	var sprite := frame.get_node_or_null("BattlerSprite_" + id) as TextureRect
	if sprite != null and id in ["uriel", "michael", "militia_guard", "militia_captain"]:
		var secret_art := "res://assets/sprites/secret/%s_idle.png" % id
		var fallback := "res://assets/love_beyond/pixel_battles/variants/%s.png" % id
		if ResourceLoader.exists(secret_art):
			sprite.texture = load(secret_art)
		elif ResourceLoader.exists(fallback):
			sprite.texture = load(fallback)
		if sprite.texture != null:
			for child in frame.get_children():
				if child is Label:
					child.hide()
	if sprite != null and id == "forest_outlaw_hunter":
		sprite.texture = load("res://assets/love_beyond/pixel_battles/bandit_knife.png")
		for child in frame.get_children():
			if child is Label:
				child.hide()
	SpriteFacing.set_direction(sprite, -1.0 if enemy_side else 1.0)
	if enemy_side and id == "cliffside_wyvern":
		frame.custom_minimum_size = Vector2.ZERO
		frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var art := frame.get_node("BattlerSprite_" + id) as TextureRect
		art.custom_minimum_size = Vector2.ZERO
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_set_wyvern_pose(art, str(unit.get("boss_phase", "")))
	if int(unit.get("hp", 0)) <= 0:
		if enemy_side:
			# Keep its slot for damage feedback, not a persistent dead battler.
			frame.set_meta(&"defeated_enemy_slot", true)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.hide()
		else:
			CombatMotion.knock_out(frame, true)
		return
	var effects := frame.get_node("BattlerEffects")
	if not enemy_side and EpisodeZeroForms.is_full_power(id):
		var aura := preload("res://scripts/core/episode_zero_aura.gd").new()
		aura.name = "FullPowerAura"
		aura.tint = Color("#ffeab2") if EpisodeZeroForms.base_form(id) == "haniel" else Color("#c4b7ff")
		effects.add_child(aura)
		aura.fit(frame.size)
		frame.resized.connect(func(): aura.fit(frame.size))
	var badges := HBoxContainer.new()
	badges.name = "CombatConditionBadges"
	badges.position = Vector2(5, 89)
	badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badges.add_theme_constant_override("separation", 2)
	effects.add_child(badges)
	if bool(unit.get("guard", false)):
		if not enemy_side:
			CombatPoseFX.start_guard_motion(frame, id)
		_set_action_pose(frame, id, "guard")
		_polish_badge(badges, "Guard", _polish_icon("guard"), Vector2(19, 19))
	elif enemy_side:
		EnemyMotion.configure(sprite, id, index, -1.0)
		if id == "cliffside_wyvern":
			sprite.set_meta(&"enemy_motion_style", "wyvern")
		elif id == "tavia_valoryn" and unit.get("boss_phase") == "marked":
			SpriteFacing.pose(sprite,_polish_texture(POLISH_CAST+"tavia_guest_guard.png"))
		elif str(unit.get("boss_rule", "")) == "azrael_gravity":
			sprite.set_meta(&"enemy_motion_style", "ranged")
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


func _set_wyvern_pose(sprite: TextureRect, phase: String) -> void:
	if not is_instance_valid(sprite):
		return
	var file := "wyvern_idle.webp"
	match phase:
		"marked": file = "wyvern_windup.webp"
		"grounded": file = "wyvern_grounded.webp"
	var tex := _polish_texture(WYVERN_ART + file)
	if phase == "recover":
		var ending := _polish_texture("res://assets/love_beyond/pixel_battles/motion/enemy_cliffside_wyvern_recover.png")
		if ending != null:
			tex = ending
	if tex != null:
		SpriteFacing.pose(sprite, tex)
		if sprite.get_parent() != null and sprite.get_parent().get_parent() != null:
			var field := sprite.get_parent().get_parent().get_parent()
			if is_instance_valid(field) and field.name == "BattlefieldStage":
				field.call_deferred("_arrange")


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
	var defeated := is_enemy and delta < 0 and frame.has_meta(&"defeated_enemy_slot")
	if defeated:
		frame.modulate = Color.WHITE
		frame.show()
	super._combat_result_overlay(frame, delta, is_enemy)
	if defeated:
		CombatMotion.enemy_departure(frame)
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
	var asset: Texture2D = CombatPoseFX._motion_frame(id, [pose])
	if asset == null:
		asset = _polish_texture(POLISH_CAST + EpisodeZeroForms.base_form(id) + "_" + pose + ".png")
	if sprite == null or asset == null:
		return
	var previous := sprite.texture
	SpriteFacing.pose(sprite, asset)
	if seconds > 0:
		var tween := sprite.create_tween()
		tween.tween_interval(seconds)
		tween.tween_callback(func():
			if sprite.texture == asset:
				SpriteFacing.pose(sprite, previous))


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
	if _home_test_active and not _home_test_launching:
		_home_test_exit();return
	super._draw_interlude()
	call_deferred("_offer_queued_power")
	var cliffside := frontend_body.find_child("CliffsideContinueStory", true, false) as Button
	if cliffside != null:
		var part := _current_story_part() + 1
		var suggested := ChapterReadiness.recommended(part, str(save_data.get("settings", {}).get("difficulty", "normal")))
		cliffside.tooltip_text = _chapter_readiness(part)
		cliffside.set_meta("routine_story_label", "Part %d · Rec Lv %d" % [part, suggested])
	var meal := frontend_body.find_child("HouseholdShareMeal", true, false) as Button
	if meal != null:
		_button_polish_icon(meal, "food")
	var scroller := frontend_body.find_child("DailyActivitiesScroll", true, false) as ScrollContainer
	if interlude_engine == null or scroller == null:
		return
	var market := frontend_body.find_child("Daily_VisitMarket", true, false) as Button
	if market == null and _is_homestead_day() and _replay_part == 0 and selected_campaign == "love_beyond":
		var daily_town := scroller.get_child(0).get_child(0) as VBoxContainer
		market = _front_button(daily_town, "GO TO TOWN", _open_market.bind("daily"), 46)
		market.name = "Daily_VisitMarket"
	if market != null:
		market.tooltip_text = "Visit Cliffside for free. Alric's Forge and other shops are in town."
		_button_polish_icon(market, "market")
	var lead := str(current_profile.get("pov", "asmodeus"))
	var descriptions := {"Daily_Hunt": _daily_action_detail("hunt")}
	for action in current_profile.get("actions", []):
		var action_id := str(action.get("id", ""))
		descriptions["Daily_action_" + action_id] = _daily_action_detail(action_id)
	var active_roster = PartyEngine.new()
	active_roster.begin(save_data, ContentStore.read_dictionary(PARTY_CONFIG_PATH))
	var party: Array = []
	for member_id in active_roster.active:
		if member_id.is_empty():
			continue
		var sheet: Dictionary = active_roster.sheet(member_id, save_data)
		if member_id == lead:
			sheet.merge(interlude_engine.state, true)
		party.append({"name": sheet.get("name", member_id.capitalize()), "level": sheet.get("level", 1),
			"hp": sheet.get("hp", 0), "max_hp": sheet.get("max_hp", 100)})
	var gold := int(save_data.get("campaigns", {}).get("love_beyond", {}).get("economy", {}).get("gold", 0))
	if _is_homestead_day() and _replay_part == 0 and selected_campaign == "love_beyond":
		_home_projects_background()
		if _home_projects_available():
			var daily_home := scroller.get_child(0).get_child(0) as VBoxContainer
			var home_button:=_front_button(daily_home,"HOMESTEADING",_homestead_hub,46)
			home_button.name="DailyHomesteading"
			home_button.tooltip_text="Visit the illustrated homestead to cook, garden, fish, build, sculpt and decorate. No daily action used."
			_button_polish_icon(home_button,"market")
			var garden_status := HomeLife.garden(save_data)
			var garden_button := frontend_body.find_child("Daily_action_garden",true,false) as Button
			if garden_button != null:
				garden_button.disabled = not interlude_engine.can_spend_action() or garden_status.kind=="wait"
				garden_button.tooltip_text = str(garden_status.summary)+" · "+str(garden_status.notice)
	var quiet_area := _field_area()
	if _bond_context_valid(quiet_area) and not BondConversations.choices(save_data, quiet_area, _love_cleared_through()).is_empty():
		var daily := scroller.get_child(0).get_child(0) as VBoxContainer
		var moments := _front_button(daily, "QUIET MOMENTS  •  Free conversations", _show_bond_moments.bind(quiet_area), 46)
		moments.name = "DailyQuietMoments"
		moments.tooltip_text = "Optional character conversations. No food or daily actions used."
	if _replay_part == 0 and selected_campaign == "love_beyond" and WyvernCare.read(save_data).adopted and not _is_homestead_day():
		var daily_wyvern := scroller.get_child(0).get_child(0) as VBoxContainer
		var companion := WyvernCare.read(save_data)
		var care_button := _front_button(daily_wyvern, "WYVERN CARE  •  " + str(companion.name), _wyvern_care, 46)
		care_button.name = "DailyWyvernCare"
		care_button.tooltip_text = "Care for your household wyvern. No daily action cost."
	if _ability_safe() and not LoveAbilities.pending(save_data).is_empty():
		var daily_power := scroller.get_child(0).get_child(0) as VBoxContainer
		var recovery := _front_button(daily_power, "RECOVER POWER", _open_pending_power, 46)
		recovery.name = "DailyRecoverPower"
		recovery.tooltip_text = "Choose a fragment of your original power. Free, permanent, once per protagonist."
	var daily_state:Dictionary=interlude_engine.snapshot()
	if _is_homestead_day():daily_state["day"]=HomeLife.day(save_data)+1
	RoutineScreens.daily(self, scroller, daily_state, lead.capitalize(),
		str(current_profile.get("location", "Forest Camp")), int(current_profile.get("day_actions", 3)),
		gold, HOUSEHOLD.read(save_data), descriptions, party)


func _routine_paged_screen(back_id: String, extra: Array = []) -> void:
	RoutineScreens.paged(self, frontend_body.find_child(back_id, true, false) as Button, extra)


func _open_field_routes(id: String) -> void:
	var visit := field_visit
	super._open_field_routes(id)
	if field_visit != visit:
		_routine_paged_screen("FieldCancel")


func _bedtime_question() -> void:
	# The original Cliffside/forest bedtime menus predate Parts 7–17.
	# Ordinary dawn is optional, not a prerequisite to the next chapter.
	if _is_cliffside_day() or _is_homestead_day() or (interlude_mode and current_interlude_id.begins_with("forest_trails_")):
		var in_town := _is_cliffside_day()
		var at_home := _is_homestead_day()
		var part := _current_story_part()
		var subtitle := "Choose an ordinary morning or continue the story. No daily action, food or level requirement." if part >= 6 and part < 17 else ("Arc One is complete. Enjoy ordinary mornings or return to previously cleared chapters." if part >= 17 else "Return to the current story or enjoy another ordinary morning.")
		var title := "EVENING IN CLIFFSIDE" if in_town else ("EVENING AT THE CAVE HOMESTEAD" if at_home else "EVENING ON THE FOREST ROAD")
		var content := _party_panel(title, subtitle)
		_front_button(content, "AN ORDINARY DAY  •  Refresh activities", _ordinary_tomorrow, 52).name = "CliffsideOrdinaryTomorrow" if in_town else ("HomesteadOrdinaryTomorrow" if at_home else "ForestOrdinaryTomorrow")
		if part >= 6 and part < 9:
			var next := _front_button(content, "Exciting Day • Continue Part %d" % (part + 1), _continue_next_chapter, 52)
			next.name = "BedtimeContinueStory"
			next.tooltip_text = _chapter_readiness(part + 1)
		elif part >= 9:
			_arc_menu_button(content)
		elif _has_resumable_interlude():
			_front_button(content, "Resume Story", _resume_adventure, 52).name = "BedtimeResumeStory"
		if not in_town and not at_home:
			_front_button(content, "BACK TO ADVENTURE", _show_love_adventure, 48)
		_front_button(content, "NOT YET  •  Back to activities", _draw_interlude, 46)
	else:
		super._bedtime_question()
	if frontend_body.get_child_count() == 0:
		return
	var screen := frontend_body.get_child(0)
	var panel := screen.get_child(0) if screen is ScrollContainer else screen
	var content := panel.get_child(0) as VBoxContainer
	if content != null and content.get_child_count() > 0:
		# Keep the story action on the fixed footer, even on a phone where
		# ordinary-day controls may be the only item on the first page.
		var day_buttons: Array = []
		for child in content.get_children():
			if child is Button:
				if child.text.begins_with("AN ORDINARY DAY"):
					if not str(child.name) in ["CliffsideOrdinaryTomorrow", "ForestOrdinaryTomorrow", "HomesteadOrdinaryTomorrow"]:
						child.name = "BedtimeOrdinaryDay"
					child.tooltip_text = child.text
					child.text = "Ordinary Day"
					day_buttons.append(str(child.name))
				var authored_transition: bool = child.text.begins_with("AN EXCITING DAY")
				if authored_transition:
					child.name = "BedtimeContinueStory"
				if child.name in ["BedtimeContinueStory", "ArcOneContinueStory", "BedtimeResumeStory"]:
					if child.tooltip_text.is_empty():
						child.tooltip_text = child.text
					var label := "Continue Story" if authored_transition or child.name == "BedtimeResumeStory" else "Part %d" % (_current_story_part() + 1)
					child.text = "Exciting Day\n" + label
					day_buttons.append(str(child.name))
		RoutineScreens.paged(self, content.get_child(content.get_child_count() - 1) as Button, day_buttons)


func _open_training_menu() -> void:
	var version := training_menu_version
	super._open_training_menu()
	if training_menu_version == version:
		return
	var choice := frontend_body.find_child("TrainSelect_asmodeus", true, false) as Button
	if choice != null:
		var panel := choice.get_parent()
		RoutineScreens.paged(self, panel.get_child(panel.get_child_count() - 1) as Button)


func _open_training_for(trainee: String) -> void:
	var version := training_menu_version
	super._open_training_for(trainee)
	if training_menu_version != version:
		_routine_paged_screen("TrainCancel", ["TrainConfirm"])


func _button_polish_icon(button: Button, key: String) -> void:
	var graphic := _polish_icon(key)
	if graphic == null:
		return
	button.icon = graphic
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 22)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


const MarketCatalog := preload("res://scripts/core/market_catalog_view.gd")
var _market_view_state: Dictionary = {}
var _market_view_key := ""


const TOWN_ART := preload("res://assets/love_beyond/curated_chapters/arc1_continuation/cliffside_streets.webp")


func _guard_station_unlocked(data: Dictionary) -> bool:
	# Derive the gate from the existing durable secret encounter ledger.
	# Discovery, a loss, or mere chapter completion do not count.
	var record: Variant = data.get("campaigns", {}).get("love_beyond", {}).get(
		"secret_subchapters", {}).get("militia_gate", {})
	return record is Dictionary and record.get("cleared", false) == true


func _open_guard_station() -> void:
	if _replay_part != 0 or _completed_story_part() < 6 or not _guard_station_unlocked(save_data):
		return
	_economy_load()
	var quest := GuardBounties.definition()
	var record := GuardBounties.read(save_data)
	var stage := str(record.get("stage", ""))
	var routes: Array[Dictionary] = []
	if not quest.is_empty():
		var caption := str(quest.title) + (" · Cleared" if stage == "completed" else (" · Resume" if not stage.is_empty() else ""))
		routes.append({"label": caption, "id": "BountyQuietDeaths", "hint": "A dangerous investigation. Recommended Lv %d." % GuardBounties.recommended(selected_profile),
			"action": _bounty_open})
	var vanguard := Vanguard.read(save_data)
	var vg_stage := str(vanguard.get("stage",""))
	routes.append({"label":"The Crimson Vanguard" + (" · Cleared" if vanguard.get("rewarded",false) else (" · Resume" if not vg_stage.is_empty() else "")),
		"id":"BountyCrimsonVanguard","hint":"Caravan attacks. Recommended Lv %d." % Vanguard.recommended(selected_profile),"action":_vanguard_open})
	if WyvernCare.available(save_data):
		var trust := WyvernCare.read(save_data)
		routes.append({"label":"A Wyvern’s Trust" + (" · Cleared" if trust.adopted else (" · Resume" if trust.quest != "" else "")),
			"id":"BountyWyvernTrust","hint":"Scouts found the wyvern’s nest.", "action":_wyvern_quest})
	_render_market_view("guard_station", "cliffside_guard_station", {
		"mode": "station", "title": "Guard Station", "wallet": economy_engine.wallet(),
		"notice": "", "town_art": _area_texture(_area_definition("cliffside_guard_station")),
		"destinations": routes, "empty": "No requests posted yet.", "subtitle": "The captain’s quest board",
		"back": _market_menu})


func _town_destinations() -> Array[Dictionary]:
	var destinations: Array[Dictionary] = []
	var merchant_routes := {}
	for entry: Dictionary in economy_engine.merchants():
		var merchant_id := str(entry.get("id", ""))
		var label := str({"alric_smithy": "Alric’s Forge", "grocer": "Provisioner",
			"outfitter": "Outfitter", "herbalist": "Herbalist"}.get(merchant_id, entry.get("name", "Merchant")))
		merchant_routes[merchant_id] = {"label": label,
			"id": "MarketMerchant_" + merchant_id, "hint": str(entry.get("tagline", "")),
			"action": _market_buy_menu.bind(merchant_id)}
	for id in ["alric_smithy", "herbalist"]:
		if merchant_routes.has(id):
			destinations.append(merchant_routes[id])
			merchant_routes.erase(id)
	# The general store keeps the existing backpack resale rules.
	destinations.append({"label": "General Store", "id": "MarketSell",
		"hint": "Sell unequipped loot and spare gear from your shared backpack.", "action": _market_sell_menu})
	# A confirmed victory in Trouble at the Gate is the sole unlock.
	var station_open := _guard_station_unlocked(save_data)
	destinations.append({"label": "Guard Station", "id": "TownGuardStation",
		"hint": "Check the captain's quest board." if station_open else "Earn the captain's trust.",
		"disabled": not station_open, "action": _open_guard_station if station_open else Callable()})
	if IngredientGarden.shop_open(save_data):
		destinations.append({"label":"Joren’s Garden Shop","id":"TownGardenShop","hint":"Seeds, saplings, compost and gardening tools.","action":_garden_shop})
	if Fishing.available(save_data):
		destinations.append({"label":"Fishing Supplies","id":"TownFishingShop","hint":"Bait and rod upgrades.","action":_fishing_shop})
	if not station_open and WyvernCare.available(save_data):
		destinations.append({"label":"Militia Scout · Wyvern’s Trust", "id":"TownWyvernScout",
			"hint":"A public request after defending Cliffside; the Guard Station is not required.", "action":_wyvern_quest})
	for id in merchant_routes:
		destinations.append(merchant_routes[id])
	if economy_engine.market_unlocked():
		var ledger := HOUSEHOLD.read(save_data)
		destinations.append({"label": "Pantry · %dF / %dG" % [HOUSEHOLD.MARKET_FOOD, HOUSEHOLD.MARKET_PRICE],
			"id": "HouseholdBuyRations", "hint": "Stocks the couple's pantry, not battle healing items.",
			"disabled": economy_engine.wallet() < HOUSEHOLD.MARKET_PRICE or
				int(ledger["food"]) + HOUSEHOLD.MARKET_FOOD > HOUSEHOLD.capacity(ledger),
			"action": _buy_household_rations})
	return destinations


func _market_menu() -> void:
	_economy_load()
	_inventory_load()
	_render_market_view("market", "market_street", {"mode": "market", "title": "Cliffside",
		"notice": market_message, "wallet": economy_engine.wallet(), "destinations": _town_destinations(),
		"town_art": TOWN_ART, "subtitle": "Choose a destination · No daily action cost.", "back": _market_close})


func _market_close() -> void:
	if market_origin == "daily" and _is_homestead_day():
		_homestead_return()
	else:
		super._market_close()


func _market_buy_menu(merchant_id: String) -> void:
	_economy_load()
	_inventory_load()
	var merchant: Dictionary = economy_engine.merchant(merchant_id)
	if merchant.is_empty():
		_market_menu()
		return
	var subtitle := str(merchant.get("tagline", "Select an item to purchase."))
	if merchant.has("active_party_discount"):
		var percent := int(merchant["active_party_discount"]["percent"])
		subtitle = ("Friends and Family: %d%% off" if economy_engine.merchant_discount(merchant) > 0
			else "Bring Alric in your active party for %d%% off") % percent
	var items: Array[Dictionary] = []
	for offer: Dictionary in merchant.get("offers", []):
		var id := str(offer.get("item_id", ""))
		var definition: Dictionary = inventory_engine.definition(id)
		var price: int = economy_engine.offer_price(merchant_id, id)
		if definition.is_empty() or price <= 0:
			continue
		items.append(_market_item(id, definition, price, str(offer.get("group", "")), economy_engine.wallet() < price))
	var art: Texture2D
	if merchant_id == "alric_smithy":
		var path := "res://assets/love_beyond/dialogue_portraits/alric/neutral.webp"
		if ResourceLoader.exists(path, "Texture2D"):
			art = load(path) as Texture2D
	elif merchant_id == "herbalist":
		art = _area_texture(_area_definition("cliffside_herbalist"))
	_render_market_view(merchant_id, str(merchant.get("background", "market_street")), {
		"mode": "buy", "title": str(merchant.get("name", "Merchant")), "subtitle": subtitle,
		"tagline": str(merchant.get("tagline", "")), "notice": market_message, "wallet": economy_engine.wallet(),
		"items": items, "portrait": art, "back": _market_menu, "commit": _market_purchase_from_view.bind(merchant_id)})


func _market_sell_menu() -> void:
	_economy_load()
	_inventory_load()
	var items: Array[Dictionary] = []
	for id: String in inventory_engine.all_backpack_items():
		var price: int = economy_engine.resale_value(id)
		items.append(_market_item(id, inventory_engine.definition(id), price, "", price <= 0))
	for fish:String in Fishing.FISH:
		if Fishing.count(save_data,fish)>0:
			var f:Dictionary=Fishing.FISH[fish]
			items.append({"id":"fish_catch_"+fish,"name":str(f.name),"group":"Fresh fish","price":f.gold,"owned":Fishing.count(save_data,fish),"description":"Freshly caught. Can also be cooked or prepared into food.","effects":f.rarity,"disabled":false,"icon":preload("res://scripts/core/minigame_art.gd").fish(fish)})
	for f:Dictionary in Figurines.read(save_data).collection:
		var shown:=not Figurines.displayed_location(save_data,int(f.id)).is_empty()
		var value:=Figurines.price(f)
		items.append({"id":"figurine:"+str(f.id),"name":str(f.name),"group":"Sculptures","price":value,"owned":1,
			"description":"Displayed at home — store it first." if shown else "Hand-carved collectible.",
			"effects":Figurines.grade(int(f.quality))+" · "+str(f.quality)+"/100" if f.has("quality") else "Ungraded carving",
			"disabled":shown or value<=0,"icon":FigureArt.volume_texture(f.design) if f.design.has("sprite_png") else _polish_icon("accessory")})
	_render_market_view("sell", "cliffside_general_store", {"mode": "sell", "title": "General Store",
		"subtitle": "Sell loot, spare gear or sculptures. Equipped and displayed items are protected.", "notice": market_message,
		"tagline": "Trade your spoils for gold.", "portrait": _area_texture(_area_definition("cliffside_general_store")),
		"wallet": economy_engine.wallet(), "items": items, "empty": "The backpack is empty.",
		"back": _market_menu, "commit": _market_sell_with_figures})


func _market_sell_with_figures(item_id:String)->void:
	if item_id.begins_with("fish_catch_"):
		if selected_campaign!="love_beyond" or _replay_part!=0 or _market_view_key!="sell":return
		var fish:=item_id.trim_prefix("fish_catch_")
		var c:=Fishing.consume(save_data,fish,"sell")
		if not c.is_empty() and (party_disable_disk_writes or _write_campaign_save(c)):
			save_data=c;market_message="Sold "+str(Fishing.FISH[fish].name)+"."
		else:market_message="Fish not available."
		_market_sell_menu();return
	if not item_id.begins_with("figurine:"):
		_market_sell(item_id);return
	# Never mutate a replay/challenge or another campaign.
	if selected_campaign!="love_beyond" or _replay_part!=0:return
	var id:=int(item_id.trim_prefix("figurine:"))
	var f:=Figurines.find(save_data,id)
	var candidate:=Figurines.sell(save_data,id)
	if not candidate.is_empty() and (party_disable_disk_writes or _write_campaign_save(candidate)):
		save_data=candidate
		market_message="Sold "+str(f.name)+" for "+str(Figurines.price(f))+" gold."
	else:market_message="Cannot sell a displayed or missing figurine."
	_market_sell_menu()

func _market_after_sale() -> void:
	_market_sell_menu()


func _market_purchase_from_view(item_id: String, merchant_id: String) -> void:
	_market_buy(merchant_id, item_id)


func _market_item(id: String, definition: Dictionary, price: int, group: String, unavailable: bool) -> Dictionary:
	var slot := str(definition.get("slot_type", ""))
	var icon := "accessory"
	match slot:
		"focus": icon = "focus"
		"armor": icon = "armor"
		"tool_upgrade", "weapon": icon = "weapon"
		"food": icon = "food"
	if str(definition.get("category", "")) == "consumable" and slot != "food":
		icon = "heal"
	var stats: Array[String] = []
	for stat in ["attack", "defense", "speed"]:
		var bonus := int(definition.get("bonuses", {}).get(stat, 0))
		if bonus != 0:
			stats.append("%+d %s" % [bonus, stat])
	if int(definition.get("heal", 0)) > 0:
		stats.append("+%d HP" % int(definition["heal"]))
	for compatible in definition.get("compatible", []):
		stats.append(str(compatible).capitalize() + " only")
	return {"id": id, "name": str(definition.get("name", id)), "group": group, "price": price,
		"owned": inventory_engine.backpack_count(id), "description": str(definition.get("description", "")),
		"effects": " · ".join(stats), "disabled": unavailable, "icon": _polish_texture(VANGUARD_ART+"insignia.png") if id==Vanguard.REWARD else _polish_icon(icon)}


func _render_market_view(key: String, background: String, data: Dictionary) -> void:
	if _home_test_active:
		data["subtitle"]="TEMPORARY TEST • No campaign progress saved"
	var focus_id := ""
	var focused := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused):
		focus_id = str(focused.name)
	_prepare_campaign_screen()
	_set_area_background(background)
	if key != _market_view_key:
		_market_view_state.clear()
		_market_view_key = key
	var view := MarketCatalog.new()
	view.name = "MarketCatalogView"
	view.host_body = frontend_body
	view.old_min = frontend_body.custom_minimum_size
	view.state = _market_view_state
	view.model = data
	frontend_body.add_child(view)
	var keeper := view.find_child(focus_id, true, false) as Button if focus_id != "" else null
	if is_instance_valid(keeper) and not keeper.disabled:
		keeper.grab_focus.call_deferred()


var sculpture_preview: TextureRect


func _result(won: bool) -> void:
	super._result(won)
	if story_mode:
		for child in action_row.get_children():
			if child is Button and child.text.to_lower() == "back to title":
				child.hide()


func _show_event() -> void:
	# A scripted screen transition must never leave an obsolete modal over
	# the next story event. Unchosen powers remain available in the menu.
	if is_instance_valid(_love_abilities) and _love_abilities.visible:
		_love_abilities.dismiss()
	_devotee_banter_clear()
	_clear_story_illustration()
	if _replay_part != 0 and event_index >= _replay_end:
		if _replay_part == 4 and event_index < story_events.size() and _secret_dispatch(story_events[event_index]):
			return
		_leave_love_replay(true)
		return
	if story_mode and event_index >= 0 and event_index < story_events.size():
		if _secret_dispatch(story_events[event_index]):
			return
		_mark_early_replay_clear(story_events[event_index])
	if is_instance_valid(sculpture_preview):
		sculpture_preview.hide()
	scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	super._show_event()
	if not story_mode or event_index < 0 or event_index >= story_events.size():
		_vn_cancel_auto()
		_clear_arc_finale()
		return
	var event: Dictionary = story_events[event_index]
	_present_arc_finale(str(event.get("arc_key", "")))
	if not frontend.visible and not bear_mode and not hunt_mode and not alley_mode:
		_present_story_illustration(event)
	if _replay_part != 0:
		subheading.text += "  •  REPLAY"
	if not frontend.visible and not bear_mode and not hunt_mode and not alley_mode and str(event.get("kind", "")) in ["line", "title", "arc_end"]:
		if event.get("kind") == "title":
			var part := int(event.get("arc_part", 0))
			if part == 0:
				part = EARLY_CHAPTER_TITLES.find(event.get("part", "")) + 1
			if part > 0:
				message.text = _chapter_readiness(part, _replay_part != 0)
		_open_story_reader()
		if event.get("kind") == "line":
			_vn_show_line(false)
		else:
			_vn_cancel_auto()
	else:
		_vn_cancel_auto()


func _present_arc_finale(cue: String) -> void:
	if cue != ArcFinale.TOWER_REACTION and cue != ArcFinale.TOWER_SIGN and not cue.begins_with("17/"):
		_clear_arc_finale()
		return
	if not is_instance_valid(_arc_finale):
		_arc_finale = ArcFinale.new()
		add_child(_arc_finale)
		_arc_finale.setup(scene_image)
	if (cue == ArcFinale.TOWER_REACTION or cue == ArcFinale.TOWER_SIGN) and portrait_left.visible:
		# Keep the listener readable without pulling focus from the sign.
		portrait_left.modulate = Color(0.82, 0.75, 0.78, 0.91)
	_arc_finale.show_beat(cue, bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)))


func _clear_arc_finale() -> void:
	if is_instance_valid(_arc_finale):
		_arc_finale.clear()


func _prepare_campaign_screen() -> void:
	_devotee_banter_clear()
	_vn_cancel_auto()
	_clear_story_illustration()
	_clear_arc_finale()
	if _reader != null and _reader.active:
		_reader.close()
		_fit_story_controls()
	if is_instance_valid(sculpture_preview):
		sculpture_preview.hide()
	scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	super._prepare_campaign_screen()


func _arc_interaction(beat: Dictionary, inspection: String = "") -> void:
	super._arc_interaction(beat, inspection)
	_open_story_reader(false)
	_vn_cancel_auto()
	if not inspection.is_empty():
		VnArchive.note("love_beyond",str(beat.get("arc_key","interaction"))+":"+inspection.sha256_text().left(10),"Inspect",str(message.text))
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


func _bond_sprite(sprite_id: String) -> Texture2D:
	if sprite_id == WyvernCare.COMPANION:
		var actual := frontend_body.find_child("BattlerSprite_" + sprite_id,true,false) as TextureRect
		if actual != null and actual.texture != null: return actual.texture
		return _polish_texture("res://assets/love_beyond/pixel_battles/actions/household_wyvern_idle_base.png")
	var view := frontend_body.find_child("BattlerSprite_" + sprite_id, true, false) as TextureRect
	return view.texture if view != null else null


func _party_bond_use(id: String, target_index: int) -> void:
	if is_instance_valid(_bond_cinematic) or not party_battle_active or party_battle == null or party_battle.finished:
		return
	var engine: RefCounted = party_battle
	var definition: Dictionary = {}
	for option in engine.bond_options():
		if str(option.get("id", "")) == id:
			definition = option
			break
	var roles: Array = definition.get("partners", [])
	var visuals := {"lead": _bond_sprite(str(roles[0])) if roles.size() >= 2 else null,
		"partner": _bond_sprite(str(roles[1])) if roles.size() >= 2 else null, "foes": [],
		"foe_falls": [], "backdrop": scene_image.texture}
	var foe_indices: Array[int] = []
	var foe_hp_before: Array[int] = []
	var valid_targets: Array = engine.bond_targets(id)
	var is_area := str(definition.get("target", "")) == "all"
	var effect_labels := {"enemy_labels": [], "ally_labels": []}
	for i in range(engine.enemies.size()):
		var enemy: Dictionary = engine.enemies[i]
		effect_labels["enemy_labels"].append(str(enemy.get("name", "")))
		if valid_targets.has(i) and (is_area or target_index == i):
			visuals["foes"].append(_bond_sprite(str(enemy.get("id", ""))))
			foe_indices.append(i)
			foe_hp_before.append(int(enemy.get("hp", 0)))
	for ally in engine.allies:
		effect_labels["ally_labels"].append(str(ally.get("name", "")))
	var committed: bool
	if adventure_battling:
		committed = _do_adventure_turn("bond", id, target_index)
	else:
		var result: Dictionary = engine.use_bond(id, target_index)
		committed = bool(result.get("ok", false))
		if not committed:
			engine.last_log = str(result.get("message", "That Bond Ultimate is unavailable."))
		_party_battle_draw()
	if not committed or definition.is_empty():
		return
	var presentation: Dictionary = engine.last_bond_resolution.duplicate(true)
	var direct_damage: Dictionary = presentation.get("enemy_deltas", {})
	for slot in foe_indices.size():
		# Attribute only direct damage to the cinematic. Post-turn scorch
		# and other enemy-phase effects already reflect on the main field.
		visuals["foe_falls"].append(foe_hp_before[slot] + int(direct_damage.get(foe_indices[slot], 0)) <= 0)
	presentation.merge(effect_labels, true)
	_bond_cinematic = BondCinematic.new()
	add_child(_bond_cinematic)
	_bond_cinematic.closed.connect(func() -> void: _bond_cinematic = null)
	_bond_cinematic.show_bond(definition, visuals, presentation)


func _party_guard_ally(target_index: int) -> void:
	if is_instance_valid(_bond_cinematic) or not party_battle_active or party_battle == null or party_battle.finished:
		return
	var engine: RefCounted = party_battle
	var old := _party_enemy_checkpoint()
	if adventure_battling:
		_do_adventure_turn("guard_ally", "", target_index)
	else:
		var before := _combat_hp_snapshot()
		var result: Dictionary = engine.guard_ally(target_index)
		if not bool(result.get("ok", false)):
			engine.last_log = str(result.get("message", "That ally cannot be guarded."))
		_party_battle_draw()
		_combat_animate_changes(before)
	_play_party_enemy_replies(engine, old)


func _party_battle_use(move_id: String, target_index: int) -> void:
	if is_instance_valid(_bond_cinematic):
		return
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
			reply_times[key] = reply_start + CombatPoseFX.COUNTER_HIT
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
		var foe_id := str(foe["id"])
		if foe_id == "cliffside_wyvern" and str(foe.get("boss_phase", "")) == "grounded":
			var art := frame.get_node_or_null("BattlerSprite_cliffside_wyvern") as TextureRect
			if art != null:
				_set_wyvern_pose(art, "marked")
				var landing := art.create_tween()
				landing.tween_interval(delay + CombatPoseFX.COUNTER_HIT)
				if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
					landing.tween_callback(_set_wyvern_pose.bind(art, "recover"))
					landing.tween_interval(0.14)
				landing.tween_callback(_set_wyvern_pose.bind(art, "grounded"))
		if foe_id == "tavia_valoryn":
			var tavia_art := frame.get_node_or_null("BattlerSprite_tavia_valoryn") as TextureRect
			if tavia_art != null: tavia_art.set_meta(&"tavia_signature",foe.get("last_tavia_signature",true))
		if str(foe.get("boss_rule", "")) == "azrael_gravity" and is_instance_valid(victim):
			var impact := victim.create_tween()
			impact.tween_interval(delay + 0.12)
			impact.tween_callback(CombatAudio.play.bind(victim, "gravity"))
		CombatPoseFX.party_enemy_reply(frame, victim, foe_id, delay)
		_secret_enemy_pose(frame, foe_id, delay)
		delay += 0.105


func _party_battle_use_food(slot_index: int, target_index: int) -> void:
	if is_instance_valid(_bond_cinematic):
		return
	var engine: RefCounted = party_battle
	var old := _party_enemy_checkpoint()
	super._party_battle_use_food(slot_index, target_index)
	_play_party_enemy_replies(engine, old)


func _party_battle_switch(reserve_id: String) -> void:
	if is_instance_valid(_bond_cinematic):
		return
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
		if is_instance_valid(bear_bar):
			bear_bar.show()
			bear_hp_label.show()
		EnemyMotion.configure(actor_sprite, actor_id, 0, 1.0, true)
		EnemyMotion.configure(enemy_sprite, target_id, 0, -1.0, true)
		if not alley_mode:
			_ground_legacy_duel.call_deferred()


func _draw_hunt() -> void:
	if hunt_mode and duel != null and _replay_part == 0:
		_record_encounter_intel([duel.enemy])
	# The routine menu hides the old story panel. Restore its own battle
	# controls before placing the sprites above that panel again.
	_restore_story_dialogue()
	super._draw_hunt()
	if hunt_mode and duel != null:
		_button("Inspect", _inspect_hunt)


func _inspect_hunt() -> void:
	if not hunt_mode or duel == null:
		return
	_clear_buttons()
	speaker.text = hunt_enemy_name.to_upper()
	message.text = "HP %d/%d. %s" % [duel.enemy_hp, duel.enemy_max_hp, EnemyIntel.note(duel.enemy)]
	_button("Back", _draw_hunt)
	_button("Abilities", _love_combat_abilities)


func _draw_battle_preview() -> void:
	_restore_story_dialogue()
	super._draw_battle_preview()


func _ground_legacy_duel() -> void:
	if alley_mode or _intro_duel != null or not is_instance_valid(pixel_layer) or not pixel_layer.visible:
		return
	var deck := _legacy_dialogue_frame()
	if deck == null or not deck.is_visible_in_tree():
		return
	var field_h := pixel_layer.size.y
	var field_top := pixel_layer.get_global_rect().position.y
	var deck_top := deck.get_global_rect().position.y - field_top
	var roof := field_h * 0.20
	if is_instance_valid(boss_hud) and boss_hud.is_visible_in_tree():
		roof = maxf(roof, boss_hud.get_global_rect().end.y - field_top + 5.0)
	if deck_top < roof + 24.0:
		return
	for sprite in [actor_sprite, enemy_sprite]:
		if not is_instance_valid(sprite) or not sprite.is_visible_in_tree():
			continue
		var normal_top: float = sprite.anchor_top * field_h
		var normal_bottom: float = sprite.anchor_bottom * field_h
		var floor_y := minf(deck_top - 7.0, normal_bottom + (14.0 if field_h <= 440.0 else 27.0))
		var height_y := minf(normal_bottom - normal_top, floor_y - roof)
		if height_y > 20.0:
			if not sprite.has_meta(&"legacy_ground_offsets"):
				sprite.set_meta(&"legacy_ground_offsets", Vector2(sprite.offset_top, sprite.offset_bottom))
			sprite.offset_top = floor_y - height_y - normal_top
			sprite.offset_bottom = floor_y - normal_bottom


func _hide_pixel_stage() -> void:
	for sprite in [actor_sprite, enemy_sprite]:
		if is_instance_valid(sprite) and sprite.has_meta(&"legacy_ground_offsets"):
			var previous: Vector2 = sprite.get_meta(&"legacy_ground_offsets")
			sprite.offset_top = previous.x
			sprite.offset_bottom = previous.y
			sprite.remove_meta(&"legacy_ground_offsets")
	_clear_intro_duel()
	if is_instance_valid(pixel_layer):
		for child in pixel_layer.get_children():
			if child.is_in_group(&"legacy_technique_fx"):
				child.hide()
				child.queue_free()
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
	var hit := 0.12
	var fighter_id := str(duel.player.get("id", "asmodeus"))
	if duel.last_player_delta < 0:
		hit = CombatPoseFX.legacy_action(pixel_layer, actor_sprite, enemy_sprite, fighter_id, move_id, "damage")
	elif move_id in ["heal", "ice_guard"]:
		hit = CombatPoseFX.legacy_action(pixel_layer, actor_sprite, actor_sprite, fighter_id, move_id,
			"heal" if move_id == "heal" else "guard")
	if duel.last_player_delta < 0:
		if int(duel.enemy_hp) <= 0:
			EnemyMotion.leave_stage(enemy_sprite, hit)
			if is_instance_valid(bear_bar):
				bear_bar.hide()
				bear_hp_label.hide()
		else:
			EnemyMotion.stagger(enemy_sprite, hit, move_id == "black_ice")
	if duel.last_enemy_action != "":
		var reply_at := maxf(delay, hit + 0.06)
		EnemyMotion.reply(enemy_sprite, reply_at, duel.last_enemy_action == "heal")
		if duel.last_enemy_delta < 0:
			CombatPoseFX.enemy_impact(CombatPoseFX.legacy_anchor(pixel_layer, actor_sprite), str(duel.enemy.get("id", "")), reply_at)
			EnemyMotion.stagger(actor_sprite, reply_at + 0.15)


func _turn(move_id: String) -> void:
	var was_busy := busy_animating
	if not was_busy and duel is EpisodeZeroDuel and not duel.can_use(move_id):
		return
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
	var placeholders := [enemy_placeholder, extra_thug_label, joren_boss_label]
	EnemyMotion.configure(actor_sprite, "haniel" if int(wave_engine.wave) == 1 else "asmodeus", 0, 1.0, true)
	EnemyMotion.configure(ally_sprite, "alric", 1, 1.0, true)
	for index in range(sprites.size()):
		if index < wave_engine.enemies.size() and int(wave_engine.enemies[index]["hp"]) > 0:
			EnemyMotion.configure(sprites[index], ids[index], index, -1.0, true)
		else:
			EnemyMotion.stop(sprites[index])
			sprites[index].hide()
			placeholders[index].hide()


func _draw_alley() -> void:
	if alley_mode and _replay_part == 0:
		_record_encounter_intel([{"id":"bandit_thug"}, {"id":"bandit_club"}])
	super._draw_alley()
	if alley_mode and wave_engine != null:
		_alley_enemy_motion()
		_button("Inspect", _inspect_alley)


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
		if hp_now < enemy_hp_before[index]:
			var by_hammer := index == alric_target
			var hit_time := CombatPoseFX.legacy_action(pixel_layer, ally_sprite if by_hammer else actor_sprite,
				sprites[index], "alric" if by_hammer else ("haniel" if int(wave_engine.wave) == 1 else "asmodeus"),
				"hammer" if by_hammer else move_id, "damage", 0.09 if by_hammer else 0.0)
			if hp_now <= 0:
				EnemyMotion.leave_stage(sprites[index], hit_time)
			else:
				EnemyMotion.stagger(sprites[index], hit_time, by_hammer or move_id == "black_ice")
		if hp_now > 0:
			EnemyMotion.reply(sprites[index], delay)
			delay += 0.083
	if int(wave_engine.player_hp) < player_before:
		EnemyMotion.stagger(actor_sprite, 0.36, true)
	if int(wave_engine.alric_hp) < alric_before:
		EnemyMotion.stagger(ally_sprite, 0.36, true)


func _new_first_duel() -> RefCounted:
	return EpisodeZeroDuel.new()


func _draw_battle() -> void:
	if bear_mode and duel != null and _replay_part == 0:
		_record_encounter_intel([duel.enemy])
	_clear_story_illustration()
	super._draw_battle()
	if bear_mode and not bear_busy and duel != null:
		_button("Inspect", _inspect_bear)
	if not duel is EpisodeZeroDuel or _intro_duel == null:
		return
	heading.text = "EPISODE 0  ·  THE FIRST DUEL"
	var cue: String = duel.forecast()
	_intro_duel.enemy_charging = duel.charging()
	subheading.text = cue if not cue.is_empty() else "%s vs %s  ·  Full Power Lv. %d  ·  %s" % [
		fighter, opponent, EpisodeZeroDuel.FULL_POWER_LEVEL, str(selected_profile.get("name", "Normal"))]
	if int(duel.round_number) == 1:
		message.text = last_message + "\nWatch for a charged strike. Guard it to earn a stronger counter."
	for index in range(mini(action_row.get_child_count(), duel.player_moves().size())):
		var button := action_row.get_child(index) as Button
		var move: Dictionary = duel.player_moves()[index]
		var wait := int(duel.cooldown) if int(move.get("cooldown", 0)) > 0 else 0
		var marker := " · %dT" % wait if wait > 0 else (" · %d" % int(move.get("power", 0)) if move.kind == "damage" else "")
		button.name = "EpisodeZeroMove_" + str(move.id)
		button.set_meta(&"episode_zero_labels", [str(move.name) + marker, str(move.short) + marker])
		button.tooltip_text = ("%s. Two-turn cooldown." % move.name if int(move.get("cooldown", 0)) > 0 else str(move.name))
		button.disabled = wait > 0
	(_intro_duel.get_meta(&"duel_log") as IntroDuelLog).fit_commands()
	if _intro_duel.get_node_or_null("EpisodeAbilityInspect") == null:
		var inspect := Button.new()
		inspect.name = "EpisodeAbilityInspect"
		inspect.text = "Abilities"
		inspect.add_theme_font_size_override("font_size", 12)
		_intro_duel.add_child(inspect)
		inspect.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		inspect.offset_left = -80
		inspect.offset_right = -4
		inspect.offset_top = 3
		inspect.offset_bottom = 28
		inspect.pressed.connect(_love_combat_abilities)


func _show_intro_duel(actor_id: String, target_id: String) -> void:
	portraits.hide()
	pixel_layer.hide()
	stage_spacer.hide()
	if _shallow_story_layout:
		subheading.text = "%s vs %s  ·  %s" % [actor_id.capitalize(), target_id.capitalize(),
			str(selected_profile.get("name", "Normal")).capitalize()]
	if _intro_duel == null or _intro_duel.player_id != actor_id:
		_clear_intro_duel()
		_intro_music_stopped = false
		var stack := portraits.get_parent() as VBoxContainer
		_intro_duel = IntroDuelStage.new()
		_intro_duel.configure(actor_id, target_id)
		_intro_duel.custom_minimum_size.y = 86.0 if get_viewport_rect().size.y < 430.0 else (115.0 if _shallow_story_layout else 195.0)
		stack.add_child(_intro_duel)
		stack.move_child(_intro_duel, portraits.get_index() + 1)
		var combat_log := IntroDuelLog.new()
		combat_log.attach(message, action_row)
		_intro_duel.set_meta(&"duel_log", combat_log)
	else:
		(_intro_duel.get_meta(&"duel_log") as IntroDuelLog).fit_commands()
	_refresh_intro_hp()


func _clear_intro_duel() -> void:
	if is_instance_valid(_episode_zero_clash):
		_episode_zero_clash.hide()
		_episode_zero_clash.queue_free()
		_episode_zero_clash = null
	if _intro_duel == null:
		return
	var combat_log := _intro_duel.get_meta(&"duel_log", null) as IntroDuelLog
	if is_instance_valid(combat_log):
		combat_log.restore_source()
		combat_log.get_parent().remove_child(combat_log)
		combat_log.queue_free()
	_intro_duel.get_parent().remove_child(_intro_duel)
	_intro_duel.queue_free()
	_intro_duel = null
	busy_animating = false


func _refresh_intro_hp(_value: float = 0.0) -> void:
	if _intro_duel != null:
		_intro_duel.update_health("haniel", haniel_hp.value, haniel_hp.max_value)
		_intro_duel.update_health("asmodeus", asmodeus_hp.value, asmodeus_hp.max_value)


func _play_intro_move(kind: String, outcome: Dictionary) -> void:
	if duel is EpisodeZeroDuel and bool(outcome.get("finished", false)):
		var stage := _intro_duel
		_stop_duel_music()
		_episode_zero_clash = EpisodeZeroClash.new()
		add_child(_episode_zero_clash)
		_episode_zero_clash.closed.connect(func():
			_episode_zero_clash = null
			if is_instance_valid(stage) and stage == _intro_duel and busy_animating:
				stage._storm_coda(Callable())
				var tail := stage.create_tween()
				tail.tween_interval(IntroDuelStage.STORM_BEAT)
				tail.tween_callback(_finish_battle.bind(bool(outcome.get("victory", false))))
		, CONNECT_ONE_SHOT)
		_episode_zero_clash.show_clash()
		return
	var duration := _intro_duel.present_turn(_intro_move_id, kind, int(duel.last_player_delta),
		str(duel.last_enemy_action), int(duel.last_enemy_delta), bool(outcome.get("finished", false)),
		_stop_duel_music)
	var timing := _intro_duel.create_tween()
	timing.tween_interval(duration)
	timing.tween_callback(_finish_animated_turn.bind(outcome))


func _stop_duel_music() -> void:
	_intro_music_stopped = true
	# Also works in the build that doesn't ship the optional soundtrack.
	var player := get_node_or_null("BattleMusic")
	if player != null and player.has_method("stop_immediate"):
		player.call("stop_immediate")
	elif player != null and player.has_method("request"):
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
		if bool(outcome.get("victory", false)):
			_intro_duel.dismiss_defeated_opponent()
		transition.tween_interval(IntroDuelStage.STORM_BEAT)
		transition.tween_callback(_finish_battle.bind(bool(outcome.get("victory", false))))
	else:
		transition.tween_interval(0.36)
		transition.tween_callback(_resume_battle)


const SecretLeveling = preload("res://scripts/core/character_leveling.gd")
const SECRET_PATH := "res://data/encounters/secret_subchapters.json"
var _secret_current: Dictionary = {}
var _secret_seen := {}
var _replay_secret_seen := {}
var _secret_archive := false
var _secret_page := 0


func _begin_with_difficulty(chosen: String, enemy_name: String, difficulty_id: String) -> void:
	_secret_seen.clear()
	super._begin_with_difficulty(chosen, enemy_name, difficulty_id)


func _secret_rows() -> Array:
	return ContentStore.read_dictionary(SECRET_PATH).get("encounters", [])


func _secret_ledger(data: Dictionary) -> Dictionary:
	return data["campaigns"].get_or_add("love_beyond", {}).get_or_add("secret_subchapters", {})


func _secret_anchor(beat: Dictionary) -> Dictionary:
	for row: Dictionary in _secret_rows():
		var anchor: String = row["anchor"]
		if anchor.begins_with("part:"):
			if beat.get("kind") == "title" and int(beat.get("arc_part", 0)) == int(row["part"]):
				return row
		else:
			var key := anchor.get_slice(":", 0)
			if str(beat.get(key, "")).begins_with(anchor.substr(key.length() + 1)):
				return row
	return {}


func _story_choice_pending(beat: Dictionary) -> bool:
	var row := _secret_anchor(beat)
	return not row.is_empty() and not _secret_seen.has(row["id"])


func _secret_dispatch(beat: Dictionary) -> bool:
	var row := _secret_anchor(beat)
	if row.is_empty() or _secret_seen.has(row["id"]):
		return false
	_secret_seen[row["id"]] = true
	_clear_arc_finale()
	_clear_buttons()
	var content := _title_panel("LOVE BEYOND", row["introduction"])
	_front_button(content, row["bypass"], _vn_secret_choice.bind(row, false, str(row["bypass"])), 47).name = "SecretBypass"
	if row["id"] == "militia_gate":
		_front_button(content, "Explain why you’re here", _vn_secret_choice.bind(row, false, "Explain why you’re here"), 47)
	_front_button(content, row["challenge"], _vn_secret_choice.bind(row, true, str(row["challenge"])), 47).name = "SecretTrigger"
	return true


func _secret_phase_cut_in() -> void:
	if not party_battle_active or party_battle == null or party_battle.finished or _secret_current.get("id", "") != "azrael_michael":
		return
	if party_battle.has_meta(&"secret_phase_seen") or party_battle.enemies.is_empty():
		return
	var foe: Dictionary = party_battle.enemies[0]
	if int(foe["hp"]) * 2 > int(foe["max_hp"]):
		return
	party_battle.set_meta(&"secret_phase_seen", true)
	var path := "res://assets/secret_subchapters/azrael_michael_phase.webp"
	if not ResourceLoader.exists(path) or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var plate := TextureRect.new()
	plate.name = "SecretPhaseCutIn"
	plate.texture = load(path)
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.z_index = 3
	frontend_body.add_child(plate)
	plate.set_as_top_level(true)
	var viewport := get_viewport_rect().size
	plate.position = Vector2(viewport.x * 0.20, viewport.y * 0.12)
	plate.size = Vector2(viewport.x * 0.60, viewport.y * 0.49)
	plate.modulate.a = 0.0
	var timing := plate.create_tween()
	timing.tween_property(plate, "modulate:a", 0.98, 0.14)
	timing.tween_interval(0.42)
	timing.tween_property(plate, "modulate:a", 0.0, 0.20)
	timing.tween_callback(func():
		VnArchive.note_art("love_beyond", path, "Azrael vs Michael · Phase two")
		plate.queue_free())


func _secret_enemy_pose(frame: Control, id: String, delay: float) -> void:
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + id) as TextureRect
	if sprite == null:
		return
	var key := "azrael" if id in ["azrael_trial", "azrael_boss"] else id
	var strike := CombatPoseFX._motion_frame(key, ["release", "attack"])
	if strike == null:
		strike = _polish_texture("res://assets/sprites/secret/%s_attack.png" % id)
	if strike == null:
		return
	var idle := sprite.texture
	var ready := CombatPoseFX._motion_frame(key, ["ready", "windup"])
	var recovery := CombatPoseFX._motion_frame(key, ["recover", "recovery"])
	var timing := sprite.create_tween()
	timing.tween_interval(delay)
	if ready != null:
		timing.tween_callback(SpriteFacing.pose.bind(sprite, ready))
	timing.tween_interval(CombatPoseFX.COUNTER_HIT)
	timing.tween_callback(SpriteFacing.pose.bind(sprite, strike))
	timing.tween_interval(0.10)
	if recovery != null:
		timing.tween_callback(SpriteFacing.pose.bind(sprite, recovery))
	timing.tween_interval(0.12)
	timing.tween_callback(SpriteFacing.pose.bind(sprite, idle))


func _set_area_background(area_id: String) -> void:
	_clear_story_illustration()
	super._set_area_background(area_id)
	if _secret_current.is_empty() or not party_battle_active:
		return
	var art: String = {
		"uriel_michael":"part_07/00_michael_office.webp",
		"azrael_michael":"part_07/00_michael_office.webp",
		"trial_resolve":"arc1_continuation/ruined_tower_interior.webp",
		"joren_spar":"arc1_continuation/homestead.webp",
	}.get(_secret_current["id"], "")
	var path := "res://assets/love_beyond/curated_chapters/" + art
	if not art.is_empty() and ResourceLoader.exists(path):
		scene_image.texture = load(path)
		scene_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _secret_archive_show() -> void:
	var content := _title_panel("SECRET SUBCHAPTERS", "Discover new encounters in the story or through Chapter Select.")
	var ledger: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {}).get("secret_subchapters", {})
	var rows := _secret_rows()
	for i in range(_secret_page * 3, mini(rows.size(), _secret_page * 3 + 3)):
		var row: Dictionary = rows[i]
		if ledger.has(row["id"]):
			_front_button(content, row["title"], _secret_start.bind(row, true), 46)
		else:
			var mystery := _front_button(content, "Undiscovered • Part %d" % row["part"], _secret_archive_show, 46)
			mystery.disabled = true
	var nav := HBoxContainer.new()
	content.add_child(nav)
	if _secret_page > 0:
		_front_button(nav, "Previous", _secret_archive_flip.bind(-1), 42)
	if (_secret_page + 1) * 3 < rows.size():
		_front_button(nav, "Next", _secret_archive_flip.bind(1), 42)
	_front_button(content, "Back to Chapter Select", _show_love_chapters.bind(false), 43)


func _secret_archive_flip(delta: int) -> void:
	_secret_page += delta
	_secret_archive_show()


func _secret_write(row: Dictionary, won: bool) -> bool:
	var original := _replay_original_save if _replay_part != 0 else save_data
	var candidate := original.duplicate(true)
	var ledger := _secret_ledger(candidate)
	var id: String = row["id"]
	var existing: Dictionary = ledger.get(id, {})
	var payout: bool = won and _replay_part == 0 and not _secret_archive and not existing.get("rewarded", false)
	var unlock: String = row["unlock"]
	if not existing.is_empty() and (not won or (existing.get("cleared", false) and not payout)):
		return true
	ledger[id] = {"cleared": won or existing.get("cleared", false), "rewarded": payout or existing.get("rewarded", false)}
	var love: Dictionary = candidate["campaigns"]["love_beyond"]
	if won and not unlock.is_empty():
		love.get_or_add("arc1_story_flags", {})["secret_" + unlock] = true
	if payout:
		var econ: Dictionary = love.get_or_add("economy", {})
		econ["gold"] = int(econ.get("gold", 0)) + int(row["gold"])
		_secret_pay_rewards(love, row)
	if not super._write_campaign_save(candidate):
		return false
	if _replay_part != 0:
		_replay_original_save = candidate
	else:
		save_data = candidate
	_note_committed_unlocks(candidate)
	return true


func _secret_pay_rewards(love: Dictionary, row: Dictionary) -> void:
	# Progression is paid only once in live play; replay commits the ledger alone.
	var progression: Dictionary = love.get_or_add("progression", {})
	for id: String in row["allies"]:
		var xp := int(row["xp"])
		if xp > 0:
			progression[id] = SecretLeveling.grant_xp(progression.get(id, {}), xp)["progress"]
	if row["id"] == "joren_spar":
		var practice: Dictionary = love.get_or_add("training", {}).get_or_add("joren", {})
		practice["points"] = int(practice.get("points", 0)) + 5
	var food := int(row["food"])
	if food > 0:
		var pantry: Dictionary = love.get_or_add("household_food", {})
		pantry["food"] = mini(99, int(pantry.get("food", 4)) + food)


func _secret_start(row: Dictionary, archive: bool) -> void:
	_secret_archive = archive
	if not _secret_write(row, false):
		_secret_current = row
		var error := _title_panel("SAVE UNAVAILABLE", "The secret encounter was not started.")
		_front_button(error, "Continue", _secret_leave, 45)
		return
	_secret_current = row
	var content := _title_panel("SECRET ENCOUNTER", row["title"])
	preload("res://scripts/core/secret_cue.gd").play(content, row["id"])
	var path := "res://assets/secret_subchapters/%s.webp" % row["id"]
	if ResourceLoader.exists(path):
		var cut_in := TextureRect.new()
		cut_in.texture = load(path)
		cut_in.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cut_in.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cut_in.custom_minimum_size.y = clampf(get_viewport_rect().size.y * 0.34, 80, 250)
		content.add_child(cut_in)
		VnArchive.note_art("love_beyond", path, str(row["title"]))
	_front_button(content, "Begin", _secret_launch, 44).name = "SecretBegin"
	_front_button(content, "Skip cut-in", _secret_launch, 44)


func _secret_launch() -> void:
	if _secret_current.is_empty() or party_battle_active:
		return
	var row := _secret_current
	var sheets := {}
	var roster := PartyEngine.new()
	roster.begin(save_data, ContentStore.read_dictionary(PARTY_CONFIG_PATH))
	for id: String in row["allies"]:
		var sheet := roster.sheet(id, save_data)
		var source := ContentStore.load_character(id)
		var moves: Array = source.get("moves", []).duplicate(true)
		if not row["id"] in ["forest_intruders", "militia_gate"] and not sheet.is_empty():
			moves = sheet.get("battle_moves", moves).duplicate(true)
		if row["id"] == "azrael_michael":
			moves = [{"id":"measured_cut","name":"Measured Cut","kind":"damage","power":34},
				{"id":"gravity_well","name":"Gravity Well","kind":"damage","power":52,"cooldown":2,"weaken_percent":35},
				{"id":"angelic_mend","name":"Angelic Mend","kind":"heal","power":44,"cooldown":3}]
		elif row["id"] == "trial_resolve":
			moves = [{"id":"divine_arrow","name":"Divine Arrow","kind":"damage","power":28},
				{"id":"heal","name":"Healing Light","kind":"heal","power":32,"cooldown":2}]
		if id == "joren":
			moves = [{"id":"sling_attack","name":"Practice Shot","kind":"damage","power":25},
				{"id":"precision_stone","name":"Precision Shot","kind":"damage","power":35,"cooldown":2}]
		moves.append({"id":"secret_guard","name":"Guard","kind":"guard","power":0})
		if row["id"] == "alric_visitors":
			if id == "alric":
				moves = [{"id":"hammer","name":"Hammer","kind":"damage","power":32},
					{"id":"heavy_swing","name":"Sweeping Hammer","kind":"damage","power":39,"splash":14,"cooldown":2},
					{"id":"secret_guard","name":"Guard","kind":"guard","power":0}]
			else:
				moves = [{"id":"divine_arrow","name":"Divine Arrow","kind":"damage","power":28},
					{"id":"heal","name":"Heal","kind":"heal","power":30,"cooldown":3}]
		var hp := 225 if row["allies"].size() == 1 else 160
		if row["id"] == "azrael_michael":
			hp = 264
		elif row["id"] == "forest_intruders":
			hp = 237
		sheets[id] = {"id":id,"name":source.get("name", id.capitalize()),"hp":hp,"max_hp":hp,
			"attack":22,"defense":24,"speed":22,"level":maxi(2, int(row["part"]) / 2),"moves":moves}
	var opponents := []
	for enemy: Array in row["enemies"]:
		var record := ContentStore.load_character(enemy[0]).duplicate(true)
		record["id"] = enemy[0]
		record["name"] = record.get("name", str(enemy[0]).replace("_", " ").capitalize())
		record["max_hp"] = enemy[1]
		record["ai"] = {"damage": enemy[2]}
		if row["id"] == "trial_resolve":
			record["boss_rule"] = "azrael_gravity"
		opponents.append(record)
	var engine := PartyBattleEngine.new()
	var profile := selected_profile.duplicate(true)
	profile["secret_rule"] = row["id"]
	profile["secret_round_goal"] = row["survive"]
	profile["trained_tactics"] = true
	profile["bond_enabled"] = row["id"] == "alric_visitors"
	# These are optional live choices, not canonical scripted combat.
	# Chapter replay and the encounter archive keep their fixed profiles.
	if _replay_part==0 and not _secret_archive and int(row.get("part",0))>=9:
		HOUSEHOLD.apply_profile(profile,HOUSEHOLD.read(save_data),false)
	engine.setup(row["allies"], [], sheets, opponents, profile)
	engine.set_meta(&"secret_definition", row)
	if int(row["survive"]) > 0:
		engine.last_log = "Hold your ground for %s rounds. " % row["survive"] + engine.last_log
	else:
		engine.last_log = {
			"forest_intruders":"The outlaws work together. Eliminate a weaker foe to reduce incoming attacks.",
			"militia_gate":"The captain protects his guards. Focus on him to break their formation.",
			"alric_visitors":"The leader pressures Haniel while his crew keeps Alric busy. Guard Ally can cover her.",
			"joren_spar":"A friendly match. HP represents stamina. Watch Alric’s stance.",
			"azrael_michael":"Michael telegraphs his white flames. Guard the charge to expose him.",
		}.get(row["id"], str(row["title"]) + ". Optional encounter.")
	party_battle = engine
	party_battle_area = "cliffside_alley" if row["id"] in ["militia_gate", "alric_visitors"] else "forest_clearing"
	party_battle_active = true
	_party_battle_draw()


func _secret_leave() -> void:
	var archive := _secret_archive
	_secret_archive = false
	_secret_current = {}
	party_battle_active = false
	party_battle = null
	if archive:
		_secret_archive_show()
	else:
		_show_event()


var _story_illustration: TextureRect


func _clear_story_illustration() -> void:
	if is_instance_valid(_story_illustration):
		_story_illustration.hide()
		_story_illustration.texture = null


func _present_story_illustration(beat: Dictionary) -> void:
	# Explicit cinematic plates are foreground illustrations, not location
	# art. Never inherit a character illustration from the preceding line.
	var art_key := str(beat.get("arc_art", ""))
	var source := ""
	if bool(beat.get("visual_clean_plate", false)) and not art_key.is_empty():
		source = "arc1_continuation/" + art_key + ".webp"
	elif str(beat.get("curated_image", "")) == "part_09/05_memory_brother.webp":
		source = "part_09/05_memory_brother.webp"
	if source.is_empty():
		return
	var art := OptionalArt.texture(CURATED_STORY_ROOT + source)
	if art == null:
		return
	if not is_instance_valid(_story_illustration):
		_story_illustration = TextureRect.new()
		_story_illustration.name = "AuthoredStoryIllustration"
		_story_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_story_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_story_illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scene_image.add_child(_story_illustration)
		_story_illustration.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_illustration.texture = art
	_story_illustration.show()
	VnArchive.note_art("love_beyond", art.resource_path, str(beat.get("part", part_label)) + " · Story illustration")


func _set_story_background(file_name: String) -> void:
	for prefix in ["story_002/", "story_001/"]:
		var path: String = prefix + file_name
		if BackgroundPlatePolicy.SWAPS.has(path):
			# A missing remapped image clears the previous surface rather than
			# falling back to a baked portrait or another scene's texture.
			scene_image.texture = BackgroundPlatePolicy.texture(path)
			scene_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			return
	if ResourceLoader.exists(BackgroundPlatePolicy.ROOT + "story_002/" + file_name) or ResourceLoader.exists(BackgroundPlatePolicy.ROOT + "story_001/" + file_name):
		super._set_story_background(file_name)
	else:
		scene_image.texture = BackgroundPlatePolicy.texture("pixel_battles/thundercloud_battle.webp")


func _background(path: String) -> void:
	var original := "prototype_001/" + path
	if BackgroundPlatePolicy.SWAPS.has(original):
		scene_image.texture = BackgroundPlatePolicy.texture(original)
	else:
		super._background(path)


func _love_unlock_snapshot(data: Dictionary, legacy := false) -> Dictionary:
	var love: Dictionary = data.get("campaigns", {}).get("love_beyond", {})
	var part := int(love.get("opening_parts_completed", 0))
	var flags: Dictionary = PartyEngine.story_flags(love)
	if legacy and part == 15 and str(love.get("arc1_continuation_checkpoint", "")).begins_with("16/"):
		# Mirror old bookmark recovery without writing to disk or notifying.
		_load_story_if_needed()
		var at := int(arc_key_index.get(love["arc1_continuation_checkpoint"], -1))
		for i in range(int(arc_entries.get(16, at)), at + 1):
			if i < 0:
				continue
			var flag := str(story_events[i].get("arc_flag", ""))
			if flag in ["azazel_roster_unlocked", "azrael_roster_unlocked"]:
				flags[flag] = true
	if _unlock_roster_cache.is_empty():
		_unlock_roster_cache = ContentStore.read_dictionary(PARTY_CONFIG_PATH)
	var all: Dictionary = _unlock_roster_cache.get("characters", {})
	var result := {}
	for id: String in _unlock_roster_cache.get("character_order", []):
		if id in ["asmodeus", "haniel"]:
			continue  # Starting protagonists are already available.
		if PartyEngine.entry_unlocked(all.get(id, {}), part, flags):
			var display := PartyEngine.display_name(id,data)
			result["character/" + id] = {"kind":"Character unlocked","name":display}
	if EpisodeZeroForms.unlocked(part):
		for id: String in EpisodeZeroForms.FORM_IDS:
			var display := str(ContentStore.load_character(id).get("name", id.capitalize()))
			result["character/" + id] = {"kind":"Full Power form unlocked","name":display}
	var ledger: Dictionary = love.get("secret_subchapters", {})
	if not ledger.is_empty():
		for row: Dictionary in _secret_rows():
			if ledger.has(row["id"]):
				result["secret/" + str(row["id"])] = {"kind":"Secret subchapter unlocked","name":row["title"]}
	if _guard_station_unlocked(data):
		result["location/guard_station"] = {"kind":"Location unlocked","name":"Guard Station"}
	if WyvernCare.available(data):
		result["quest/wyvern_trust"] = {"kind":"Bounty unlocked","name":"A Wyvern’s Trust"}
	if WyvernCare.read(data).adopted:
		result["companion/wyvern"] = {"kind":"Companion adopted","name":str(WyvernCare.read(data).name)}
	if WyvernCare.adult(data):
		result["bond/guardian_of_the_heavens"] = {"kind":"Bond Ultimate unlocked","name":"Guardian of the Heavens"}
	if part>=9 and Figurines.read(data).built:
		var count:=Figurines.unlocked_count(data)
		result["figurines/patterns/"+str(count)]={"kind":"Figurine patterns unlocked","name":"%d / 60 available" % count}
	return result


const BladesSecrets:=preload("res://scripts/blades/secret_subchapters.gd")
const BladesCamelot:=preload("res://scripts/blades/techniques.gd")
const BladesTrio:=preload("res://scripts/blades/trio_battle.gd")

func _blades_unlock_snapshot(data: Dictionary) -> Dictionary:
	if not BladesOpening.opening_passed(data):
		return {}
	var fighters := {
		"practice/calysta": {"kind":"Practice fighter unlocked","name":"Calysta & Excalibur"},
		"practice/clover": {"kind":"Practice fighter unlocked","name":"Clover & Gram"},
	}
	if BladesSecrets.state(data).discovered:
		fighters["blades/secret_first_clash"]={"kind":"Subchapter unlocked","name":BladesSecrets.TITLE}
	if BladesSecrets.state(data).cleared:
		fighters["blades/secret_first_clash_reward"]={"kind":"Unique reward unlocked","name":"Scorched Feather"}
	if BladesSecrets.state(data,BladesSecrets.SECOND).discovered:
		fighters["blades/secret_vyrden_duel"]={"kind":"Subchapter unlocked","name":BladesSecrets.SECOND_TITLE}
	if BladesSecrets.state(data,BladesSecrets.SECOND).cleared:
		fighters["blades/secret_vyrden_duel_reward"]={"kind":"Unique reward unlocked","name":"Butterfly Token"}
	if BladesOpening.jacket_unlocked(data):
		fighters["practice/calysta_jacket"] = {"kind":"Practice fighter unlocked","name":"Calysta (Jacket) & Excalibur"}
	if BladesOpening.dragon_unlocked(data):
		fighters["practice/clover_dragon"] = {"kind":"Practice fighter unlocked","name":"Clover (Half-Dragon) & Gram"}
	if BladesOpening.vyrden_unlocked(data):
		fighters["practice/vyrden"]={"kind":"Practice fighter unlocked","name":"Vyrden • White Butterflies"}
		fighters["blades/trio"]={"kind":"Activity unlocked","name":"Explore Tremors & Trio Bonds"}
	if BladesOpening.champ_unlocked(data):
		fighters["blades/champ"]={"kind":"Companion unlocked","name":"Champ"}
		fighters["blades/champ_bond"]={"kind":"Bond Ultimate unlocked","name":"Six Paws, One Shadow"}
	if BladesBinder.recruit_available(data) or BladesBinder.recruited(data):
		fighters["blades/binder_research"]={"kind":"Optional quest unlocked","name":"Six Pages of the Unknown"}
	if BladesBinder.recruited(data):
		fighters["blades/tremor_binder"]={"kind":"Character unlocked","name":"Tremor Binder"}
	if BladesBinder.shrine_available(data) or bool(BladesBinder.state(data).get("seal",false)):
		fighters["blades/binder_shrine"]={"kind":"Optional quest unlocked","name":"The Ancestral Shrine"}
	if bool(BladesBinder.state(data).get("seal",false)):
		fighters["blades/binder_seal"]={"kind":"Unique reward unlocked","name":"Ancestral Binding Seal"}
	if BladesRelicVault.available(data) or bool(BladesRelicVault.state(data).get("accepted",false)):
		fighters["blades/relic_vault"]={"kind":"Optional quest unlocked","name":"The Relic Merchant’s Vault"}
	if BladesRelicVault.shop_unlocked(data):
		fighters["blades/relic_merchant"]={"kind":"Equipment shop unlocked","name":"Relic Merchant • 10% privilege"}
	if str(data.get("checkpoint",""))=="chapter26_complete" or bool(data.get("flags",{}).get("chapter26_complete",false)):
		fighters["blades/finale_clover"]={"kind":"Finale fighter unlocked","name":"Clover (Full Corruption)"}
		fighters["blades/finale_calysta"]={"kind":"Finale fighter unlocked","name":"Calysta (Full Excalibur Bond)"}
		fighters["blades/finale_vyrden"]={"kind":"Finale fighter unlocked","name":"Vyrden (Staffless)"}
		fighters["blades/finale_mordred"]={"kind":"Finale fighter unlocked","name":"Mordred (Berserker)"}
	if BladesCamelot.camelot_unlocked(data):
		for who in BladesCamelot.CAMELOT_FORMS:
			fighters["blades/"+who]={"kind":"Camelot fighter unlocked","name":BladesCamelot.display_name(who)}
		for id in BladesTrio.CAMELOT_BONDS:
			fighters["blades/bond_"+id]={"kind":"Bond Ultimate unlocked","name":str(BladesTrio.PAIRS[id].name)}
	for id in fighters:
		fighters[id]["theme"]="blades"
	return fighters


func _seed_unlocks() -> void:
	_unlock_known = _love_unlock_snapshot(save_data, true)
	_unlock_known.merge(_blades_unlock_snapshot(BladesSave.read()))


func _note_committed_unlocks(data: Dictionary) -> void:
	_queue_unlock_delta(_love_unlock_snapshot(data))


func _note_blades_commit(data: Dictionary) -> void:
	_queue_unlock_delta(_blades_unlock_snapshot(data))


func _queue_unlock_delta(snapshot: Dictionary) -> void:
	if not is_instance_valid(_unlock_scroll):
		return
	var changes: Array[Dictionary] = []
	for id in snapshot:
		if _unlock_known.has(id):
			continue
		_unlock_known[id] = snapshot[id]
		changes.append(snapshot[id])
	if not changes.is_empty():
		_unlock_scroll.announce(changes)


# Tactical Intel / Bestiary. Only real campaign encounters write discovery;
# practice can inspect its current foes but cannot uncover secret identities.
const EnemyIntel := preload("res://scripts/core/tactical_intel.gd")

func _bond_profile(difficulty: Dictionary, practice := false, major := false) -> Dictionary:
	var profile := super._bond_profile(difficulty, practice, major)
	profile["tactical_matchups"] = true
	if _replay_part == 0 and selected_campaign == "love_beyond":
		var guardian := WyvernCare.bond_definition(save_data)
		if not guardian.is_empty():
			profile["bond_enabled"] = true
			profile.get_or_add("bond_definitions", []).append(guardian)
	return profile

func _record_encounter_intel(foes: Array) -> void:
	if selected_campaign != "love_beyond":
		return
	var original := _replay_original_save if _replay_part != 0 else save_data
	var candidate: Dictionary = original.duplicate(true)
	if not EnemyIntel.record(candidate, foes):
		return
	if party_disable_disk_writes or super._write_campaign_save(candidate):
		if _replay_part != 0:
			_replay_original_save = candidate
		else:
			save_data = candidate

func _capture_encounter_intel() -> void:
	if not party_battle_active or party_battle == null:
		return
	# Secret discoveries are legitimate even when attempted through Chapter Select.
	if party_battle.has_meta(&"secret_definition") or (live_outlaw_active and _replay_part == 0):
		_record_encounter_intel(party_battle.enemies)

func _inspect_enemy(index: int) -> void:
	if not party_battle_active or party_battle == null or party_battle.finished:
		return
	var living: Array[int] = []
	for i in range(party_battle.enemies.size()):
		if int(party_battle.enemies[i]["hp"]) > 0:
			living.append(i)
	if living.is_empty():
		return
	var page := posmod(index, living.size())
	var foe: Dictionary = party_battle.enemies[living[page]]
	var body := _battle_panel("ENEMY INTEL")
	var log_panel := body.get_node_or_null("CombatLogPanel") as Control
	if log_panel != null:
		log_panel.hide()
	var heading := _front_label(body, "%s  •  Lv %d  •  HP %d/%d" % [foe["name"], int(foe.get("level", 1)), int(foe["hp"]), int(foe["max_hp"])], 15, HUD_GOLD)
	heading.name = "InspectEnemyName"
	var status := PackedStringArray()
	if int(foe.get("scorch", 0)) > 0: status.append("Scorched")
	if int(foe.get("exposed", 0)) > 0: status.append("Exposed")
	if int(foe.get("weaken_percent", 0)) > 0: status.append("Weakened")
	if foe.get("boss_phase") == "grounded": status.append("Grounded")
	if bool(foe.get("dive_chilled", false)): status.append("Chilled dive")
	var cue: String = party_battle._boss_cue(foe)
	if cue.is_empty() and party_battle.secret_rule in ["uriel_michael","azrael_michael","joren_spar"] and party_battle.round_number % 3 == 0:
		cue = "Charged attack this round — Guard!"
	if cue.is_empty():
		cue = "Attack in the enemy phase."
	var detail := _front_label(body, EnemyIntel.note(foe) + "\n" + cue + ("  •  " + ", ".join(status) if not status.is_empty() else ""), 13, UI_ICE)
	detail.name = "InspectEnemyDetails"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	body.add_child(row)
	if living.size() > 1:
		_front_button(row, "Prev", _inspect_enemy.bind(page - 1), 42).name = "InspectPrev"
		_front_button(row, "Next", _inspect_enemy.bind(page + 1), 42).name = "InspectNext"
	_front_button(row, "Abilities", _love_combat_abilities.bind(foe), 42).name = "InspectAbilities"
	_front_button(row, "Back", _party_battle_draw, 42).name = "InspectBack"

func _show_love_extras() -> void:
	if _home_test_active:_home_test_restore()
	_home_hub_active=false
	super._show_love_extras()
	var content := frontend_body.find_child("CampaignMenuContent", true, false) as VBoxContainer
	if content == null:
		return
	var choice := _front_button(content, "BESTIARY", _show_bestiary.bind(0), 45)
	choice.name = "LoveBestiary"
	_front_button(content, "STORY GALLERY", _vn_open_archive.bind("love_beyond", true), 45).name = "LoveStoryGallery"
	_front_button(content, "SPECIAL BOUNTIES", _special_bounty_archive, 44).name = "SpecialBountyArchive"
	_front_button(content, "HOMESTEAD TEST LAB (TEMPORARY)", _home_test_shortcuts, 44).name="LoveHomesteadTestLab"
	if _completed_story_part() >= 16 and _bond_context_valid("extras"):
		_front_button(content, "BOND MOMENTS  •  What if?", _show_bond_moments.bind("extras"), 45).name = "LoveBonusBondMoments"

	for child in content.get_children():
		if child is Button and child.text == "BACK TO LOVE BEYOND":
			content.move_child(choice, child.get_index())
			break

func _show_bestiary(index: int = 0) -> void:
	var ids := EnemyIntel.known_ids(save_data)
	var content := _title_panel("BESTIARY", "%d encountered • Undiscovered foes stay hidden." % ids.size())
	if ids.is_empty():
		_front_label(content, "Encounter foes in the campaign to fill your records.", 15)
	else:
		var page := posmod(index, ids.size())
		var id: String = ids[page]
		var source := ContentStore.load_character(id)
		var name_label := _front_label(content, "%s  ·  %d/%d" % [source.get("name", id), page + 1, ids.size()], 18, HUD_GOLD)
		name_label.name = "BestiaryEnemyName"
		var note := str(EnemyIntel.profile(id).get("hint", ""))
		var reward := "Outing rewards vary by encounter."
		var food := int(HOUSEHOLD.MEAT.get(id, 0))
		if food > 0:
			reward = "Solo hunt victory: %d EXP + %d food (pantry space permitting)." % [int(source.get("exp_reward", 0)), food]
		elif id == "cliffside_wyvern":
			reward = "First clear: Wyvern Scale Charm, gold and EXP."
		_front_label(content, note, 15, UI_ICE).name = "BestiaryEnemyDetails"
		_front_label(content, reward, 13)
		var row := HBoxContainer.new()
		content.add_child(row)
		if ids.size() > 1:
			_front_button(row, "Previous", _show_bestiary.bind(page - 1), 42).name = "BestiaryPrev"
			_front_button(row, "Next", _show_bestiary.bind(page + 1), 42).name = "BestiaryNext"
	_front_button(content, "Back to Extras", _show_love_extras, 44).name = "BestiaryBack"

func _inspect_bear() -> void:
	if not bear_mode or bear_busy or duel == null:
		return
	_clear_buttons()
	speaker.text = "GRIZZLY BEAR"
	message.text = "HP %d/%d. Guard to reduce hits. Survive the scripted encounter." % [duel.enemy_hp, duel.enemy_max_hp]
	_button("Back", _draw_battle)
	_button("Abilities", _love_combat_abilities)

func _inspect_alley() -> void:
	if not alley_mode or alley_ready or wave_engine == null:
		return
	_clear_buttons()
	speaker.text = "CLIFFSIDE FOES"
	message.text = wave_engine.enemy_summary() + "\nAlric assists automatically. Focus the remaining thugs; Joren is protected until his crew is down."
	if wave_engine.wave == 1:
		message.text = wave_engine.enemy_summary() + "\nAlric assists automatically. Focus the remaining thugs."
	_button("Back", _draw_alley)
	_button("Abilities", _love_combat_abilities)

# Optional conversations never alter the story or the battle Bond gauge.
var _bond_moment_notice := ""
func _bond_context_valid(area: String) -> bool:
	if _replay_part != 0 or selected_campaign != "love_beyond" or party_battle_active or hunt_mode or bear_mode or alley_mode:
		return false
	if area == "extras":
		return _completed_story_part() >= 16
	return interlude_mode and interlude_engine != null and area == _field_area() and _adventure_read().get("outing", {}).is_empty()

func _show_bond_moments(area: String) -> void:
	if not _bond_context_valid(area):
		return
	var choices := BondConversations.choices(save_data, area, _love_cleared_through())
	var header := "BONUS BOND MOMENTS" if area == "extras" else "QUIET MOMENTS"
	var subtitle := "Optional what-if conversations • Not part of the main story" if area == "extras" else "Optional conversations • No food or daily actions used"
	var panel := _party_panel(header, subtitle)
	var deck := CampaignMenuDeck.new()
	deck.install(self, panel, true)
	for row: Dictionary in choices:
		var id := str(row["id"])
		var suffix := " · Rewatch" if BondConversations.seen(save_data, id) else " · New"
		_front_button(panel, str(row["title"]) + suffix, _bond_moment_line.bind(area, id, 0), 46).name = "BondMoment_" + id
	if not _bond_moment_notice.is_empty():
		_front_label(panel, _bond_moment_notice, 14, UI_ICE)
		_bond_moment_notice = ""
	_front_button(panel, "BACK TO EXTRAS" if area == "extras" else "BACK TO DAILY ROUTINE", _leave_bond_moments.bind(area), 44).name = "BondMomentsBack"

func _leave_bond_moments(area: String) -> void:
	if area == "extras":
		_show_love_extras()
	elif _bond_context_valid(area):
		_draw_interlude()

func _bond_moment_line(area: String, id: String, index: int) -> void:
	if not _bond_context_valid(area):
		return
	var scene: Dictionary = {}
	for row: Dictionary in BondConversations.choices(save_data, area, _love_cleared_through()):
		if row.get("id") == id:
			scene = row
			break
	if scene.is_empty():
		return
	var lines: Array = scene["lines"]
	if index < 0 or index >= lines.size():
		return
	var line: Array = lines[index]
	var subtitle := "%s • %d/%d" % ["Optional What If" if area == "extras" else "Quiet moment", index + 1, lines.size()]
	var panel := _party_panel(str(scene["title"]).to_upper(), subtitle)
	if scene.get("background") == "homestead":
		_arc_art("homestead")
	else:
		_set_area_background(str(scene.get("background", "forest_camp")))
	var deck := CampaignMenuDeck.new()
	deck.install(self, panel, true)
	var card := VBoxContainer.new()
	card.name = "BondMomentCard"
	card.add_theme_constant_override("separation", 6)
	panel.add_child(card)
	var dialogue := HBoxContainer.new()
	dialogue.add_theme_constant_override("separation", 8)
	card.add_child(dialogue)
	var speaker_id := str(line[0])
	var texture := _polish_texture("res://assets/love_beyond/dialogue_portraits/%s/%s.webp" % [speaker_id, line[1]])
	if texture != null:
		var portrait := TextureRect.new()
		portrait.name = "BondMomentPortrait"
		portrait.texture = texture
		portrait.custom_minimum_size = Vector2(68,93) if get_viewport_rect().size.y < 440 else Vector2(96,132)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dialogue.add_child(portrait)
	var prose := VBoxContainer.new()
	prose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue.add_child(prose)
	_front_label(prose, speaker_id.capitalize() + (" (signing)" if speaker_id == "haniel" else ""), 16, HUD_GOLD).name = "BondMomentSpeaker"
	var words := _front_label(prose, str(line[2]), 16, UI_TEXT)
	words.name = "BondMomentText"
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VnArchive.note("love_beyond","moment:"+id+":"+str(index),speaker_id.capitalize()+(" (signing)" if speaker_id=="haniel" else ""),str(line[2]))
	var buttons := HBoxContainer.new()
	card.add_child(buttons)
	_front_button(buttons,"History",_vn_open_archive.bind("love_beyond",false),44).name="BondMomentHistory"
	_front_button(buttons, "Back" if index == 0 else "Leave", _show_bond_moments.bind(area), 44).name = "BondMomentLeave"
	_front_button(buttons, "Finish" if index == lines.size() - 1 else "Next",
		_finish_bond_moment.bind(area, id) if index == lines.size() - 1 else _bond_moment_line.bind(area, id, index + 1), 44).name = "BondMomentNext"

func _finish_bond_moment(area: String, id: String) -> void:
	if not _bond_context_valid(area):
		return
	var allowed := false
	for row: Dictionary in BondConversations.choices(save_data, area, _love_cleared_through()):
		allowed = allowed or row.get("id") == id
	if not allowed:
		return
	if not BondConversations.seen(save_data, id):
		var candidate := BondConversations.completed_copy(save_data, id)
		if _write_campaign_save(candidate):
			_arc_save_root()["bond_conversations_seen"] = candidate["campaigns"]["love_beyond"]["bond_conversations_seen"]
		else:
			_bond_moment_notice = "Could not save the conversation record. You can watch it again later."
	_show_bond_moments(area)

# The inherited meal transaction is unchanged except that completing the first
# meal unlocks its optional scene permanently, even if hunger later rises.
func _share_meal() -> void:
	if not interlude_mode or interlude_engine == null or hunt_mode or party_battle_active:
		return
	var ledger := HOUSEHOLD.read(save_data)
	if HOUSEHOLD.share_meal(ledger):
		HOUSEHOLD.write(save_data, ledger)
		_arc_save_root()["bond_moment_first_meal"] = true
		last_activity_text = "Asmodeus and Haniel share a meal."
		_save_interlude()
	_draw_interlude()

# Title-only profiles. Rebuilding the actual root scene is the cleanest way to
# remove every old slot's transient battle/roster state. Embedded viewports use
# equivalent explicit clearing for their isolated preview/test hosts.
func _title_slot_number() -> int:
	return SaveSlots.active

func _title_slot_label(slot: int) -> String:
	var love := "New"
	if SaveStore.save_block_reason(slot) != "":
		love = "Protected"
	elif not SaveStore._existing_save_path(slot).is_empty():
		love = "Part %d" % int(SaveStore.load_save(slot).get("campaigns",{}).get("love_beyond",{}).get("opening_parts_completed",0))
	var blades := "Protected" if BladesSave.is_blocked(slot) else ("Saved" if not BladesSave.read(slot).get("checkpoint","").is_empty() else "New")
	return "Slot %d%s • Love %s • Blades %s" % [slot," (active)" if slot==SaveSlots.active else "",love,blades]

var _slot_switch_busy := false
func _title_set_slot(slot: int) -> void:
	if _slot_switch_busy or not is_instance_valid(_title_home) or not _title_home.visible or selected_campaign != "" or party_battle_active or _replay_part != 0 or is_instance_valid(_blades_opening) or get_tree().paused:
		return
	if slot == SaveSlots.active:
		_title_home.open()
		return
	if not SaveSlots.select(slot):
		_title_home.refresh()
		return
	_vn_cancel_auto()
	if get_tree().current_scene == self:
		_slot_switch_busy = true
		get_tree().reload_current_scene.call_deferred()
		return
	# Embedded playtest scene; same non-destructive slot load.
	save_data = SaveStore.load_save()
	_ability_seen.clear()
	_ability_queue.clear()
	_seed_power_recoveries()
	selected_profile = _find_profile(str(save_data.get("settings",{}).get("difficulty","normal")))
	party_engine = null
	inventory_engine = null
	economy_engine = null
	training_engine = null
	interlude_engine = null
	party_battle = null
	duel = null
	wave_engine = null
	_secret_seen.clear()
	_secret_current = {}
	_replay_original_save = {}
	event_index = 0
	line_index = 0
	story_mode = false
	interlude_mode = false
	bear_mode = false
	hunt_mode = false
	alley_mode = false
	live_outlaw_active = false
	adventure_battling = false
	_bounty_battling = false
	_vanguard_battling = false
	_bounty_notice = ""
	_seed_unlocks()
	_show_title_home()

var _vn_toolbar: HBoxContainer
var _vn_auto_button: Button
var _vn_timer: Timer
var _vn_speed := 0
var _vn_current_key := ""
var _vn_intro := false
var _vn_overlay: CanvasLayer

func _vn_clear_toolbar() -> void:
	if is_instance_valid(_vn_timer): _vn_timer.stop()
	if is_instance_valid(_vn_toolbar):
		_vn_toolbar.get_parent().remove_child(_vn_toolbar)
		_vn_toolbar.queue_free()
	_vn_toolbar = null
	_vn_auto_button = null
	_vn_current_key = ""

func _vn_cancel_auto() -> void:
	_vn_speed = 0
	if is_instance_valid(_vn_timer): _vn_timer.stop()
	if is_instance_valid(_vn_auto_button): _vn_auto_button.text = "Auto off"
	if is_instance_valid(_blades_opening) and _blades_opening.has_method("_vn_stop"):
		_blades_opening._vn_stop()

func _vn_key_for(beat: Dictionary, index: int) -> String:
	return VnArchive.key(str(beat.get("arc_key","early:%d" % index)),str(beat.get("speaker","NARRATOR")),str(beat.get("text","")))

func _vn_intro_key(index: int) -> String:
	var entry: Dictionary = chapter_data.get("dialogue",[])[index]
	return VnArchive.key("prologue:%d"%index,str(entry.get("speaker","NARRATOR")),str(entry.get("text","")))

func _vn_show_line(intro: bool) -> void:
	_vn_intro = intro
	if intro:
		if line_index < 0 or line_index >= chapter_data.get("dialogue",[]).size(): return
		_vn_current_key = _vn_intro_key(line_index)
	else:
		if event_index < 0 or event_index >= story_events.size(): return
		_vn_current_key = _devotee_banter_key() if not _devotee_banter.is_empty() else _vn_key_for(story_events[event_index],event_index)
	VnArchive.note("love_beyond",_vn_current_key,str(speaker.text),str(message.text))
	# Read-only tools in one small row; existing story action and pager remain intact.
	_vn_toolbar = HBoxContainer.new()
	_vn_toolbar.name = "VNReaderToolbar"
	_vn_toolbar.add_theme_constant_override("separation",4)
	var parent := action_row.get_parent()
	parent.add_child(_vn_toolbar)
	parent.move_child(_vn_toolbar,action_row.get_index())
	_vn_auto_button = _front_button(_vn_toolbar,"Auto off" if _vn_speed==0 else "Auto %ds" % [0,4,2,1][_vn_speed],_vn_toggle_auto,44)
	_vn_auto_button.name = "VNAuto"
	_vn_auto_button.tooltip_text = "Auto off → 4 seconds → 2 seconds → 1 second. Stops at choices and page breaks."
	var skip := _front_button(_vn_toolbar,"Skip read",_vn_skip_read,44)
	skip.name = "VNSkipRead"
	skip.tooltip_text = "Advance through acknowledged dialogue; stop at unread text or gameplay."
	skip.disabled = not VnArchive.was_read("love_beyond",_vn_current_key)
	_front_button(_vn_toolbar,"History",_vn_open_archive.bind("love_beyond",false),44).name = "VNHistory"
	for button in _vn_toolbar.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size",13 if _touch_layout() else 15)
	var manual := action_row.get_node_or_null("SkipDialogueButton") as Button
	if manual != null: manual.text = "Skip scene"
	_vn_schedule.call_deferred()

func _vn_toggle_auto() -> void:
	_vn_speed = (_vn_speed+1)%4
	if is_instance_valid(_vn_auto_button):
		_vn_auto_button.text = "Auto off" if _vn_speed==0 else "Auto %ds" % [0,4,2,1][_vn_speed]
	_vn_schedule()

func _vn_safe_follow(skip_pages := false) -> bool:
	if _vn_current_key.is_empty() or frontend.visible or get_tree().paused or party_battle_active or bear_mode or hunt_mode or alley_mode or is_instance_valid(_vn_overlay):
		return false
	if _reader == null or not _reader.active or not is_instance_valid(_reader.advance) or (_reader.advance.disabled and not skip_pages):
		return false
	if _vn_intro:
		return line_index+1 < chapter_data.get("dialogue",[]).size()
	if not _devotee_banter.is_empty() and _devotee_banter_page + 1 < _devotee_banter.get("lines", []).size():
		return true
	var next := event_index+1
	return next<story_events.size() and (_replay_part==0 or next<_replay_end) and story_events[next].get("kind")=="line" and not _story_choice_pending(story_events[next])

func _vn_schedule() -> void:
	if _vn_speed==0: return
	if not _vn_safe_follow():
		_vn_cancel_auto()
		return
	if not is_instance_valid(_vn_timer):
		_vn_timer = Timer.new()
		_vn_timer.one_shot = true
		add_child(_vn_timer)
		_vn_timer.timeout.connect(_vn_tick)
	_vn_timer.start(float([0,4,2,1][_vn_speed]))

func _vn_tick() -> void:
	if _vn_speed == 0 or not _vn_safe_follow():
		_vn_cancel_auto()
		return
	if _vn_intro:
		_advance_dialogue()
	else:
		_advance_event()

func _vn_acknowledge() -> void:
	if not _vn_current_key.is_empty():
		VnArchive.mark_read("love_beyond",_vn_current_key)

func _advance_event() -> void:
	_vn_acknowledge()
	if not _devotee_banter.is_empty():
		_devotee_banter_page += 1
		if _devotee_banter_eligible() and _devotee_banter_page < _devotee_banter["lines"].size():
			_devotee_banter_draw()
			return
		_devotee_banter_clear()
	elif _devotee_banter_eligible() and event_index >= 0 and event_index < story_events.size():
		var cue := _devotee_banter_for(story_events[event_index])
		if not cue.is_empty():
			_devotee_banter = cue
			_devotee_banter_page = 0
			_devotee_banter_draw()
			return
	super._advance_event()

func _advance_dialogue() -> void:
	_vn_acknowledge()
	super._advance_dialogue()

func _skip_intro_dialogue() -> void:
	_vn_cancel_auto()
	super._skip_intro_dialogue()

func _vn_skip_read() -> void:
	_vn_cancel_auto()
	if not VnArchive.was_read("love_beyond",_vn_current_key):
		return
	# Traverse with the normal transition functions so chapter flags and
	# checkpoint callbacks still run. Stop BEFORE choices or interactive beats.
	for i in 500:
		if not _vn_safe_follow(true):
			return
		if _vn_intro:
			if not VnArchive.was_read("love_beyond",_vn_intro_key(line_index)):
				return
			_advance_dialogue()
		else:
			if not VnArchive.was_read("love_beyond",_vn_current_key):
				return
			_advance_event()

func _vn_open_archive(campaign: String,gallery: bool) -> void:
	if is_instance_valid(_vn_overlay): return
	_vn_cancel_auto()
	_vn_overlay = VnArchiveView.new()
	_vn_overlay.setup(self,campaign,gallery)
	add_child(_vn_overlay)

func _vn_secret_choice(row: Dictionary, challenge: bool, selected: String) -> void:
	VnArchive.note("love_beyond","choice:"+str(row["id"])+":"+selected,"Choice",selected)
	if challenge:
		_secret_start(row,false)
	else:
		_show_event()

func _vn_modal_open() -> bool:
	return is_instance_valid(_vn_overlay)



# Home projects affect only the optional routine's location plate. Canon story
# scenes continue to use the original authored imagery.
const HomeProjects := preload("res://scripts/core/household_projects.gd")
var _home_project_notice := ""

func _home_projects_available() -> bool:
	return _is_homestead_day() and _bond_context_valid("homestead") and _replay_part == 0

func _home_projects_background() -> void:
	var path := HomeProjects.art(save_data)
	if not _display_curated_image(path):
		_display_curated_image(HomeProjects.BASE_ART)

func _show_home_projects() -> void:
	if not _home_projects_available():
		return
	var s := HomeProjects.status(save_data)
	var content := _party_panel("HOME PROJECTS", "Optional homestead improvements  •  %d of %d complete" % [s.stage,s.total])
	_home_projects_background()
	var menu := CampaignMenuDeck.new()
	menu.install(self, content, true)
	if not _home_project_notice.is_empty():
		_front_label(content, _home_project_notice, 14, UI_ICE).name = "HomeProjectNotice"
		_home_project_notice = ""
	var next: Dictionary = s["next"]
	var garden := HomeLife.garden(save_data)
	_front_label(content,"Prepared timber: %d · %s" % [s.timber,garden.summary],14,UI_ICE)
	if next.is_empty():
		_front_label(content, "All available improvements are complete. The homestead is a little more welcoming.", 16, HUD_GOLD)
	else:
		_front_label(content, str(next["name"]) + "  •  %d Gold" % next["gold"], 18, HUD_GOLD).name = "HomeProjectName"
		_front_label(content, str(next["description"]), 15, UI_TEXT)
		var requirements := "Gold %d/%d" % [s["gold"], next["gold"]]
		if int(next["woodwork"]) > 0:
			requirements += "  •  Woodwork %d/%d" % [s["woodwork"], next["woodwork"]]
		if int(next["garden"]) > 0:
			requirements += "  •  Garden %d/%d" % [s["garden"], next["garden"]]
		if int(next.get("timber",0))>0:
			requirements += "  •  Timber %d/%d" % [s.timber,next.timber]
		_front_label(content, requirements, 14, UI_ICE).name = "HomeProjectRequirements"
		var build := _front_button(content, "CONTRIBUTE  •  %d Gold" % next["gold"], _commit_home_project.bind(int(s["stage"])), 45)
		build.name = "HomeProjectContribute"
		build.disabled = not bool(s["ready"])
		build.tooltip_text = "One-time contribution. Lessons are not consumed; listed timber is spent."
	_front_button(content, "BACK TO HOMESTEAD", _homestead_return, 44).name = "HomeProjectsBack"

func _commit_home_project(expected: int) -> void:
	if not _home_projects_available():
		return
	var candidate := HomeProjects.contribute(save_data, expected)
	if candidate.is_empty():
		_home_project_notice = "Requirements not met or project already complete."
	elif party_disable_disk_writes or _write_campaign_save(candidate):
		save_data = candidate
		_economy_load()
		_home_project_notice = "Improvement complete!"
	else:
		_home_project_notice = "Save unavailable. Nothing was spent."
	_show_home_projects()

func _arc_accept_interaction(key: String) -> void:
	if story_mode and event_index>=0 and event_index<story_events.size() and str(story_events[event_index].get("arc_key",""))==key:
		VnArchive.note("love_beyond",key+":choice","Choice","Continue after "+str(story_events[event_index].get("interaction","interaction")).replace("_"," "))
	super._arc_accept_interaction(key)


# Guard Station: save-neutral mystery screens, a real optional combat
# transaction, and exactly one unique bounty payout per campaign save slot.
const GuardBounties := preload("res://scripts/core/guard_bounties.gd")
var _bounty_battling := false
var _bounty_notice := ""


func _bounty_context() -> bool:
	return _replay_part == 0 and _completed_story_part() >= 6 and _guard_station_unlocked(save_data) and not party_battle_active


func _bounty_party() -> Array:
	var roster := _pause_team_roster(save_data)
	return roster.active.filter(func(id): return not str(id).is_empty())


func _bounty_can_start() -> bool:
	return _bounty_context() and _bounty_party().has("asmodeus") and _adventure_read().get("outing", {}).is_empty()


func _bounty_save(record: Dictionary) -> bool:
	var candidate := save_data.duplicate(true)
	GuardBounties.put(candidate, record)
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		_bounty_notice = "Could not save. Try again."
		return false
	save_data = candidate
	_bounty_notice = ""
	return true


func _bounty_route(label: String, id: String, callback: Callable, disabled := false) -> Dictionary:
	return {"label":label, "id":id, "action":callback, "disabled":disabled}


func _bounty_art(area: String) -> Texture2D:
	var path := "res://assets/love_beyond/field_outings/%s.webp" % area
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	var art := _area_texture(_area_definition(area))
	return art if art != null else TOWN_ART


func _bounty_scene(key: String, phase: String, area: String, words: String, routes: Array,
		back: Callable, portrait: Texture2D = null, speaker_name := "") -> void:
	_economy_load()
	var art := _bounty_art(area)
	var data := {"mode":"quest", "title":"The Quiet Deaths", "wallet":economy_engine.wallet(),
		"notice":_bounty_notice, "town_art":art, "body":(speaker_name + "\n\n" if not speaker_name.is_empty() else "") + words,
		"destinations":routes, "subtitle":phase, "back_label":"Leave", "back":back}
	if portrait != null:
		data["portrait"] = portrait
	_render_market_view("bounty_" + key, area if not _area_definition(area).is_empty() else "market_street", data)
	scene_image.texture = art
	scene_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _bounty_portrait(line: Dictionary) -> Texture2D:
	var id := str(line.get("id", ""))
	var npc := str(line.get("portrait", ""))
	if not npc.is_empty():
		return _polish_texture("res://assets/love_beyond/field_outings/%s.webp" % npc)
	if id in ["infernal_devotee", "infernal_devotee_ally"]:
		return _polish_texture("res://assets/love_beyond/dialogue_portraits/infernal_devotee/neutral.webp")
	return _polish_texture("res://assets/love_beyond/dialogue_portraits/%s/%s.webp" % [id, line.get("expression", "neutral")])


func _bounty_open() -> void:
	if not _bounty_context():
		return
	var quest := GuardBounties.definition()
	if quest.is_empty():
		return
	var record := GuardBounties.read(save_data)
	match str(record.get("stage", "")):
		"investigate": _bounty_investigation()
		"confrontation": _bounty_confrontation(0)
		"ready": _bounty_ready()
		"judgment": _bounty_judgment(0)
		"completed":
			var recruited: bool = record.get("outcome") == "recruited"
			var ending := str(quest.get("recruited_ending") if recruited else quest.get("slain_ending", quest.victory))
			_bounty_scene("completed", "Completed · One-time reward claimed", "cliffside_guard_station",
				ending + ("\n\n50 G · Cleaver equipped on recruit · EXP awarded." if recruited else "\n\n50 G · Demonic Cleaver · EXP awarded."),
				[], _open_guard_station)
		_:
			var help := str(quest.brief) + "\n\nRecommended Lv %d. Asmodeus must accompany the party." % GuardBounties.recommended(selected_profile)
			if not _bounty_party().has("asmodeus"):
				help += "\nUse Team Edit to bring Asmodeus."
			elif not _adventure_read().get("outing", {}).is_empty():
				help += "\nFinish or withdraw from the saved outing first."
			_bounty_scene("brief", "Guard Station · Investigation", "cliffside_guard_station", help,
				[_bounty_route("Accept bounty", "BountyAccept", _bounty_accept, not _bounty_can_start())], _open_guard_station)


func _bounty_accept() -> void:
	if not _bounty_can_start() or not GuardBounties.read(save_data).is_empty():
		return
	if _bounty_save({"stage":"investigate", "clues":[], "comment_seed":randi()}):
		_bounty_investigation()
	else:
		_bounty_open()


func _bounty_investigation() -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "investigate":
		return
	var found: Array = record.get("clues", [])
	var routes: Array[Dictionary] = []
	for clue: Dictionary in GuardBounties.definition().clues:
		var id := str(clue.id)
		routes.append(_bounty_route(("✓ " if found.has(id) else "") + str(clue.label),
			"BountyClue_" + id, _bounty_clue.bind(id, 0)))
	routes.append(_bounty_route("Review evidence", "BountyDeduce", _bounty_deduce, found.size() < 3))
	_bounty_scene("investigate", "Part 1 · Mystery", "market_street",
		"Speak with the townsfolk. Gather all three accounts and work out what connects the deaths.\n\nClues recorded: %d / 3" % found.size(),
		routes, _open_guard_station)


func _bounty_clue(id: String, page: int) -> void:
	if not _bounty_context() or GuardBounties.read(save_data).get("stage") != "investigate":
		return
	var quest := GuardBounties.definition()
	for clue: Dictionary in quest.clues:
		if clue.id != id:
			continue
		var comment := GuardBounties.comment(quest, _bounty_party(), "inquiry", id + str(GuardBounties.read(save_data).get("comment_seed", 0)))
		var line := clue if page == 0 else comment
		if line.is_empty():
			return
		var next := _bounty_route("Next", "BountyClueNext", _bounty_clue.bind(id, 1)) if page == 0 and not comment.is_empty() else _bounty_route("Record clue", "BountyRecordClue", _bounty_record_clue.bind(id))
		_bounty_scene("clue_" + id + str(page), "Part 1 · Witness", str(clue.background), str(line.text),
			[next], _bounty_investigation, _bounty_portrait(line), str(line.speaker))
		return


func _bounty_record_clue(id: String) -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "investigate" or not GuardBounties.definition().clues.any(func(c): return c.id == id):
		return
	var found: Array = record.get("clues", [])
	if not found.has(id):
		found.append(id)
		record["clues"] = found
		_bounty_save(record)
	_bounty_investigation()


func _bounty_deduce() -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "investigate" or record.get("clues", []).size() != 3:
		return
	_bounty_scene("deduction", "Part 1 · Connect the clues", "market_street",
		"A strange visitor. Strength vanishing without illness. A horned stranger asking about Asmodeus near the gate. What connects them?",
		[_bounty_route("An ordinary sickness", "BountyWrongIllness", _bounty_answer.bind(false)),
		 _bounty_route("Common thieves", "BountyWrongThieves", _bounty_answer.bind(false)),
		 _bounty_route("A life-draining demon", "BountyCorrect", _bounty_answer.bind(true))], _bounty_investigation)


func _bounty_answer(correct: bool) -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "investigate" or record.get("clues", []).size() != 3:
		return
	if not correct:
		_bounty_notice = "That doesn't account for all three clues."
		_bounty_deduce()
		return
	record["stage"] = "confrontation"
	if _bounty_save(record):
		_bounty_confrontation(0)
	else:
		_bounty_deduce()


func _bounty_confrontation(page: int) -> void:
	if not _bounty_context() or GuardBounties.read(save_data).get("stage") != "confrontation":
		return
	if not _bounty_party().has("asmodeus"):
		_bounty_scene("need_asmodeus", "Part 2 · Confrontation", "cliffside_storage",
			"Asmodeus needs to identify the demon. Bring him into the active party with Team Edit.",
			[_bounty_route("Check party", "BountyCheckParty", _bounty_confrontation.bind(0))], _open_guard_station)
		return
	var quest := GuardBounties.definition()
	var lines: Array = quest.confrontation.duplicate(true)
	var companion := GuardBounties.comment(quest, _bounty_party(), "confrontation", "hideout" + str(GuardBounties.read(save_data).get("comment_seed", 0)))
	if not companion.is_empty():
		lines.append(companion)
	if page >= lines.size():
		var routes: Array[Dictionary] = []
		for response: Dictionary in quest.responses:
			routes.append(_bounty_route(str(response.label), "BountyResponse_" + str(response.id), _bounty_respond.bind(str(response.id))))
		_bounty_scene("response", "Part 2 · Confrontation", "cliffside_storage",
			"How does Asmodeus answer his would-be follower?", routes, _open_guard_station)
		return
	var line: Dictionary = lines[page]
	_bounty_scene("confront_" + str(page), "Part 2 · Confrontation", "cliffside_storage",
		str(line.text), [_bounty_route("Next", "BountyDialogueNext", _bounty_confrontation.bind(page + 1))],
		_open_guard_station, _bounty_portrait(line), str(line.speaker))


func _bounty_respond(id: String) -> void:
	if not _bounty_context() or not _bounty_party().has("asmodeus"):
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "confrontation":
		return
	for response: Dictionary in GuardBounties.definition().responses:
		if response.id == id:
			record["response"] = id
			record.erase("loyalty")
			if _bounty_save(record):
				_bounty_loyalty()
			else:
				_bounty_confrontation(99)
			return


func _bounty_loyalty() -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "confrontation" or not _bounty_party().has("asmodeus"):
		return
	var routes: Array[Dictionary] = []
	for option: Dictionary in GuardBounties.definition().loyalty_options:
		routes.append(_bounty_route(str(option.label), "BountyLoyalty_" + str(option.id), _bounty_choose_loyalty.bind(str(option.id))))
	_bounty_scene("loyalty", "Part 2 · Loyalty", "cliffside_storage",
		"My lord would never waste his time protecting mortals. Why would a loyal demon do such a thing?",
		routes, _open_guard_station, _bounty_portrait({"id":"infernal_devotee"}), "Demon")


func _bounty_choose_loyalty(id: String) -> void:
	if not _bounty_context() or not _bounty_party().has("asmodeus"):
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "confrontation" or str(record.get("response", "")).is_empty():
		return
	for option: Dictionary in GuardBounties.definition().loyalty_options:
		if option.id == id:
			record["loyalty"] = id
			if _bounty_save(record):
				_bounty_ending(0)
			else:
				_bounty_loyalty()
			return


func _bounty_ending(page: int) -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "confrontation":
		return
	var quest := GuardBounties.definition()
	var lines: Array = []
	for response: Dictionary in quest.responses:
		if response.id == record.get("response"):
			lines.append({"speaker":"Asmodeus","id":"asmodeus","text":response.line})
	if lines.is_empty():
		_bounty_confrontation(0)
		return
	var loyalty_found := false
	for option: Dictionary in quest.loyalty_options:
		if option.id == record.get("loyalty"):
			lines.append({"speaker":"Asmodeus","id":"asmodeus","text":option.line})
			loyalty_found = true
	if not loyalty_found:
		_bounty_loyalty()
		return
	lines.append_array(quest.ending)
	if page >= lines.size():
		record["stage"] = "ready"
		if _bounty_save(record):
			_bounty_ready()
		return
	var line: Dictionary = lines[page]
	_bounty_scene("ending_" + str(page), "Part 2 · Confrontation", "cliffside_storage", str(line.text),
		[_bounty_route("Next", "BountyEndingNext", _bounty_ending.bind(page + 1))],
		_open_guard_station, _bounty_portrait(line), str(line.speaker))


func _bounty_ready() -> void:
	if not _bounty_context() or GuardBounties.read(save_data).get("stage") != "ready":
		return
	var note := "Recommended Lv %d · Tough optional boss. Guard the marked target to prevent Soul Feast from healing him. Bring Asmodeus and prepare your party." % GuardBounties.recommended(selected_profile)
	if not _bounty_party().has("asmodeus"):
		note += "\nUse Team Edit to bring Asmodeus."
	elif not _adventure_read().get("outing", {}).is_empty():
		note += "\nFinish your saved outing first."
	var routes: Array[Dictionary] = [_bounty_route("Challenge the demon", "BountyStartBattle", _bounty_start_battle, not _bounty_can_start())]
	if str(GuardBounties.read(save_data).get("loyalty", "")).is_empty():
		routes.append(_bounty_route("Review conversation", "BountyLegacyDialogue", _bounty_legacy_dialogue, not _bounty_can_start()))
	_bounty_scene("ready", "Part 3 · Battle", "cliffside_storage", note, routes, _open_guard_station)


func _bounty_legacy_dialogue() -> void:
	if not _bounty_can_start():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "ready" or not str(record.get("loyalty", "")).is_empty():
		return
	record["stage"] = "confrontation"
	if _bounty_save(record):
		_bounty_confrontation(0)
	else:
		_bounty_ready()


func _bounty_start_battle() -> void:
	if not _bounty_can_start() or GuardBounties.read(save_data).get("stage") != "ready":
		return
	_party_load()
	var active := _bounty_party()
	var reserves: Array = []
	var sheets := {}
	for id in party_engine.unlocked:
		var sheet: Dictionary = party_engine.sheet(id, save_data)
		if market_origin == "daily" and interlude_mode and interlude_engine != null and id == current_profile.get("pov"):
			sheet["hp"] = int(interlude_engine.state.get("hp", sheet.hp))
			sheet["max_hp"] = int(interlude_engine.state.get("max_hp", sheet.max_hp))
		sheets[id] = sheet
		if not active.has(id):
			reserves.append(id)
	if not active.has("asmodeus") or int(sheets["asmodeus"].hp) <= 0:
		_bounty_notice = "Asmodeus must be able to fight."
		_bounty_ready()
		return
	var profile := GuardBounties.profile(selected_profile)
	HOUSEHOLD.apply_profile(profile,HOUSEHOLD.read(save_data))
	var fight := PartyBattleEngine.new()
	fight.setup(active, reserves, sheets, ["infernal_devotee"], _bond_profile(profile, false, true))
	if fight.finished:
		_bounty_notice = "The party needs to recover first."
		_bounty_ready()
		return
	_bounty_notice = ""
	_bounty_battling = true
	adventure_battling = true # Use the existing real-encounter combat callbacks.
	party_battle = fight
	party_battle_area = "cliffside_storage"
	live_outlaw_scenario = {"title": "THE QUIET DEATHS · BOUNTY"}
	live_outlaw_active = true
	live_outlaw_resolved = false
	party_battle_active = true
	_party_battle_draw()


func _bounty_sync_routine(candidate: Dictionary) -> void:
	if market_origin != "daily" or not interlude_mode or interlude_engine == null:
		return
	var progress: Dictionary = candidate.get("campaigns", {}).get("love_beyond", {}).get("progression", {}).get(current_profile.get("pov", ""), {})
	for key in ["hp", "max_hp", "level", "xp"]:
		if progress.has(key):
			interlude_engine.state[key] = progress[key]


func _bounty_commit_turn(candidate: Dictionary, fight: RefCounted) -> bool:
	if _vanguard_battling: return _vanguard_commit_turn(candidate,fight)
	var love: Dictionary = candidate.get_or_add("campaigns", {}).get_or_add("love_beyond", {})
	var progress: Dictionary = love.get_or_add("progression", {})
	var quest := GuardBounties.definition()
	for unit: Dictionary in fight.allies + fight.reserves:
		var id := str(unit.id)
		var stats: Dictionary = progress.get(id, {}).duplicate(true)
		stats["hp"] = maxi(1, int(unit.hp))
		stats["max_hp"] = int(unit.max_hp)
		stats["level"] = int(unit.level)
		if fight.finished and fight.victory and fight.participated.has(id):
			stats = CharacterLeveling.grant_xp(stats, int(quest.xp))["progress"]
		progress[id] = stats
	if fight.finished and fight.victory:
		var record := GuardBounties.read(candidate)
		if record.get("stage") != "ready":
			return false
		var wallet: Dictionary = love.get_or_add("economy", {})
		wallet["gold"] = maxi(0, int(wallet.get("gold", 0))) + int(quest.gold)
		if GuardBounties.mercy_eligible(record):
			# The winning turn is durable. No more attempts, EXP or gold are
			# possible while the player decides the demon's fate.
			record["stage"] = "judgment"
		else:
			if not _bounty_grant_cleaver(candidate, false):
				return false
			record["stage"] = "completed"
			record["outcome"] = "slain"
		GuardBounties.put(candidate, record)
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		return false
	save_data = candidate
	_bounty_sync_routine(candidate)
	return true


func _do_adventure_turn(kind: String, action: Variant, target: int) -> bool:
	if not _bounty_battling:
		return super._do_adventure_turn(kind, action, target)
	if party_battle == null or party_battle.finished:
		return false
	var fight: RefCounted = party_battle
	var old := Adventure.capture(fight)
	var candidate := save_data.duplicate(true)
	var result: Dictionary = {}
	match kind:
		"move": result = fight.use_move(str(action), target)
		"bond": result = fight.use_bond(str(action), target)
		"guard_ally": result = fight.guard_ally(target)
		"switch": result = fight.switch_with_reserve(str(action))
		"item":
			var actor: Dictionary = fight.current_actor()
			var slot := int(action)
			var items: Array = actor.get("items", [])
			var id := str(items[slot].get("id", "")) if slot >= 0 and slot < items.size() else ""
			result = fight.use_food(slot, target)
			if result.get("ok", false):
				var inv := InventoryEngine.new()
				inv.begin(candidate, ContentStore.read_dictionary(ITEM_CATALOG))
				if inv.consume_battle_food(str(actor.id), slot, id, party_engine.unlocked):
					inv.write_to(candidate)
				else:
					Adventure.restore(fight, old)
					result = {"ok":false,"message":"That supply is no longer available."}
	if not result.get("ok", false):
		fight.last_log = str(result.get("message", "That action is unavailable."))
		_party_battle_draw()
		return false
	if not _bounty_commit_turn(candidate, fight):
		Adventure.restore(fight, old)
		fight.last_log = "Could not save this turn. Nothing was spent. Please try again."
		_party_battle_draw()
		return false
	if fight.finished:
		var won := bool(fight.victory)
		var vanguard := _vanguard_battling
		_bounty_close_battle()
		if vanguard:
			if not won and Vanguard.read(save_data).get("stage")=="final_ready":
				_vanguard_notice="Defeated. Recover, then return. No reward was granted."
			_vanguard_open()
		elif won:
			_bounty_open()
		else:
			_bounty_notice = "Defeated. Wounds and spent items are kept. Recover, then try again."
			_bounty_ready()
	else:
		var visual := _combat_hp_snapshot()
		visual["allies"] = old["allies"]
		visual["enemies"] = old["enemies"]
		_party_battle_draw()
		if kind != "bond":
			_combat_animate_changes(visual)
	return true


func _bounty_close_battle() -> void:
	_vanguard_battling = false
	_bounty_battling = false
	_close_adventure_battle()


func _bounty_retreat() -> void:
	if not _bounty_battling:
		return
	# All completed turns already committed wounds and consumed supplies.
	if _vanguard_battling:
		_bounty_close_battle()
		_vanguard_notice="Retreated. Recover and return whenever ready."
		_vanguard_open()
		return
	_bounty_close_battle()
	_bounty_notice = "Retreated. No bounty reward. Recover and return whenever ready."
	_bounty_ready()


func _finish_outlaw_encounter(retreated: bool) -> void:
	if _bounty_battling:
		_bounty_retreat()
	else:
		super._finish_outlaw_encounter(retreated)

# The secret option is RPG-exclusive; no manuscript branches or story
# checkpoints change. The same unique cleaver exists in either outcome.
const DEVOTEE_RECRUIT := "infernal_devotee_ally"

func _bounty_grant_cleaver(candidate: Dictionary, recruited: bool) -> bool:
	var inv := InventoryEngine.new()
	inv.begin(candidate, ContentStore.read_dictionary(ITEM_CATALOG))
	if not inv.add_to_backpack("demonic_cleaver"):
		return false
	if recruited:
		var love: Dictionary = candidate.get_or_add("campaigns", {}).get_or_add("love_beyond", {})
		love.get_or_add("arc1_story_flags", {})["bounty_devotee_recruited"] = true
		var stats: Dictionary = love.get_or_add("progression", {})
		# Reward fighter joins at a fixed fair level, not scaled to difficulty.
		stats[DEVOTEE_RECRUIT] = {"level":5,"xp":0,"hp":136,"max_hp":136}
		var roster := PartyEngine.new()
		roster.begin(candidate, ContentStore.read_dictionary(PARTY_CONFIG_PATH))
		if not inv.equip(DEVOTEE_RECRUIT, 0, "demonic_cleaver", roster.unlocked):
			return false
	inv.write_to(candidate)
	return true


func _bounty_judgment(page: int) -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "judgment" or not GuardBounties.mercy_eligible(record):
		return
	var quest := GuardBounties.definition()
	if page < 2:
		var demon := page == 0
		_bounty_scene("judgment_" + str(page), "Part 3 · After the battle", "cliffside_storage",
			str(quest.judgment.demon if demon else quest.judgment.asmodeus),
			[_bounty_route("Next", "BountyJudgmentNext", _bounty_judgment.bind(page + 1))],
			_open_guard_station, _bounty_portrait({"id":"infernal_devotee" if demon else "asmodeus"}), "Demon" if demon else "Asmodeus")
		return
	_bounty_scene("judgment_choice", "Part 3 · A choice", "cliffside_storage",
		"The demon lowers his head. “I understand, my lord. I will answer for what I have done.”",
		[_bounty_route("Spare under these terms", "BountySpare", _bounty_resolve.bind(true)),
		 _bounty_route("Finish him", "BountyFinish", _bounty_resolve.bind(false))],
		_open_guard_station, _bounty_portrait({"id":"infernal_devotee"}))


func _bounty_resolve(recruit: bool) -> void:
	if not _bounty_context():
		return
	var record := GuardBounties.read(save_data)
	if record.get("stage") != "judgment" or not GuardBounties.mercy_eligible(record):
		return
	var candidate := save_data.duplicate(true)
	if not _bounty_grant_cleaver(candidate, recruit):
		_bounty_notice = "Could not prepare the unique reward. Try again."
		_bounty_judgment(2)
		return
	record["stage"] = "completed"
	record["outcome"] = "recruited" if recruit else "slain"
	GuardBounties.put(candidate, record)
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		_bounty_notice = "Could not save the decision. Nothing was changed."
		_bounty_judgment(2)
		return
	save_data = candidate
	_bounty_notice = ""
	_bounty_open()


# Optional party banter lives between canon lines, never inside story_events.
# Stable arc keys and early exact-line anchors preserve old save offsets,
# chapter boundaries, choices, and the original manuscript.
const DEVOTEE_BANTER_DATA := "res://data/conversations/devotee_campaign.json"
var _devotee_banter_cues: Array = []
var _devotee_banter: Dictionary = {}
var _devotee_banter_page := 0

func _devotee_banter_clear() -> void:
	_devotee_banter = {}
	_devotee_banter_page = 0

func _devotee_banter_eligible() -> bool:
	if not story_mode or frontend.visible or interlude_mode or bear_mode or hunt_mode or alley_mode or battle_demo or party_battle_active or is_instance_valid(_blades_opening):
		return false
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	if not bool(love.get("arc1_story_flags", {}).get("bounty_devotee_recruited", false)):
		return false
	var slots: Array = love.get("party", {}).get("active", [])
	return slots.slice(0, 3).has(DEVOTEE_RECRUIT)

func _devotee_banter_for(beat: Dictionary) -> Dictionary:
	if beat.get("kind", "") != "line":
		return {}
	if _devotee_banter_cues.is_empty():
		_devotee_banter_cues = ContentStore.read_dictionary(DEVOTEE_BANTER_DATA).get("cues", [])
	for cue: Dictionary in _devotee_banter_cues:
		if cue.get("after_text", "") != beat.get("text", ""):
			continue
		if cue.has("arc_key") and cue["arc_key"] != beat.get("arc_key", ""):
			continue
		if not cue.has("arc_key") and int(beat.get("source_part", 0)) != int(cue["part"]):
			continue
		return cue
	return {}

func _devotee_banter_key() -> String:
	var line: Array = _devotee_banter["lines"][_devotee_banter_page]
	return VnArchive.key("devotee:%s:%d" % [_devotee_banter["id"], _devotee_banter_page], str(line[0]), str(line[1]))

func _devotee_banter_draw() -> void:
	_clear_buttons()
	_clear_story_illustration()
	var line: Array = _devotee_banter["lines"][_devotee_banter_page]
	speaker.text = str(line[0])
	message.text = str(line[1])
	subheading.text = "OPTIONAL PARTY BANTER" + ("  •  REPLAY" if _replay_part != 0 else "")
	var active := _portrait_speaker_id(str(line[0]))
	var left := "asmodeus"
	var right := DEVOTEE_RECRUIT if active != "haniel" else "haniel"
	var expressions := {"asmodeus":"smile", DEVOTEE_RECRUIT:"neutral", "haniel":"mad"}
	if active != "":
		expressions[active] = str(line[2])
	_present_speakers(left, right, expressions, active)
	_button("Continue", _advance_event)
	_button("Skip scene", _skip_story_dialogue)
	action_row.get_child(action_row.get_child_count() - 1).name = "SkipDialogueButton"
	if story_events[event_index].has("arc_part"):
		_button("Save and exit", _arc_bookmark_and_exit)
	_open_story_reader()
	_vn_show_line(false)


# A Wyvern’s Trust: optional quest, no fixed story scene or roster mutation.
const WyvernCare := preload("res://scripts/core/wyvern_care.gd")
const WYVERN_CARE_ART := "res://assets/love_beyond/wyvern_care/"
var _wyvern_notice := ""

func _wyvern_context() -> bool:
	return selected_campaign == "love_beyond" and _replay_part == 0 and _completed_story_part() >= 9 and not party_battle_active and not hunt_mode and not bear_mode and WyvernCare.available(save_data)

func _wyvern_commit(candidate: Dictionary) -> bool:
	if not _wyvern_context(): return false
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		_wyvern_notice = "Could not save. Nothing was spent or changed."
		return false
	save_data = candidate
	_wyvern_notice = ""
	return true

func _wyvern_scene(key: String, title: String, body: String, art_key: String, routes: Array, back: Callable, subtitle := "") -> void:
	_economy_load()
	var art := _polish_texture(WYVERN_CARE_ART + art_key + ".webp")
	if art == null: art = _bounty_art("forest_clearing")
	_render_market_view("wyvern_" + key, "market_street", {"mode":"quest","title":title,
		"wallet":economy_engine.wallet(),"notice":_wyvern_notice,"town_art":art,"body":body,
		"destinations":routes,"subtitle":subtitle,"back_label":"Back","back":back})
	# CG panels may depict characters; background plates never do.
	if art_key in ["cliff","egg_nest"] and key != "brief":
		scene_image.texture = art
	elif art_key not in ["cliff","egg_nest"]:
		var home := _polish_texture("res://assets/love_beyond/curated_chapters/arc1_continuation/homestead.webp")
		if home != null: scene_image.texture = home

func _wyvern_quest_back() -> void:
	if _guard_station_unlocked(save_data): _open_guard_station()
	else: _market_menu()

func _wyvern_quest() -> void:
	if not _wyvern_context(): return
	var r := WyvernCare.read(save_data)
	match str(r.quest):
		"completed":
			_wyvern_scene("complete","A Wyvern’s Trust","The captain’s report is closed. %s is safe with Haniel. Visit Wyvern Care in your daily routine." % r.name,
			str(r.stage),[],_wyvern_quest_back)
		"track":
			_wyvern_track()
		"nest":
			_wyvern_nest()
		"adopt":
			_wyvern_adoption()
		_:
			var blocked: bool = not _adventure_read().get("outing", {}).is_empty()
			var words := "Captain: Our scouts tracked the wyvern to a ledge above Cliffside. We need to know whether anything remains in the nest." if _guard_station_unlocked(save_data) else "Militia scout: The captain sent us to track the wyvern you drove away. We found its nesting cliffs. Would you investigate?"
			if blocked: words += " Finish the saved outing first."
			_wyvern_scene("brief","A Wyvern’s Trust",words,"cliff",
				[_bounty_route("Investigate the cliffs","WyvernAccept",_wyvern_accept,blocked)],_wyvern_quest_back,"Optional bounty · No gold or action cost")

func _wyvern_accept() -> void:
	if not _wyvern_context() or not _adventure_read().get("outing", {}).is_empty() or WyvernCare.read(save_data).quest != "": return
	var candidate := save_data.duplicate(true)
	var r := WyvernCare.read(candidate)
	r.quest = "track"
	WyvernCare.put(candidate,r)
	if _wyvern_commit(candidate): _wyvern_track()
	else: _wyvern_quest()

func _wyvern_track() -> void:
	var r := WyvernCare.read(save_data)
	var words := "A narrow ridge branches in two. Gale winds buffet loose shale on the exposed rim. Find a safe route to the nest. (%d/2 clues)" % r.clues.size()
	var routes: Array = [
		_bounty_route("Inspect tracks","WyvernTracks",_wyvern_clue.bind("tracks"),r.clues.has("tracks")),
		_bounty_route("Inspect the rockfall","WyvernRockfall",_wyvern_clue.bind("rock"),r.clues.has("rock"))]
	if r.clues.size() >= 2:
		routes.append(_bounty_route("Exposed ridge","WyvernExposed",_wyvern_route.bind(false)))
		routes.append(_bounty_route("Sheltered shelf","WyvernShelter",_wyvern_route.bind(true)))
	_wyvern_scene("track","A Wyvern’s Trust",words,"cliff",routes,_wyvern_quest_back,"Cliff investigation")

func _wyvern_clue(id: String) -> void:
	if not _wyvern_context() or id not in ["tracks","rock"]: return
	var candidate := save_data.duplicate(true)
	var r := WyvernCare.read(candidate)
	if r.quest != "track" or r.clues.has(id): return
	r.clues.append(id)
	WyvernCare.put(candidate,r)
	if not _wyvern_commit(candidate):
		_wyvern_track()
		return
	var words := "The clawmarks and wing scratches bend around the sheltered side. The wyvern used a ledge beneath the ridge." if id == "tracks" else "Small stones are sliding down the exposed ridge. The shelf below is protected from the gusts."
	var companions := _bounty_party()
	if id == "tracks" and companions.has("joren"): words += "
Joren: Look at that. It went around the nasty bit."
	elif id == "rock" and companions.has("alric"): words += "
Alric: Best not put yer weight on that."
	elif id == "rock" and companions.has("azazel"): words += "
Azazel: Gravity is a poor negotiating partner."
	_wyvern_scene("clue_"+id,"A Wyvern’s Trust",words,"cliff",[_bounty_route("Back to the ridge","WyvernClueBack",_wyvern_track)],_wyvern_quest_back)

func _wyvern_route(safe: bool) -> void:
	if not _wyvern_context(): return
	var candidate := save_data.duplicate(true)
	var r := WyvernCare.read(candidate)
	if r.quest != "track" or r.clues.size() < 2: return
	if not safe:
		_wyvern_scene("hazard","A Wyvern’s Trust","The shale gives way under a gust. The party scrambles back before the next rockfall. A sheltered path would avoid the hazard.",
			"cliff",[_bounty_route("Try another route","WyvernRetryRoute",_wyvern_track)],_wyvern_quest_back)
		return
	r.quest = "nest"
	WyvernCare.put(candidate,r)
	if _wyvern_commit(candidate): _wyvern_nest()
	else: _wyvern_track()

func _wyvern_nest() -> void:
	var words := "At the quiet nest, the adult is nowhere to be seen. Broken shells lie in the straw. One intact egg is still warm. Haniel kneels beside it."
	var party := _bounty_party()
	if party.has("azrael"): words += "
Azrael: The innocent bear no blame."
	elif party.has("infernal_devotee_ally"): words += "
Devotee: Surely my lord could persuade even a wyvern."
	elif party.has("alric"): words += "
Alric: Poor little thing."
	_wyvern_scene("nest","A Wyvern’s Trust",words,"egg_nest",[_bounty_route("Approach the egg","WyvernApproach",_wyvern_approach)],_wyvern_quest_back)

func _wyvern_approach() -> void:
	if not _wyvern_context(): return
	var candidate := save_data.duplicate(true)
	var r := WyvernCare.read(candidate)
	if r.quest != "nest": return
	r.quest = "adopt"
	WyvernCare.put(candidate,r)
	if _wyvern_commit(candidate): _wyvern_adoption()
	else: _wyvern_nest()

func _wyvern_adoption() -> void:
	_wyvern_scene("adopt","A Wyvern’s Trust","Asmodeus: We can barely feed ourselves.
Haniel [signing]: It did nothing wrong. I will care for it.
Asmodeus: ...Fine. I’ll find something to carry it in.",
		"egg_nest",[_bounty_route("Take the egg home","WyvernAdopt",_wyvern_adopt)],_wyvern_quest_back,"Optional adoption")

func _wyvern_adopt() -> void:
	if not _wyvern_context(): return
	var candidate := save_data.duplicate(true)
	var r := WyvernCare.read(candidate)
	if r.quest != "adopt" or r.adopted: return
	var inv := InventoryEngine.new()
	inv.begin(candidate,ContentStore.read_dictionary(ITEM_CATALOG))
	if inv.backpack_count(WyvernCare.EGG) == 0 and not inv.add_to_backpack(WyvernCare.EGG): return
	inv.write_to(candidate)
	r.quest = "completed"
	r.adopted = true
	r.seen.append("adoption")
	WyvernCare.put(candidate,r)
	if _wyvern_commit(candidate):
		_wyvern_scene("home","Wyvern Egg acquired","Haniel carries the egg home. Asmodeus offers his coat to keep it warm, insisting it's only because she asked. Name your new companion from Wyvern Care.",
			"egg",[_bounty_route("Name companion","WyvernNameAdopt",_wyvern_name.bind(true)),_bounty_route("Keep Bramble","WyvernKeepName",_wyvern_quest_back)],_wyvern_quest_back)
	else: _wyvern_adoption()

func _wyvern_care() -> void:
	if not _wyvern_context() or not interlude_mode or interlude_engine == null: return
	var r := WyvernCare.read(save_data)
	if not r.adopted: return
	var pantry := HOUSEHOLD.read(save_data)
	var words := "%s · %s · %d/%d feeding days
Shared food: %d. " % [r.name,str(r.stage).capitalize(),r.feeds,WyvernCare.ADULT,pantry.food]
	if r.stage == "adult": words += "Guardian of the Heavens unlocked. Feeding is optional."
	else: words += "2 food per day. Missed days simply pause growth."
	if r.stage == "juvenile": words += " May find extra food on adventures."
	var problem := WyvernCare.feed_problem(save_data)
	if not problem.is_empty(): words += "
" + problem
	var routes: Array = [_bounty_route("Feed · 2 food","WyvernFeed",_wyvern_feed.bind(false),not problem.is_empty()),
		_bounty_route("Name companion","WyvernRename",_wyvern_name.bind(false))]
	var pending: Array = r.pending
	# Adoption art already appeared at the end of the quest; never gate growth.
	if not pending.is_empty():
		routes.append(_bounty_route("Care scene","WyvernEvent",_wyvern_event.bind(str(pending[0]))))
	else:
		routes.append(_bounty_route("Spend time together","WyvernVisit",_wyvern_visit, not WyvernCare.visit_available(save_data)))
	_wyvern_scene("care","Wyvern Care",words,str(r.stage),routes,_homestead_return,"One feeding per shared day · No action cost")

func _wyvern_feed(confirmed: bool) -> void:
	if not _wyvern_context() or not interlude_mode: return
	if not WyvernCare.feed_problem(save_data).is_empty():
		_wyvern_care()
		return
	if WyvernCare.low_food(save_data) and not confirmed:
		var r := WyvernCare.read(save_data)
		_wyvern_scene("warning","Low food supplies","Feeding will leave Asmodeus and Haniel very short of food. You can hunt first or choose to feed anyway.",str(r.stage),
			[_bounty_route("Feed anyway","WyvernFeedAnyway",_wyvern_feed.bind(true)),_bounty_route("Not now","WyvernNotNow",_wyvern_care)],_wyvern_care)
		return
	var candidate := save_data.duplicate(true)
	var before := WyvernCare.read(candidate)
	if not WyvernCare.feed(candidate,confirmed): return
	var r := WyvernCare.read(candidate)
	if before.stage == "egg" and r.stage != "egg":
		# Hatching transforms the protected quest item. No public inventory
		# action can consume or discard it.
		var backpack: Dictionary = candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("inventory",{}).get_or_add("backpack",{})
		backpack.erase(WyvernCare.EGG)
	if _wyvern_commit(candidate):
		if not r.pending.is_empty():
			_wyvern_event(str(r.pending[0]))
			return
	_wyvern_care()

func _wyvern_event(id: String) -> void:
	if not _wyvern_context() or not interlude_mode: return
	var r := WyvernCare.read(save_data)
	if not r.pending.has(id) or r.seen.has(id): return
	var row := WyvernCare.event(save_data,id)
	if row.is_empty():
		_wyvern_care()
		return
	_wyvern_scene("event_"+id,str(row.title),str(row.body),str(row.get("art",row.stage)),[_bounty_route("Continue","WyvernEventDone",_wyvern_event_done.bind(id))],_wyvern_care,"Care moment")

func _wyvern_event_done(id: String) -> void:
	if not _wyvern_context(): return
	var candidate := save_data.duplicate(true)
	if WyvernCare.finish_event(candidate,id): _wyvern_commit(candidate)
	_wyvern_care()

func _wyvern_visit() -> void:
	if not _wyvern_context() or not interlude_mode: return
	var candidate := save_data.duplicate(true)
	var id := WyvernCare.visit(candidate)
	if id.is_empty():
		_wyvern_notice = "Nothing new today. Enjoy the quiet or come back another day."
		_wyvern_care()
		return
	if _wyvern_commit(candidate): _wyvern_event(id)
	else: _wyvern_care()

func _wyvern_name(from_adoption: bool) -> void:
	if not _wyvern_context() or not WyvernCare.read(save_data).adopted: return
	var dialog := AcceptDialog.new()
	dialog.title = "Name your wyvern"
	dialog.name = "WyvernNameDialog"
	var edit := LineEdit.new()
	edit.name = "WyvernNameField"
	edit.max_length = 24
	edit.text = str(WyvernCare.read(save_data).name)
	edit.placeholder_text = WyvernCare.DEFAULT_NAME
	edit.custom_minimum_size = Vector2(220,42)
	dialog.add_child(edit)
	add_child(dialog)
	dialog.register_text_enter(edit)
	dialog.confirmed.connect(func():
		var name_text := edit.text.strip_edges().left(24)
		if name_text.is_empty(): name_text = WyvernCare.DEFAULT_NAME
		var candidate := save_data.duplicate(true)
		var r := WyvernCare.read(candidate)
		r.name = name_text
		WyvernCare.put(candidate,r)
		_wyvern_commit(candidate)
		dialog.queue_free()
		if from_adoption: _wyvern_quest_back()
		else: _wyvern_care())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	edit.grab_focus()
	edit.select_all()

func _settle_adventure(trip: Dictionary, fight: RefCounted, outcome: String) -> Dictionary:
	var result := super._settle_adventure(trip,fight,outcome)
	if outcome == "won" and _replay_part == 0:
		var amount := WyvernCare.bonus(save_data,str(trip.get("entry",{}).get("id","")))
		if amount > 0:
			result.get_or_add("resources",[]).append("+%d Food · %s found a little extra" % [amount,WyvernCare.read(save_data).name])
	return result

# Special Bounty: Crimson Vanguard. The guest is local to this encounter;
# the canonical party and story flags never acquire Tavia.
const Vanguard := preload("res://scripts/core/crimson_vanguard.gd")
const VANGUARD_ART := "res://assets/love_beyond/vanguard/"
var _vanguard_battling := false
var _vanguard_notice := ""

func _vanguard_context() -> bool:
	return selected_campaign == "love_beyond" and _bounty_context()

func _vanguard_save(record: Dictionary) -> bool:
	var candidate := save_data.duplicate(true)
	Vanguard.put(candidate, record)
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		_vanguard_notice = "Could not save. No changes were made."
		return false
	save_data = candidate
	_vanguard_notice = ""
	return true

func _vanguard_scene(key: String, phase: String, words: String, routes: Array, area := "forest_caravan_stop", portrait := "") -> void:
	_economy_load()
	var art := _bounty_art(area)
	var data := {"mode":"quest","title":"The Crimson Vanguard","wallet":economy_engine.wallet(),
		"notice":_vanguard_notice,"town_art":art,"body":words,"destinations":routes,
		"subtitle":phase,"back_label":"Leave","back":_open_guard_station}
	if not portrait.is_empty(): data["portrait"] = _polish_texture(VANGUARD_ART + portrait)
	_render_market_view("vanguard_"+key, "market_street", data)
	scene_image.texture = art

func _vanguard_open() -> void:
	if not _vanguard_context(): return
	var rec := Vanguard.read(save_data)
	match str(rec.get("stage","")):
		"investigate": _vanguard_clues()
		"deduce": _vanguard_deduction()
		"meet": _vanguard_meet(0)
		"duel_ready": _vanguard_ready(true)
		"reconcile": _vanguard_reconcile()
		"final_ready": _vanguard_ready(false)
		"reward": _vanguard_reward(0)
		"completed": _vanguard_reward(2)
		_:
			_vanguard_scene("brief","Special Bounty",
				"Captain: Caravans are being attacked. Witnesses report strangers in unfamiliar uniforms. Find proof before we accuse anyone.\n\nRecommended Lv %d." % Vanguard.recommended(selected_profile),
				[_bounty_route("Accept bounty","VanguardAccept",_vanguard_accept)],"cliffside_guard_station")

func _vanguard_accept() -> void:
	if not _vanguard_context() or not Vanguard.read(save_data).is_empty(): return
	_vanguard_save({"stage":"investigate","clues":[],"wrong_deductions":0})
	_vanguard_open()

func _vanguard_clues() -> void:
	var rec := Vanguard.read(save_data)
	var clues: Array = rec.get("clues",[])
	var routes: Array = []
	for id: String in Vanguard.CLUES:
		var label := str(Vanguard.CLUES[id][0]) + (" ✓" if clues.has(id) else "")
		routes.append(_bounty_route(label,"VanguardClue_"+id,_vanguard_clue.bind(id)))
	routes.append(_bounty_route("Evaluate evidence","VanguardDeduce",_vanguard_evaluate,clues.size()!=Vanguard.CLUES.size()))
	_vanguard_scene("clues","Investigation · %d/5" % clues.size(),
		"Follow the caravan route. Look for material evidence and compare it with the witness's account.\nClues: %d / 5" % clues.size(),routes)

func _vanguard_clue(id: String) -> void:
	if not _vanguard_context() or Vanguard.read(save_data).get("stage") != "investigate" or not Vanguard.CLUES.has(id): return
	var clue: Array = Vanguard.CLUES[id]
	var line := str(clue[1])
	if id == "marks": line += "\nAsmodeus: Whoever swung this thing wasn't aiming for elegance."
	if id == "tracks": line += "\nHaniel (signing): There were more than two or three."
	_vanguard_scene("clue_"+id,"Clue · "+str(clue[0]),line,[_bounty_route("Record clue","VanguardRecord",_vanguard_record.bind(id))],str(clue[2]))

func _vanguard_record(id: String) -> void:
	if not _vanguard_context() or not Vanguard.CLUES.has(id): return
	var rec := Vanguard.read(save_data)
	if rec.get("stage") != "investigate": return
	if not rec.clues.has(id):
		rec.clues.append(id)
		_vanguard_save(rec)
	_vanguard_open()

func _vanguard_evaluate() -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage") != "investigate" or rec.get("clues",[]).size()!=5: return
	rec.stage = "deduce"
	_vanguard_save(rec)
	_vanguard_open()

func _vanguard_deduction() -> void:
	_vanguard_scene("deduce","Evaluate evidence","The witness saw uniforms. But the fabric, cuts and tracks suggest what?",
		[_bounty_route("The strangers are guilty","VanguardWrong",_vanguard_answer.bind(false)),
		 _bounty_route("Someone is impersonating them","VanguardCorrect",_vanguard_answer.bind(true))])

func _vanguard_answer(correct: bool) -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage")!="deduce": return
	if correct:
		rec.stage="meet"
		_vanguard_save(rec)
		_vanguard_open()
	else:
		rec.wrong_deductions=int(rec.get("wrong_deductions",0))+1
		if _vanguard_save(rec):
			_vanguard_scene("wrong","Reconsider","Haniel (signing): A coat doesn't tell us who wore it. Why would disciplined knights attack in such a disorderly way?",
				[_bounty_route("Reconsider clues","VanguardRetry",_vanguard_deduction)])
		else: _vanguard_open()

func _vanguard_meet(page: int) -> void:
	if Vanguard.read(save_data).get("stage")!="meet": return
	var lines := [
		"Tavia's detachment tends a wounded merchant and checks the road. She approaches, hand resting on her sword.\n\nTavia: I'm a Syndrian knight.",
		"Asmodeus: A what?\n\nTavia: Never mind, anyways.",
		"Tavia: My people are being blamed for these attacks. You were seen near the road. What have you found?\n\nHaniel holds out the evidence."
	]
	if page < lines.size():
		_vanguard_scene("meet_"+str(page),"The foreign knight",lines[page],
			[_bounty_route("Continue","VanguardMeetNext",_vanguard_meet.bind(page+1))],"forest_caravan_stop","tavia_portrait.webp")
	else:
		_vanguard_scene("choice","Choose your response","Tavia: Show me your evidence and we can resolve this. Or if you insist, prove your accusations in a controlled duel.",
			[_bounty_route("Present the evidence","VanguardDiplomacy",_vanguard_choose.bind(false)),
			_bounty_route("Challenge Tavia","VanguardDuel",_vanguard_choose.bind(true))],"forest_caravan_stop","tavia_portrait.webp")

func _vanguard_choose(duel: bool) -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage")!="meet": return
	rec.route = "confrontational" if duel else "diplomatic"
	rec.stage = "duel_ready" if duel else "final_ready"
	_vanguard_save(rec)
	_vanguard_open()

func _vanguard_ready(duel: bool) -> void:
	var description := "Tavia: No killing. You'll have your answer when we lower our blades. Watch my stance.\nRecommended Lv %d." % Vanguard.recommended(selected_profile) if duel else "The tracks lead to the impostors' camp. Tavia joins the party as a temporary guest in the third battle slot. Take down the outlaws to break their formation.\nRecommended Lv %d." % Vanguard.recommended(selected_profile)
	_vanguard_scene("ready_"+str(duel),"Secret duel" if duel else "The False Vanguard",description,
		[_bounty_route("Begin controlled duel" if duel else "Attack the impostors","VanguardStart",_vanguard_start.bind(duel),not _adventure_read().get("outing",{}).is_empty())],
		"forest_caravan_stop" if duel else "camp_lookout","tavia_portrait.webp")

func _vanguard_reconcile() -> void:
	var rec := Vanguard.read(save_data)
	if rec.get("stage")!="reconcile": return
	var body := "Tavia lowers her sword. 'Well fought. I was wrong to doubt you.' She examines the evidence." if rec.get("duel_outcome")=="won" else "Tavia sheathes her blade and helps the fallen party to their feet. 'Enough. No one has to die for a misunderstanding.' She examines the evidence."
	_vanguard_scene("reconcile","Reconciliation",body+"\n\nTavia: These are stolen uniforms. Let's find the people responsible.",
		[_bounty_route("Cooperate","VanguardCooperate",_vanguard_cooperate)],"forest_caravan_stop","tavia_portrait.webp")

func _vanguard_cooperate() -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage")!="reconcile": return
	rec.stage="final_ready"
	_vanguard_save(rec)
	_vanguard_open()

func _vanguard_start(duel: bool) -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage") != ("duel_ready" if duel else "final_ready") or not _adventure_read().get("outing",{}).is_empty(): return
	_party_load()
	var active := _bounty_party()
	var reserves: Array = []
	var sheets := {}
	for id in party_engine.unlocked:
		var sheet: Dictionary = party_engine.sheet(id,save_data)
		if market_origin == "daily" and interlude_mode and interlude_engine != null and id == current_profile.get("pov"):
			sheet["hp"] = int(interlude_engine.state.get("hp",sheet.hp))
			sheet["max_hp"] = int(interlude_engine.state.get("max_hp",sheet.max_hp))
		sheets[id]=sheet
		if not active.has(id): reserves.append(id)
	if not active.any(func(id): return int(sheets[id].hp)>0):
		_vanguard_notice="Recover your party before trying again."
		_vanguard_ready(duel)
		return
	if not duel:
		if active.size()>=3:
			reserves.append(active.pop_back())
		active.append(Vanguard.GUEST)
		sheets[Vanguard.GUEST]=Vanguard.guest_sheet()
		if not active.any(func(id): return id!=Vanguard.GUEST and int(sheets[id].hp)>0):
			_vanguard_notice="Put at least one healthy hero in the first two slots."
			_vanguard_ready(false)
			return
	var profile := Vanguard.profile(selected_profile)
	HOUSEHOLD.apply_profile(profile,HOUSEHOLD.read(save_data))
	var fight := PartyBattleEngine.new()
	fight.setup(active,reserves,sheets,["tavia_valoryn"] if duel else ["false_vanguard_commander","false_vanguard_outlaw","false_vanguard_outlaw"],_bond_profile(profile,false,true))
	if fight.finished: return
	if duel and not rec.get("secret_discovered",false):
		rec.secret_discovered=true
		if not _vanguard_save(rec):
			_vanguard_ready(true)
			return
	_vanguard_notice=""
	_vanguard_battling=true
	_bounty_battling=true
	adventure_battling=true
	party_battle_active=true
	party_battle=fight
	party_battle_area="forest_clearing" if duel else "forest_camp"
	live_outlaw_scenario={"title":"TAVIA VALORYN · SECRET DUEL" if duel else "FALSE VANGUARD COMMANDER"}
	live_outlaw_active=true
	live_outlaw_resolved=false
	_party_battle_draw()

func _vanguard_commit_turn(candidate: Dictionary, fight: RefCounted) -> bool:
	var rec := Vanguard.read(candidate)
	var duel: bool = rec.get("stage")=="duel_ready"
	if not duel and rec.get("stage")!="final_ready": return false
	var love: Dictionary = candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
	var progress: Dictionary = love.get_or_add("progression",{})
	for unit: Dictionary in fight.allies + fight.reserves:
		var id := str(unit.id)
		if id==Vanguard.GUEST: continue
		var stats: Dictionary = progress.get(id,{}).duplicate(true)
		stats["hp"]=maxi(1,int(unit.hp))
		stats["max_hp"]=int(unit.max_hp)
		stats["level"]=int(unit.level)
		if fight.finished and fight.victory and fight.participated.has(id):
			stats=CharacterLeveling.grant_xp(stats,20 if duel else 60)["progress"]
		progress[id]=stats
	if fight.finished:
		if duel:
			rec.stage="reconcile"
			rec.duel_outcome="won" if fight.victory else "lost"
			rec.duel_rewarded=fight.victory
		elif fight.victory:
			var inv := InventoryEngine.new()
			inv.begin(candidate,ContentStore.read_dictionary(ITEM_CATALOG))
			if inv.ownership_count(Vanguard.REWARD)==0 and not inv.add_to_backpack(Vanguard.REWARD): return false
			inv.write_to(candidate)
			rec.stage="reward"
			rec.final_victory=true
			rec.rewarded=true
		if fight.victory:
			var wallet: Dictionary=love.get_or_add("economy",{})
			wallet["gold"]=maxi(0,int(wallet.get("gold",0)))+(12 if duel else 45)
	Vanguard.put(candidate,rec)
	if not party_disable_disk_writes and not _write_campaign_save(candidate): return false
	save_data=candidate
	_bounty_sync_routine(candidate)
	return true

func _vanguard_reward(page: int) -> void:
	var rec := Vanguard.read(save_data)
	if rec.get("stage") not in ["reward","completed"]: return
	if page==0:
		_vanguard_scene("thanks","The captain has the evidence","Tavia: For your assistance. A commendation of the Royal Vanguard.\n\nAsmodeus: What's it worth?\nTavia: It's an honor.\nAsmodeus: So... nothing?\n\nHaniel elbows him.\nTavia: You're welcome. Keep each other safe.",
			[_bounty_route("Accept commendation","VanguardRewardNext",_vanguard_reward.bind(1))],"cliffside_guard_station","tavia_portrait.webp")
	elif page==1:
		_vanguard_scene("gift","Special Bounty Reward","SPECIAL BOUNTY COMPLETE\nUNIQUE ITEM ACQUIRED — VANGUARD'S INSIGNIA\n\nEquip it in an item slot. First successful Guard Ally block each battle heals 5% of the protected ally's maximum HP.\n45 G · 60 EXP per participant.",
			[_bounty_route("Finish","VanguardFinish",_vanguard_finish)],"cliffside_guard_station","insignia.png")
	else:
		_vanguard_scene("complete","Completed · reward claimed","The impostors were defeated. Tavia and her detachment departed warmly.\n\nVanguard's Insignia awarded. Secret duel: "+str(rec.get("duel_outcome","not discovered"))+".",[],"cliffside_guard_station","insignia.png")

func _vanguard_finish() -> void:
	var rec := Vanguard.read(save_data)
	if not _vanguard_context() or rec.get("stage")!="reward": return
	rec.stage="completed"
	_vanguard_save(rec)
	_vanguard_open()

func _special_bounty_archive() -> void:
	var content := _title_panel("SPECIAL BOUNTIES","Completed optional adventures · one-of-a-kind rewards")
	var quiet := GuardBounties.read(save_data)
	var trust := WyvernCare.read(save_data)
	var vanguard := Vanguard.read(save_data)
	if quiet.get("stage")=="completed":
		_front_label(content,"THE QUIET DEATHS · Complete\nInfernal Devotee · Demonic Cleaver",16)
	if trust.get("adopted",false):
		_front_label(content,"A WYVERN'S TRUST · Complete\nCliffside Wyvern · Wyvern companion",16)
	if vanguard.get("rewarded",false):
		_front_label(content,"THE CRIMSON VANGUARD · Complete\nFalse Vanguard Commander · Vanguard's Insignia",16)
	if vanguard.get("secret_discovered",false):
		_front_label(content,"Secret encounter: Tavia Valoryn · "+str(vanguard.get("duel_outcome","discovered")),14)
	elif vanguard.get("rewarded",false):
		_front_label(content,"Secret encounter: Undiscovered",14)
	if quiet.get("stage")!="completed" and not trust.get("adopted",false) and not vanguard.get("rewarded",false) and not vanguard.get("secret_discovered",false):
		_front_label(content,"No completed special bounties yet.",16)
	_front_button(content,"Back to Extras",_show_love_extras,44).name="SpecialBountyBack"

# Homestead expansion, kept inside the optional post-Part Nine routine.
const HomeLife := preload("res://scripts/core/homestead_life.gd")
var _home_life_notice := ""

func _daily_action_detail(id: String) -> Dictionary:
	var detail:=super._daily_action_detail(id)
	if not _home_projects_available():return detail
	if id=="garden":
		var g:=HomeLife.garden(save_data)
		detail["compact_title"]={"plant":"Plant crop","harvest":"Harvest crop","wait":"Crops growing"}.get(g.kind,"Garden")
		detail["cost"]="1 action" if g.kind!="wait" else ("%d dawn%s left" % [g.next_dawn,"" if int(g.next_dawn)==1 else "s"])
		if g.kind=="wait" and g.ripe:
			detail["compact_title"]="Pantry full"
			detail["cost"]="Make room"
		detail["description"]=str(g.summary)+". Crops ripen after two shared dawns; never spoil."
	elif id=="woodwork":
		detail["description"]="Prepare one usable timber bundle and learn carpentry with Alric. Timber funds later home projects."
	elif id=="rest" and HomeProjects.stage(save_data)>=6:
		detail["description"]="Recover up to 50 HP in the sheltered rest nook."
	return detail

func _home_commit(candidate: Dictionary, routine: Dictionary = {}) -> bool:
	if not _home_projects_available() or candidate.is_empty():return false
	if not routine.is_empty():
		var love:Dictionary=candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
		love.get_or_add("interludes",{})[current_interlude_id]=routine.duplicate(true)
		var pov:=str(current_profile.get("pov",""))
		var stats:Dictionary=love.get_or_add("progression",{}).get(pov,{}).duplicate(true)
		for key in ["hp","max_hp","level","xp","supplies"]:
			stats[key]=int(routine.get(key,0))
		love.progression[pov]=stats
	if not party_disable_disk_writes and not _write_campaign_save(candidate):
		_home_life_notice="Could not save. No resources or actions were spent."
		return false
	save_data=candidate
	if not routine.is_empty():interlude_engine.state=routine
	_home_life_notice=""
	return true

func _take_interlude_action(id: String) -> void:
	if not _is_homestead_day() or id not in ["garden","woodwork","rest"]:
		super._take_interlude_action(id)
		return
	if not _home_projects_available() or not interlude_engine.can_spend_action():return
	var pov:=str(current_profile.get("pov",""))
	var state:Dictionary=interlude_engine.snapshot()
	var candidate:=save_data.duplicate(true)
	var description:=""
	match id:
		"garden":
			if pov!="asmodeus":return
			var g:=HomeLife.garden(save_data)
			if g.kind=="wait":return
			candidate=HomeLife.tend(save_data,str(g.kind),int(g.plot),HomeLife.day(save_data))
			if candidate.is_empty():return
			state["gardening_sessions"]=int(state.get("gardening_sessions",0))+1
			description="Asmodeus plants bed %d. Ready after two dawns." % (int(g.plot)+1) if g.kind=="plant" else "Asmodeus harvests bed %d. +%d food." % [int(g.plot)+1,int(g["yield"])]
		"woodwork":
			if pov!="haniel":return
			state["woodwork_sessions"]=int(state.get("woodwork_sessions",0))+1
			description="Haniel prepares a piece of timber with Alric's tools. +1 timber for future household upgrades."
		"rest":
			var recovery:=50 if HomeProjects.stage(save_data)>=6 else 35
			var amount:=mini(int(state.max_hp)-int(state.hp),recovery)
			state.hp=int(state.hp)+amount
			# Preserve the existing active-companion recovery, applying the
			# nook's bonus to the same group and committing all HP atomically.
			var roster:=PartyEngine.new()
			roster.begin(save_data,ContentStore.read_dictionary(PARTY_CONFIG_PATH))
			var progress:Dictionary=candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("progression",{})
			for ally: String in roster.active:
				if ally.is_empty() or ally==pov:continue
				var sheet:Dictionary=roster.sheet(ally,save_data)
				var prior:Dictionary=progress.get(ally,{}).duplicate(true)
				prior["max_hp"]=int(sheet.get("max_hp",100))
				prior["hp"]=mini(int(prior.max_hp),int(sheet.get("hp",prior.max_hp))+recovery)
				progress[ally]=prior
			description="%s and active companions rest. Restored %d HP to %s." % [pov.capitalize(),amount,pov.capitalize()]
	state.actions_left=int(state.actions_left)-1
	if _home_commit(candidate,state):last_activity_text=description
	else:last_activity_text=_home_life_notice
	_draw_interlude()

const Cooking:=preload("res://scripts/core/cooking.gd")
const CookingSurface:=preload("res://scripts/core/cooking_canvas.gd")
var _cooking_canvas:Control
var _cooking_notice:=""

func _show_home_kitchen() -> void:
	if not _home_projects_available():return
	var ledger:=HOUSEHOLD.read(save_data)
	var r:=HomeLife.read(save_data)
	var active:=Cooking.job(save_data)
	var body:="%d/%d food · %d hunger" % [ledger.food,HOUSEHOLD.capacity(ledger),ledger.hunger]
	var discovered:int=IngredientGarden.read(save_data).discovered.size()
	if discovered>0:body+="\n%d named ingredients discovered in the garden." % discovered
	var routes:Array=[]
	var already:=int(r.meal_day)==HomeLife.day(save_data)
	if already:
		var current:Dictionary=HomeLife.MEALS.get(r.meal_id,{})
		body+="\n%s served. %s" % [str(current.get("name","Meal")),("Recovery applied." if MealCatalog.benefit(str(r.meal_id)).kind=="heal" else MealCatalog.label(str(r.meal_id))+" until dawn.")]
		if r.has("meal_quality"):body+=" · %s %d/100" % [r.meal_rating,int(r.meal_quality)]
	for id:String in ["root_stew","hearty_roast"]:
		var recipe:Dictionary=HomeLife.MEALS[id]
		if int(recipe.stage)>HomeProjects.stage(save_data):continue
		body+="\n%s: −%d hunger · %s" % [recipe.name,recipe.relief,MealCatalog.label(id)]
		routes.append(_bounty_route("Quick cook "+str(recipe.name)+" · "+str(recipe.cost)+" Food","HomeCook_"+id,_home_cook.bind(id,HomeLife.day(save_data)),already or int(ledger.food)<int(recipe.cost) or not active.is_empty()))
		if current_profile.get("pov")=="asmodeus" and active.is_empty():
			routes.append(_bounty_route("Cook by hand · "+str(recipe.name),"HomeHandCook_"+id,_home_cooking_begin.bind(id),not Cooking.can_begin(save_data,id)))
	if current_profile.get("pov")=="asmodeus":
		if not active.is_empty():routes.append(_bounty_route("Resume "+str(HomeLife.MEALS[active.recipe].name),"HomeHandCookResume",_home_cooking_view))
	else:
		routes.append(_bounty_route("Asmodeus's cooking station","HomeHandCookSwitch",_home_cooking_switch))
	var known_count:=0
	for id in HomeLife.MEALS:
		if HomeLife.MEALS[id].group!="Pantry basics" and HomeLife.recipe_known(save_data,id):known_count+=1
	routes.append(_bounty_route("Tropical recipe book · "+str(known_count)+"/"+str(HomeLife.MEALS.size()-2),"HomeRecipeBook",_home_recipe_book))
	_economy_load()
	_render_market_view("home_kitchen","forest_camp",{"mode":"quest","title":"HOMESTEAD KITCHEN","wallet":economy_engine.wallet(),"notice":_home_life_notice,
		"body":body,"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,
		"subtitle":"Cook once per shared day · no daily action","back_label":"Back to homestead","back_id":"HomeKitchenBack","back":_homestead_return})
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _home_cooking_switch()->void:
	if not _home_projects_available():return
	_enter_homestead("asmodeus");_show_home_kitchen()

func _home_cooking_context()->bool:
	return _home_projects_available() and current_profile.get("pov")=="asmodeus"

func _home_cooking_begin(id:String)->void:
	if not _home_cooking_context():return
	var c:=Cooking.begin(save_data,id)
	if not c.is_empty() and _home_commit(c):
		_cooking_notice="";_home_cooking_view()
	else:
		_home_life_notice="Cannot start that recipe today.";_show_home_kitchen()

func _home_cooking_factory()->Control:
	var canvas:=CookingSurface.new();canvas.name="CookingSurface"
	canvas.setup(Cooking.job(save_data));canvas.cook_action.connect(_home_cooking_action)
	_cooking_canvas=canvas
	return canvas

func _home_cooking_view()->void:
	if not _home_cooking_context():return
	var j:=Cooking.job(save_data)
	if j.is_empty():_show_home_kitchen();return
	var step:int=j.step;var token:=int(j.token);var rule:=Cooking.spec(j);var recipe:Dictionary=HomeLife.MEALS[j.recipe]
	var routes:Array=[];var body:=""
	match step:
		0:
			body="Swipe a knife across the ingredients. Cut each once. No timer, no missed ingredients."
			routes.append(_bounty_route("Chop next","CookNextCut",_home_cooking_next.bind(token)))
		1:
			var names:=Cooking.season_names(j)
			body="The recipe calls for %d %s, %d %s and %d %s. Tap jars or use buttons; remove extra pinches." % [rule.season[0],names[0].to_lower(),rule.season[1],names[1].to_lower(),rule.season[2],names[2].to_lower()]
			for i in 3:
				routes.append(_bounty_route("+ "+str(names[i]),"CookSeason_"+str(i),_home_cooking_action.bind(token,"season",i)))
				routes.append(_bounty_route("− "+str(names[i]),"CookUnseason_"+str(i),_home_cooking_action.bind(token,"unseason",i)))
			routes.append(_bounty_route("Seasoning finished","CookSeasonDone",_home_cooking_action.bind(token,"season_done",-1)))
		2:
			body="Keep the mixture in the green range. Black ice −18; hellfire +18. Each mix warms it by 8. No timer." if Cooking.cold(j) else "Keep the food in the green range when stirring. Hellfire +18 heat; black ice −18. Each stir cools by 10. Take your time."
			routes.append(_bounty_route("Hellfire +18","CookHellfire",_home_cooking_action.bind(token,"fire",-1)))
			routes.append(_bounty_route("Black ice −18","CookBlackIce",_home_cooking_action.bind(token,"ice",-1)))
			routes.append(_bounty_route("Mix / crush ice" if Cooking.cold(j) else ("Turn and baste" if recipe.style in ["roast","grill"] else "Stir pot"),"CookStir",_home_cooking_action.bind(token,"stir",-1)))
		3:
			body="Drag a serving from the vessel to each portion. Or tap the serving buttons."
			for i in 2:routes.append(_bounty_route("Serve "+["Asmodeus","Haniel"][i],"CookPlate_"+str(i),_home_cooking_action.bind(token,"plate",i)))
		4:
			var score:=Cooking.quality(j);var relief:int=int(recipe.relief)+Cooking.relief(j)
			body="%s · %d/100. Feed the pair: −%d hunger. %s. Costs %d food once." % [Cooking.rating(j),score,relief,MealCatalog.label(str(j.recipe)),recipe.cost]
			if not recipe.ingredients.is_empty():body+="\nIncludes the listed harvested ingredients."
			routes.append(_bounty_route("Enjoy together · "+str(recipe.cost)+" Food","CookServe",_home_cooking_serve.bind(token),not HomeLife.recipe_supplied(save_data,str(j.recipe))))
	routes.append(_bounty_route("Cancel cooking","CookCancel",_home_cooking_cancel.bind(token)))
	_economy_load()
	var data:Dictionary={"mode":"quest","title":"ASMODEUS'S KITCHEN · "+Cooking.step_name(j).to_upper(),"wallet":economy_engine.wallet(),"notice":_cooking_notice,
		"body":body,"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,"subtitle":"Shared food pantry · no daily action",
		"back_label":"Back / keep progress","back":_show_home_kitchen,"preview_factory":_home_cooking_factory,"workshop":true,"workshop_actor":"res://assets/love_beyond/dialogue_portraits/asmodeus/neutral.webp"}
	_render_market_view("home_cook","forest_camp",data)
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _home_cooking_action(token:int,kind:String,index:int)->void:
	if not _home_cooking_context() or _market_view_key!="home_cook" or not is_instance_valid(_cooking_canvas):return
	var old:=Cooking.job(save_data)
	var c:=Cooking.action(save_data,token,kind,index)
	if c.is_empty():return
	if not _home_commit(c):
		_cooking_notice=_home_life_notice;_home_cooking_view();return
	var j:=Cooking.job(save_data)
	_cooking_canvas.feedback(kind);_cooking_canvas.setup(j)
	if int(j.step)!=int(old.step):_home_cooking_view()

func _home_cooking_next(token:int)->void:
	var j:=Cooking.job(save_data)
	if j.is_empty():return
	for i in int(Cooking.spec(j).cuts):
		if not j.cuts.has(i):_home_cooking_action(token,"cut",i);return

func _home_cooking_cancel(token:int)->void:
	if not _home_cooking_context():return
	if _home_commit(Cooking.cancel(save_data,token)):_home_life_notice="Cooking canceled. No food spent."
	_show_home_kitchen()

func _home_meal_input(id:String)->Dictionary:
	var candidate:=save_data.duplicate(true)
	if MealCatalog.benefit(id).kind=="heal" and interlude_engine!=null:
		var live:Dictionary=interlude_engine.snapshot()
		var love:Dictionary=candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
		var pov:=str(current_profile.get("pov",""))
		love.get_or_add("interludes",{})[current_interlude_id]=live.duplicate(true)
		var sheet:Dictionary=love.get_or_add("progression",{}).get(pov,{})
		sheet["hp"]=int(live.hp);sheet["max_hp"]=int(live.max_hp)
		love.progression[pov]=sheet
	return candidate

func _home_commit_meal(candidate:Dictionary,id:String)->bool:
	if candidate.is_empty():return false
	if MealCatalog.benefit(id).kind!="heal":return _home_commit(candidate)
	var routine:Dictionary=candidate.get("campaigns",{}).get("love_beyond",{}).get("interludes",{}).get(current_interlude_id,{})
	return _home_commit(candidate,routine)

func _home_cooking_serve(token:int)->void:
	if not _home_cooking_context():return
	var j:=Cooking.job(save_data)
	var c:=Cooking.serve(_home_meal_input(str(j.get("recipe",""))),token)
	if not c.is_empty() and _home_commit_meal(c,str(j.recipe)):
		_home_life_notice=Cooking.rating(j)+" meal! "+str(Cooking.quality(j))+"/100."
		last_activity_text=_home_life_notice;_show_home_kitchen()
	else:
		_cooking_notice="Not enough food, or save failed. Nothing was spent.";_home_cooking_view()

func _home_cook(id: String,expected_day: int)->void:
	if not _home_projects_available():return
	var candidate:=HomeLife.cook(_home_meal_input(id),id,expected_day)
	if candidate.is_empty():
		_home_life_notice="Meal unavailable today."
	elif _home_commit_meal(candidate,id):
		_home_life_notice="Meal prepared. "+MealCatalog.label(id)+("." if MealCatalog.benefit(id).kind=="heal" else " until dawn.")
		last_activity_text=_home_life_notice
	_show_home_kitchen()

func _show_home_moments()->void:
	if not _home_projects_available():return
	var panel:=_party_panel("HOME MOMENTS","Optional household scenes · no actions or food")
	_home_projects_background()
	var deck:=CampaignMenuDeck.new();deck.install(self,panel,true)
	var rows:=HomeLife.moments(save_data)
	if rows.is_empty():_front_label(panel,"Harvest crops, cook meals and improve the homestead to unlock moments.",16,UI_TEXT)
	for row: Dictionary in rows:
		var label:=str(row.title)+(" · Rewatch" if row.seen else " · New")
		_front_button(panel,label,_home_moment.bind(str(row.id)),44).name="HomeMoment_"+str(row.id)
	_front_button(panel,"Back to homestead",_homestead_return,44).name="HomeMomentsBack"

func _home_moment(id: String)->void:
	if not _home_projects_available():return
	for row:Dictionary in HomeLife.moments(save_data):
		if row.id!=id:continue
		var panel:=_party_panel(str(row.title),"A quiet moment at home")
		_home_projects_background()
		var deck:=CampaignMenuDeck.new();deck.install(self,panel,true)
		_front_label(panel,str(row.text),17,UI_TEXT).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_front_button(panel,"Continue",_home_moment_done.bind(id),44).name="HomeMomentDone"
		_front_button(panel,"Back",_show_home_moments,44)
		return

func _home_moment_done(id: String)->void:
	if not _home_projects_available():return
	if not HomeLife.moments(save_data).any(func(m):return m.id==id):return
	var r:=HomeLife.read(save_data)
	if not r.seen.has(id):
		r.seen.append(id)
		var candidate:=save_data.duplicate(true)
		HomeLife.put(candidate,r)
		_home_commit(candidate)
	_show_home_moments()

func _save_interlude() -> bool:
	# A character returning after a different routine advanced the shared dawn
	# refreshes only once. Legacy saves retain their current actions on first open.
	if _is_homestead_day() and _replay_part==0 and selected_campaign=="love_beyond" and interlude_engine!=null:
		var now:=HomeLife.day(save_data)
		var state:Dictionary=interlude_engine.state
		if int(state.get("home_dawn",now))<now:
			state.actions_left=int(current_profile.get("day_actions",3))
			state.complete=false
			state.hp=mini(int(state.max_hp),int(state.hp)+12)
		state["home_dawn"]=now
	return super._save_interlude()

func _ordinary_tomorrow() -> void:
	if not _is_homestead_day():
		super._ordinary_tomorrow()
		return
	if not _home_projects_available():return
	var candidate:=save_data.duplicate(true)
	var love:Dictionary=candidate.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
	var next:=HomeLife.day(candidate)+1
	love.get_or_add("adventures",{})["day"]=next
	var ledger:=HOUSEHOLD.read(candidate)
	HOUSEHOLD.next_day(ledger)
	HOUSEHOLD.write(candidate,ledger)
	var routine:Dictionary=interlude_engine.snapshot()
	routine["day"]=int(routine.get("day",1))+1
	routine["home_dawn"]=next
	routine["complete"]=false
	routine["actions_left"]=int(current_profile.get("day_actions",3))
	routine["hp"]=mini(int(routine.max_hp),int(routine.hp)+12)
	if _home_commit(candidate,routine):
		last_activity_text="Another ordinary morning dawns. "+str(HomeLife.garden(save_data).summary)+"."
	else:last_activity_text=_home_life_notice
	_draw_interlude()

# Cozy, optional workshop. No narrative, stat or combat rewards.
const Carpentry:=preload("res://scripts/core/carpentry.gd")
const CarpentrySurface:=preload("res://scripts/core/carpentry_canvas.gd")
const CARPENTRY_ART:="res://assets/love_beyond/carpentry/"
var _carpentry_canvas:Control
var _carpentry_notice:=""
var _carpentry_selected:=""
var _carpentry_page:=0
var _carpentry_return_to_figures:=false
var _carpentry_from_hub:=false

func _carpentry_can_work()->bool:
	return _home_projects_available() and current_profile.get("pov")=="haniel"

func _carpentry_scene(key:String,title:String,body:String,routes:Array,back:Callable,image:String="cave.webp",factory:Callable=Callable())->void:
	if not _home_projects_available():return
	_economy_load()
	var data:Dictionary={"mode":"quest","title":title,"wallet":economy_engine.wallet(),"notice":_carpentry_notice,
		"body":body,"town_art":_polish_texture(CARPENTRY_ART+image),"destinations":routes,"subtitle":"Optional cozy activity · no battle effects",
		"back_label":"Back","back":back}
	if factory.is_valid():data["preview_factory"]=factory;data["workshop"]=true;data["workshop_actor"]="res://assets/love_beyond/dialogue_portraits/haniel/neutral.webp"
	_render_market_view("carpentry_"+key,"forest_camp",data)
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _carpentry_menu()->void:
	if not _home_projects_available():return
	var r:=Carpentry.read(save_data)
	var timber:=int(HomeProjects.status(save_data).timber)
	var routes:Array=[]
	if _carpentry_can_work():
		if r.active.is_empty():
			routes.append(_bounty_route("Build furniture","CarpentryRecipes",_carpentry_recipes.bind(0)))
			routes.append(_bounty_route("Practice on scrap · Free","CarpentryPractice",_carpentry_start.bind("practice")))
		else:
			routes.append(_bounty_route("Resume "+str(Carpentry.RECIPES[r.active.id].name),"CarpentryResume",_carpentry_work))
	else:
		routes.append(_bounty_route("Switch to Haniel to build","CarpentrySwitch",_carpentry_switch))
	routes.append(_bounty_route("Decorate the cave","CarpentryDecorate",_carpentry_open_room))
	routes.append(_bounty_route("Figurine station","CarpentrySculpt",_figure_station))
	_carpentry_scene("menu","CARPENTRY & DECOR",
		"%d prepared timber · %d/6 furniture pieces\nHaniel prepares timber during Woodwork. Build something for home, or simply practice on scrap. No timer." % [timber,r.owned.size()],routes,_homestead_return)

func _carpentry_switch()->void:
	if not _home_projects_available():return
	_enter_homestead("haniel")
	_carpentry_menu()

func _carpentry_recipes(page:int)->void:
	if not _carpentry_can_work():return
	_carpentry_page=clampi(page,0,1)
	var keys:=Carpentry.RECIPES.keys()
	var routes:Array=[]
	for i in range(_carpentry_page*3,_carpentry_page*3+3):
		var id:=str(keys[i]);var recipe:Dictionary=Carpentry.RECIPES[id]
		var owned:bool=Carpentry.read(save_data).owned.has(id)
		var label:="%s · %s" % [str(recipe.name)+(" (6 spots)" if id=="bookshelf" else ""),"Built" if owned else ("%d timber" % recipe.cost)]
		routes.append(_bounty_route(label,"CarpentryBuild_"+id,_carpentry_start.bind(id),not Carpentry.can_start(save_data,id)))
	routes.append(_bounty_route("Next recipes" if _carpentry_page==0 else "Previous recipes","CarpentryRecipePage",_carpentry_recipes.bind(1-_carpentry_page)))
	_carpentry_scene("recipes","FURNITURE BLUEPRINTS","Prepared timber: %d. Materials are reserved once. Reclaim them by canceling an unfinished piece." % HomeProjects.status(save_data).timber,routes,_carpentry_menu,"planks.png")

func _carpentry_start(id:String)->void:
	if not _carpentry_can_work():return
	var c:=Carpentry.begin(save_data,id)
	if c.is_empty():
		_carpentry_notice="Already built, another project is open, or not enough timber."
		_carpentry_menu()
	elif _home_commit(c):
		_carpentry_notice=""
		_carpentry_work()
	else:
		_carpentry_notice=_home_life_notice
		_carpentry_menu()

func _carpentry_work_factory()->Control:
	var canvas:=CarpentrySurface.new()
	canvas.name="CarpentryCanvas"
	canvas.work(Carpentry.read(save_data).active)
	canvas.spot_hit.connect(_carpentry_mark)
	_carpentry_canvas=canvas
	return canvas

func _carpentry_work()->void:
	if not _carpentry_can_work():return
	var j:Dictionary=Carpentry.read(save_data).active
	if j.is_empty():
		_carpentry_menu();return
	var step:=int(j.step)
	var token:=int(j.token)
	var routes:Array=[]
	if step==4 and j.hits.is_empty():
		for finish:String in Carpentry.FINISHES:
			routes.append(_bounty_route(str(Carpentry.FINISHES[finish]),"CarpentryFinish_"+finish,_carpentry_finish.bind(token,finish),j.finish==finish))
	if step<4 or not str(j.finish).is_empty():
		routes.append(_bounty_route("Next mark","CarpentryNextMark",_carpentry_next.bind(token,step)))
	routes.append(_bounty_route("Cancel & refund","CarpentryCancel",_carpentry_cancel.bind(token)))
	var body:="%s · Step %d/5\n%s" % [Carpentry.RECIPES[j.id].name,step+1,Carpentry.INSTRUCTIONS[step]]
	if step==4 and str(j.finish).is_empty():body+=" Choose a finish first."
	_carpentry_scene("work","WORKBENCH · "+str(Carpentry.STEP_NAMES[step]),body,routes,_carpentry_menu,"planks.png",_carpentry_work_factory)

func _carpentry_finish(token:int,id:String)->void:
	if not _carpentry_can_work():return
	if _home_commit(Carpentry.finish_choice(save_data,token,id)):
		_carpentry_notice=""
	else:_carpentry_notice=_home_life_notice
	_carpentry_work()

func _carpentry_mark(token:int,step:int,index:int)->void:
	if not _carpentry_can_work() or not is_instance_valid(_carpentry_canvas) or not _carpentry_canvas.is_visible_in_tree() or _market_view_key!="carpentry_work":return
	var c:=Carpentry.mark(save_data,token,step,index)
	if c.is_empty():return
	if not _home_commit(c):
		_carpentry_notice=_home_life_notice
		_carpentry_work()
		return
	var r:=Carpentry.read(save_data)
	_carpentry_canvas.feedback(index,step)
	_carpentry_canvas.work(r.active)
	if r.active.is_empty():
		_carpentry_notice="Practice complete!" if r.last_completed=="practice" else str(Carpentry.RECIPES[r.last_completed].name)+" finished! Ready to place."
		_carpentry_menu()
	elif int(r.active.step)!=step:
		_carpentry_notice=""
		_carpentry_work()
	else:
		_carpentry_notice=""

func _carpentry_next(token:int,step:int)->void:
	var j:Dictionary=Carpentry.read(save_data).active
	if j.get("token",-1)!=token or j.get("step",-1)!=step:return
	for i in range(Carpentry.points(step).size()):
		if not j.hits.has(i):
			_carpentry_mark(token,step,i)
			return

func _carpentry_cancel(token:int)->void:
	if not _carpentry_can_work():return
	var c:=Carpentry.cancel(save_data,token)
	if not c.is_empty() and _home_commit(c):
		_carpentry_notice="Work canceled. Reserved timber returned."
	else:_carpentry_notice=_home_life_notice
	_carpentry_menu()

func _carpentry_room_factory()->Control:
	var canvas:=CarpentrySurface.new()
	canvas.name="CaveDecorCanvas"
	var figures:Dictionary={}
	for slot in Figurines.read(save_data).displayed:
		var item:=Figurines.find(save_data,int(Figurines.read(save_data).displayed[slot]))
		if not item.is_empty():figures[slot]=item
	canvas.room(Carpentry.read(save_data),_carpentry_selected,_completed_story_part()>=14,figures)
	canvas.slot_hit.connect(_carpentry_place)
	_carpentry_canvas=canvas
	return canvas

func _carpentry_open_room()->void:
	_carpentry_from_hub=false
	_carpentry_return_to_figures=false
	_carpentry_decorate()

func _figure_view_cave()->void:
	_carpentry_from_hub=false
	_carpentry_return_to_figures=true
	_carpentry_decorate()

func _carpentry_decorate()->void:
	if not _home_projects_available():return
	var r:=Carpentry.read(save_data)
	var owned:Array=r.owned.keys()
	owned.sort()
	if not owned.has(_carpentry_selected):_carpentry_selected=""
	var routes:Array=[]
	if not owned.is_empty():
		routes.append(_bounty_route("Previous furniture","DecorPrev",_carpentry_cycle.bind(-1)))
		routes.append(_bounty_route("Next furniture","DecorNext",_carpentry_cycle.bind(1)))
		routes.append(_bounty_route("Store / clear a spot","DecorStore",_carpentry_store))
		# Four named choices also allow keyboard or screen reader placement.
		for slot:String in Carpentry.SLOTS:
			routes.append(_bounty_route(str(Carpentry.SLOTS[slot]),"DecorSlot_"+slot,_carpentry_place.bind(slot)))
	var words:="Nothing built yet. Visit Haniel's workbench." if owned.is_empty() else ("Store mode: tap a spot to remove its furniture." if _carpentry_selected.is_empty() else "Selected: %s · %s. Tap a spot to place or move it." % [Carpentry.RECIPES[_carpentry_selected].name,Carpentry.FINISHES[r.owned[_carpentry_selected]]])
	_carpentry_scene("decor","DECORATE THE CAVE",words,routes,_homestead_return if _carpentry_from_hub or _home_test_active else (_figure_station if _carpentry_return_to_figures else _carpentry_menu),"cave.webp",_carpentry_room_factory)

func _carpentry_cycle(delta:int)->void:
	if not _home_projects_available():return
	var ids:Array=Carpentry.read(save_data).owned.keys()
	ids.sort()
	if ids.is_empty():return
	var index:=ids.find(_carpentry_selected)
	_carpentry_selected=str(ids[posmod(index+delta if index>=0 else (0 if delta>0 else ids.size()-1),ids.size())])
	_carpentry_decorate()

func _carpentry_store()->void:
	_carpentry_selected=""
	_carpentry_decorate()

func _carpentry_place(slot:String)->void:
	if not _home_projects_available() or _market_view_key!="carpentry_decor":return
	var c:=Carpentry.place(save_data,_carpentry_selected,slot)
	if not c.is_empty() and _home_commit(c):
		_carpentry_notice="Furniture stored." if _carpentry_selected.is_empty() else "Placed in "+str(Carpentry.SLOTS[slot]).to_lower()+"."
	else:_carpentry_notice=_home_life_notice
	_carpentry_decorate()

# Cosmetic sculpture studio: 60 attachable patterns, collectible discoveries
# and a shared display collection. No canonical or combat effects.
const Figurines:=preload("res://scripts/core/figurines.gd")
const FigurineSurface:=preload("res://scripts/core/figurine_canvas.gd")
var _figure_canvas:Control
var _figure_notice:=""
var _figure_preview:Dictionary={}
var _figure_preview_title:=""
var _figure_name_text:=""
var _figure_name_token:=-1
var _figure_collection_page:=0
const VolumeScene:=preload("res://sculpt_lab/lab.tscn")
var _volume_layer:CanvasLayer
var _volume_lab:Control
var _volume_frame:Control
var _volume_pause_visible:=false
const FigureArt:=preload("res://scripts/core/figurine_art.gd")

func _figure_context()->bool:
	return _home_projects_available()

func _figure_scene(key:String,title:String,body:String,routes:Array,back:Callable,factory:Callable=Callable())->void:
	if not _figure_context():return
	_economy_load()
	var data:Dictionary={"mode":"quest","title":title,"wallet":economy_engine.wallet(),"notice":_figure_notice,
		"body":body,"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,
		"subtitle":"Optional collectible craft · no battle effects","back_label":"Back","back":back}
	if factory.is_valid():data["preview_factory"]=factory;data["workshop"]=true;data["workshop_actor"]="res://assets/love_beyond/dialogue_portraits/haniel/neutral.webp"
	_render_market_view("figurine_"+key,"forest_camp",data)
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _figure_station()->void:
	if not _figure_context():return
	var r:=Figurines.read(save_data)
	var routes:Array=[]
	var body:=""
	if not r.built:
		body="Build a small sculpting bench after Tidy Workshop. Cost: 2 prepared timber + 8 gold. Unlock animal patterns through adventures and home projects."
		routes.append(_bounty_route("Build sculpting station","FigureBuildStation",_figure_build,not Figurines.can_build(save_data)))
	else:
		body="%d/60 patterns discovered · %d sculptures collected. Design hybrids from separate animal parts. Previewing is free." % [Figurines.unlocked_count(save_data),r.collection.size()]
		routes.append(_bounty_route("Design a figurine" if r.active.is_empty() else "Resume sculpture","FigureDesign",_figure_design if r.active.is_empty() else _figure_work))
		routes.append(_bounty_route("3D sculpting workshop","FigureVolume",_figure_volume_open,not r.active.is_empty()))
		routes.append(_bounty_route("Figurine inventory","FigureCollection",_figure_gallery.bind(0),r.collection.is_empty()))
		routes.append(_bounty_route("View cave display","FigureViewDecor",_figure_view_cave))
	_figure_scene("station","FIGURINE STATION",body,routes,_homestead_return)

func _figure_volume_open()->void:
	if not _figure_context() or is_instance_valid(_volume_layer):return
	var r:=Figurines.read(save_data)
	if not r.built or not r.active.is_empty():return
	_volume_layer=CanvasLayer.new();_volume_layer.layer=150;add_child(_volume_layer)
	_volume_pause_visible=_pause_overlay.trigger.visible if is_instance_valid(_pause_overlay) else false
	if is_instance_valid(_pause_overlay):_pause_overlay.trigger.hide()
	_volume_frame=Control.new();_volume_frame.name="VolumeWorkshopFrame";_volume_layer.add_child(_volume_frame)
	_volume_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_volume_frame.resized.connect(_figure_volume_fit)
	var shade:=ColorRect.new();shade.color=Color("#111622");shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_volume_frame.add_child(shade)
	_volume_lab=VolumeScene.instantiate()
	_volume_lab.in_game=true
	_volume_lab.practice_fixture=_home_test_active
	_volume_lab.model=0
	_volume_lab.initial_snapshot=r.get("volume_draft",{}).duplicate(true)
	var available:Array[bool]=[]
	for id:String in ["wood","stone","metal"]:available.append(Figurines.material_unlocked(save_data,id))
	_volume_lab.allowed_materials=available
	var unlocked:Array=[]
	for category in 5:
		var row:Array[bool]=[]
		for i in [20,18,8,6,8][category]:row.append(Figurines.volume_allowed(save_data,category,i))
		unlocked.append(row)
	_volume_lab.allowed_parts=unlocked
	_volume_lab.save_requested.connect(_figure_volume_save)
	_volume_lab.exit_requested.connect(_figure_volume_exit)
	_volume_lab.checkpoint_requested.connect(_figure_volume_checkpoint)
	_volume_frame.add_child(_volume_lab)
	_volume_lab.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_figure_volume_fit()

func _figure_volume_fit()->void:
	if not is_instance_valid(_volume_frame) or not is_instance_valid(_volume_lab):return
	var bounds:=_volume_frame.size
	var design_size:=Vector2(720,1280) if bounds.y>bounds.x else Vector2(1280,720)
	var factor:=minf(bounds.x/design_size.x,bounds.y/design_size.y)
	if factor<=0.0:return
	_volume_lab.size=design_size;_volume_lab.scale=Vector2.ONE*factor
	_volume_lab.position=(bounds-_volume_lab.size*factor)*.5

func _figure_volume_checkpoint(snapshot:Dictionary)->void:
	if not _figure_context() or not is_instance_valid(_volume_lab):return
	var candidate:=save_data.duplicate(true);var r:=Figurines.read(candidate)
	if r.get("volume_draft",{})==snapshot:return
	r["volume_draft"]=snapshot;Figurines.put(candidate,r)
	if not _home_commit(candidate):
		_volume_lab.saved_message="Could not save this stroke. Your live carving is still here."
		_volume_lab._update_labels()

func _figure_volume_exit(snapshot:Dictionary)->void:
	if not _figure_context() or not is_instance_valid(_volume_lab):return
	var candidate:=save_data.duplicate(true);var r:=Figurines.read(candidate)
	r["volume_draft"]=snapshot;Figurines.put(candidate,r)
	if not _home_commit(candidate):
		_volume_lab.report_save("Could not save. Try again before leaving.",false);return
	_volume_layer.queue_free();_volume_layer=null;_volume_lab=null;_volume_frame=null
	if is_instance_valid(_pause_overlay):_pause_overlay.trigger.visible=_volume_pause_visible
	if _home_test_active:_home_test_exit()
	else:_figure_station()

func _figure_volume_save(payload:Dictionary)->void:
	if not _figure_context() or not is_instance_valid(_volume_lab):return
	var candidate:=Figurines.complete_volume(save_data,str(payload.name),str(payload.material),payload.parts,int(payload.quality),str(payload.sprite_png),int(payload.preset))
	if not candidate.is_empty() and _home_commit(candidate):
		_volume_lab.report_save(("Test inventory only. Value: " if _home_test_active else "Saved to figurine inventory. Value: ")+str(Figurines.price(Figurines.read(save_data).collection.back()))+" gold.",true)
	else:_volume_lab.report_save("Not enough material, or save failed. No material was charged; your sculpture is still here.",false)

func _figure_build()->void:
	if not _figure_context():return
	var c:=Figurines.build(save_data)
	if c.is_empty():_figure_notice="Requires Tidy Workshop, 2 timber and 8 gold."
	elif _home_commit(c):_figure_notice="Sculpting station built!"
	else:_figure_notice=_home_life_notice
	_figure_station()

func _figure_preview_factory()->Control:
	var canvas:=FigurineSurface.new()
	canvas.name="FigurinePreview"
	canvas.preview(_figure_preview,_figure_preview_title)
	_figure_canvas=canvas
	return canvas

func _figure_display_name(id:String)->String:
	return "None" if id.is_empty() else str(Figurines.catalog().get(id,{}).get("name",id))

func _figure_design()->void:
	if not _figure_context():return
	var r:=Figurines.read(save_data)
	if not r.built:_figure_station();return
	if not r.active.is_empty():_figure_work();return
	_figure_preview=r.draft.duplicate(true)
	_figure_preview_title=str(Figurines.MATERIALS[r.draft.material].name)
	var routes:Array=[]
	for slot:String in Figurines.SLOTS:
		var label:="%s: %s · %d/12" % [slot.capitalize(),_figure_display_name(str(r.draft[slot])),Figurines.unlocked_count(save_data,slot)]
		routes.append(_bounty_route(label,"FigureSlot_"+slot,_figure_parts.bind(slot,0)))
	routes.append(_bounty_route("Material · "+str(Figurines.MATERIALS[r.draft.material].name),"FigureMaterials",_figure_materials))
	routes.append(_bounty_route("Surprise me!","FigureRandom",_figure_random))
	var spec:Dictionary=Figurines.MATERIALS[r.draft.material]
	routes.append(_bounty_route("Carve · %d %s" % [spec.cost,spec.currency],"FigureStart",_figure_start,not Figurines.can_begin(save_data)))
	_figure_scene("design","DESIGN FIGURINE","Combine any unlocked parts. %d/60 patterns discovered. No cost until you begin carving." % Figurines.unlocked_count(save_data),routes,_figure_station,_figure_preview_factory)

func _figure_parts(slot:String,page:int)->void:
	if not _figure_context() or not Figurines.SLOTS.has(slot):return
	var r:=Figurines.read(save_data)
	if not r.built or not r.active.is_empty():return
	var choices:=Figurines.parts(slot)
	page=clampi(page,0,ceili(choices.size()/4.0)-1)
	var routes:Array=[]
	for p:Dictionary in choices.slice(page*4,mini(page*4+4,choices.size())):
		var available:=Figurines.unlocked(save_data,p.id)
		var text:=str(p.name)+(" ✓" if r.draft[slot]==p.id else "") if available else "Locked · "+str(p.hint)
		routes.append(_bounty_route(text,"FigurePart_"+str(p.id),_figure_choose.bind(slot,str(p.id),page),not available))
	if Figurines.OPTIONAL.has(slot):
		routes.append(_bounty_route("None","FigurePart_none",_figure_choose.bind(slot,"",page),str(r.draft[slot]).is_empty()))
	routes.append(_bounty_route("Previous","FigurePartsPrev",_figure_parts.bind(slot,page-1),page<=0))
	routes.append(_bounty_route("Next","FigurePartsNext",_figure_parts.bind(slot,page+1),page*4+4>=choices.size()))
	_figure_preview=r.draft.duplicate(true);_figure_preview_title="Selected: "+_figure_display_name(str(r.draft[slot]))
	_figure_scene("parts_"+slot,slot.to_upper()+" PATTERNS","%d/12 discovered · Page %d/3. Locked patterns show how to find them." % [Figurines.unlocked_count(save_data,slot),page+1],routes,_figure_design,_figure_preview_factory)

func _figure_choose(slot:String,id:String,page:int)->void:
	if not _figure_context():return
	var c:=Figurines.choose(save_data,slot,id)
	if not c.is_empty() and _home_commit(c):_figure_notice=""
	else:_figure_notice="Could not select that pattern."
	_figure_parts(slot,page)

func _figure_materials()->void:
	if not _figure_context():return
	var r:=Figurines.read(save_data)
	var routes:Array=[]
	for id:String in Figurines.MATERIALS:
		var m:Dictionary=Figurines.MATERIALS[id]
		var available:=Figurines.material_unlocked(save_data,id)
		var label:="%s · %d %s" % [m.name,m.cost,m.currency] if available else "%s · Home project %d" % [m.name,m.stage]
		routes.append(_bounty_route(label,"FigureMaterial_"+id,_figure_material.bind(id),not available or id==r.draft.material))
	_figure_preview=r.draft.duplicate(true);_figure_preview_title=str(Figurines.MATERIALS[r.draft.material].name)
	_figure_scene("materials","CHOOSE MATERIAL","Wood uses prepared timber; stone and metal use gold. Material changes appearance only.",routes,_figure_design,_figure_preview_factory)

func _figure_material(id:String)->void:
	if not _figure_context():return
	var c:=Figurines.choose(save_data,"material",id)
	if not c.is_empty() and _home_commit(c):_figure_notice=""
	else:_figure_notice="Material unavailable."
	_figure_materials()

func _figure_random()->void:
	if not _figure_context():return
	var c:=Figurines.randomize_draft(save_data)
	if not c.is_empty() and _home_commit(c):_figure_notice="A peculiar new combination!"
	_figure_design()

func _figure_start()->void:
	if not _figure_context():return
	var c:=Figurines.begin(save_data)
	if c.is_empty():_figure_notice="Not enough materials, or a sculpture is already underway."
	elif _home_commit(c):
		_figure_notice="";_figure_work();return
	else:_figure_notice=_home_life_notice
	_figure_design()

func _figure_work_factory()->Control:
	var canvas:=FigurineSurface.new()
	canvas.name="FigurineWorkSurface"
	canvas.sculpture(Figurines.read(save_data).active)
	canvas.sculpt_hit.connect(_figure_cells)
	_figure_canvas=canvas
	return canvas

func _figure_work()->void:
	if not _figure_context():return
	var j:Dictionary=Figurines.read(save_data).active
	if j.is_empty():_figure_station();return
	var step:=int(j.stage)
	if step==3:_figure_name();return
	var instructions:String=["Chisel away the block outside the golden outline. The intended shape is protected.","Drag the rasp over the carved surface to smooth away the rough patches.","Brush the polishing cloth across all remaining dull areas."][step]
	var routes:Array=[_bounty_route("Tool pass","FigureNextMark",_figure_next.bind(int(j.token),step)),
		_bounty_route("Cancel & refund","FigureCancel",_figure_cancel.bind(int(j.token)))]
	_figure_scene("work","SCULPT · "+str(Figurines.STAGE_NAMES[step]),"%s · Step %d/3. Drag or tap. No timer." % [instructions,step+1],routes,_figure_station,_figure_work_factory)

func _figure_cells(token:int,step:int,indices:Array)->void:
	if not _figure_context() or _market_view_key!="figurine_work" or not is_instance_valid(_figure_canvas) or not _figure_canvas.is_visible_in_tree():return
	var c:=Figurines.sculpt_cells(save_data,token,step,indices)
	if not c.is_empty():_figure_accept_tool(c,step,int(indices.back()))

func _figure_accept_tool(candidate:Dictionary,step:int,last:int)->void:
	if not _home_commit(candidate):
		_figure_notice=_home_life_notice;_figure_work();return
	var j:Dictionary=Figurines.read(save_data).active
	_figure_canvas.feedback(last,[1,3,4][step])
	_figure_canvas.sculpture(j)
	_figure_notice=""
	if int(j.stage)!=step:_figure_work()

func _figure_next(token:int,step:int)->void:
	if not _figure_context() or _market_view_key!="figurine_work" or not is_instance_valid(_figure_canvas) or not _figure_canvas.is_visible_in_tree():return
	var j:Dictionary=Figurines.read(save_data).active
	if int(j.get("token",-1))!=token or int(j.get("stage",-1))!=step:return
	for i in range(Figurines.points(step).size()):
		var c:=Figurines.sculpt(save_data,token,step,i)
		if not c.is_empty():
			var remaining:Array=_figure_canvas.allowed_cells()
			var last:=int(remaining[mini(remaining.size()-1,i*remaining.size()/Figurines.points(step).size())]) if not remaining.is_empty() else 0
			_figure_accept_tool(c,step,last)
			return

func _figure_cancel(token:int)->void:
	if not _figure_context():return
	var c:=Figurines.cancel(save_data,token)
	if not c.is_empty() and _home_commit(c):_figure_notice="Reserved material returned."
	else:_figure_notice=_home_life_notice
	_figure_station()

func _figure_name_factory()->Control:
	var wrapper:=VBoxContainer.new()
	wrapper.name="FigureNamePanel"
	var canvas:=FigurineSurface.new()
	canvas.name="FigurineFinalPreview"
	canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL
	canvas.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	canvas.preview(_figure_preview,"Finished!")
	wrapper.add_child(canvas)
	var edit:=LineEdit.new()
	edit.name="FigurineNameInput"
	edit.max_length=30
	edit.text=_figure_name_text
	edit.placeholder_text="Name your figurine"
	edit.custom_minimum_size.y=44
	edit.text_changed.connect(func(t:String):_figure_name_text=t)
	wrapper.add_child(edit)
	return wrapper

func _figure_name()->void:
	if not _figure_context():return
	var j:Dictionary=Figurines.read(save_data).active
	if int(j.get("stage",-1))!=3:return
	if _figure_name_token!=int(j.token):
		_figure_name_token=int(j.token)
		_figure_name_text="Figurine %d" % int(j.token)
	_figure_preview=j.design.duplicate(true)
	_figure_scene("name","NAME YOUR CREATION","Your sculpture is finished. Name it and add it to the household collection.",
		[_bounty_route("Save figurine","FigureComplete",_figure_complete.bind(int(j.token))),_bounty_route("Cancel & reclaim","FigureNameCancel",_figure_cancel.bind(int(j.token)))],_figure_station,_figure_name_factory)

func _figure_complete(token:int)->void:
	if not _figure_context():return
	var c:=Figurines.complete(save_data,token,_figure_name_text)
	if not c.is_empty() and _home_commit(c):
		_figure_notice="New figurine added to your collection!"
		_figure_name_token=-1
		_figure_gallery(Figurines.read(save_data).collection.size()-1)
	else:
		_figure_notice=_home_life_notice;_figure_name()

func _figure_gallery(page:int)->void:
	if not _figure_context():return
	var r:=Figurines.read(save_data)
	if r.collection.is_empty():_figure_station();return
	_figure_collection_page=posmod(page,r.collection.size())
	var f:Dictionary=r.collection[_figure_collection_page]
	_figure_preview=f.design.duplicate(true);_figure_preview_title=str(f.name)
	var details:Array[String]=[]
	if f.design.has("volume_parts"):
		details.append("3D carving")
	else:
		for slot:String in Figurines.SLOTS:details.append(_figure_display_name(str(f.design.get(slot,""))))
	var rating:=Figurines.grade(int(f.quality))+" · "+str(f.quality)+"/100" if f.has("quality") else "Ungraded"
	rating+=" · "+str(Figurines.price(f))+" G sale value"
	if not Figurines.displayed_location(save_data,int(f.id)).is_empty():rating+=" · On display (protected)"
	var routes:Array=[
		_bounty_route("Previous","FigureGalleryPrev",_figure_gallery.bind(_figure_collection_page-1),r.collection.size()<=1),
		_bounty_route("Next","FigureGalleryNext",_figure_gallery.bind(_figure_collection_page+1),r.collection.size()<=1),
		_bounty_route("Display this figurine","FigureDisplay",_figure_display_menu.bind(int(f.id)))]
	_figure_scene("gallery","FIGURINE COLLECTION","%s · %d/%d\n%s · %s\n%s" % [f.name,_figure_collection_page+1,r.collection.size(),Figurines.MATERIALS[f.design.material].name,", ".join(details),rating],routes,_figure_station,_figure_preview_factory)

func _figure_display_menu(id:int)->void:
	if not _figure_context():return
	var f:=Figurines.find(save_data,id)
	if f.is_empty():_figure_station();return
	var r:=Figurines.read(save_data)
	_figure_preview=f.design.duplicate(true);_figure_preview_title=str(f.name)
	var routes:Array=[]
	for slot:String in Figurines.DISPLAY:
		if slot=="bookshelf":
			routes.append(_bounty_route("Bookshelf · six spaces","FigureDisplay_bookshelf",_figure_shelf.bind(id),not Figurines.can_display(save_data,slot)))
			continue
		var enabled:=Figurines.can_display(save_data,slot)
		var placed:=int(r.displayed.get(slot,-1))==id
		var label:=str(Figurines.DISPLAY[slot])+(" · Remove" if placed else (" · Place" if enabled else " · Build furniture first"))
		routes.append(_bounty_route(label,"FigureDisplay_"+slot,_figure_place.bind(slot,-1 if placed else id),not enabled))
	routes.append(_bounty_route("See decorated cave","FigureDecorCheck",_figure_view_cave))
	_figure_scene("display","DISPLAY FIGURINE","Place it in a niche or on built furniture. Moving or replacing a figurine always keeps it in your collection.",routes,_figure_gallery.bind(_figure_collection_page),_figure_preview_factory)

func _figure_shelf_factory()->Control:
	var shelf:=preload("res://scripts/core/figurine_shelf_canvas.gd").new()
	shelf.name="FigurineShelfPreview"
	var figures:Dictionary={}
	var r:=Figurines.read(save_data)
	for slot:String in Figurines.SHELF_SLOTS:
		if r.displayed.has(slot):
			figures[slot]=Figurines.find(save_data,int(r.displayed[slot]))
	var selected:=int(r.collection[clampi(_figure_collection_page,0,r.collection.size()-1)].id) if not r.collection.is_empty() else -1
	shelf.setup(figures,selected)
	return shelf

func _figure_shelf(id:int)->void:
	if not _figure_context():return
	var f:=Figurines.find(save_data,id)
	if f.is_empty():_figure_station();return
	var r:=Figurines.read(save_data);var routes:Array=[]
	for i in Figurines.SHELF_SLOTS.size():
		var slot:String=Figurines.SHELF_SLOTS[i]
		var placed:=int(r.displayed.get(slot,-1))==id
		var other:=Figurines.find(save_data,int(r.displayed.get(slot,-1)))
		var label:="Shelf %d · %s" % [i+1,"Remove" if placed else "Place" if other.is_empty() else "Replace "+str(other.name)]
		routes.append(_bounty_route(label,"FigureShelf_"+str(i+1),_figure_shelf_place.bind(slot,-1 if placed else id,id),not Figurines.can_display(save_data,slot)))
	_figure_scene("shelf","BOOKSHELF DISPLAY","Six spots for your favourite carvings. Replacing or removing returns the piece to your figurine inventory.",routes,_figure_display_menu.bind(id),_figure_shelf_factory)

func _figure_shelf_place(slot:String,id:int,view_id:int)->void:
	if not _figure_context():return
	if _home_commit(Figurines.display(save_data,slot,id)):_figure_notice="Bookshelf updated."
	else:_figure_notice=_home_life_notice
	_figure_shelf(view_id)

func _figure_place(slot:String,id:int)->void:
	if not _figure_context():return
	var c:=Figurines.display(save_data,slot,id)
	if not c.is_empty() and _home_commit(c):_figure_notice="Display updated."
	else:_figure_notice=_home_life_notice
	var r:=Figurines.read(save_data)
	if not r.collection.is_empty():
		var index:=clampi(_figure_collection_page,0,r.collection.size()-1)
		_figure_display_menu(int(r.collection[index].id))

# Tropical garden and Joren's town supply shop. Ordinary gardening still
# produces shared survival food, while this optional garden supplies recipes.
const IngredientGarden:=preload("res://scripts/core/ingredient_garden.gd")
const GardenSurface:=preload("res://scripts/core/ingredient_garden_canvas.gd")
var _garden_canvas:Control
var _garden_notice:=""
var _garden_active_slot:=""
var _garden_seed_id:=""
var _garden_tool_id:=""
var _garden_view_mode:="overview"

func _garden_shop()->void:
	if _replay_part!=0 or selected_campaign!="love_beyond" or not IngredientGarden.shop_open(save_data):return
	_economy_load()
	var rows:Array[Dictionary]=[]
	for id:String in IngredientGarden.CROPS:
		var crop:Dictionary=IngredientGarden.CROPS[id]
		var available:=IngredientGarden.unlocked(save_data,id)
		var tree:bool=crop.kind=="tree"
		var description:="Grow "+str(crop.name)+". Takes "+str(crop.days)+" watered dawns." if available else "Locked until homestead project "+str(crop.stage)+"."
		if tree and available:description+=" Regrows every "+str(crop.regrow)+" watered dawns."
		rows.append({"id":id,"name":str(crop.name)+(" sapling" if tree else " seeds"),"group":"Saplings" if tree else "Seeds","price":crop.cost,
			"owned":IngredientGarden.owned(save_data,id),"description":description,"effects":"Harvest "+str(crop["yield"])+" ingredients","disabled":not IngredientGarden.can_buy(save_data,id),"icon":preload("res://scripts/core/minigame_art.gd").ingredient(id)})
	for id:String in IngredientGarden.SUPPLIES:
		rows.append({"id":id,"name":IngredientGarden.SUPPLIES[id].name,"group":"Supplies","price":IngredientGarden.price(id),"owned":IngredientGarden.owned(save_data,id),
			"description":"Add one extra ingredient to a crop’s next harvest." if id=="compost" else "Water all growing beds and trees at once. Permanent tool upgrade.",
			"effects":"Once per harvest" if id=="compost" else "Reusable","disabled":not IngredientGarden.can_buy(save_data,id),"icon":preload("res://scripts/core/minigame_art.gd").ingredient(id)})
	_render_market_view("garden_shop","cliffside_general_store",{"mode":"buy","title":"Joren’s Garden Shop","subtitle":"Seeds · saplings · garden supplies","tagline":"Joren: Yes, you have to water them.",
		"notice":market_message,"wallet":economy_engine.wallet(),"items":rows,"portrait":load("res://assets/love_beyond/dialogue_portraits/joren/smile.webp"),"back":_market_menu,"commit":_garden_buy})

func _garden_buy(id:String)->void:
	if _replay_part!=0 or selected_campaign!="love_beyond" or _market_view_key!="garden_shop":return
	var c:=IngredientGarden.buy(save_data,id)
	if not c.is_empty() and (party_disable_disk_writes or _write_campaign_save(c)):
		save_data=c;market_message="Joren: There you go. Don't forget to water it."
	else:market_message="Purchase unavailable. No gold spent."
	_garden_shop()

func _garden_context()->bool:
	return _home_projects_available() and current_profile.get("pov")=="asmodeus"

func _garden_switch()->void:
	if not _home_projects_available():return
	_enter_homestead("asmodeus");_garden_overview()

func _garden_factory()->Control:
	var canvas:=GardenSurface.new();canvas.name="IngredientGardenCanvas"
	canvas.setup(save_data,_garden_view_mode,_garden_active_slot,_garden_seed_id,_garden_tool_id)
	canvas.plot_selected.connect(_garden_plot.bind("", ""))
	canvas.garden_action.connect(_garden_action)
	_garden_canvas=canvas
	return canvas

func _garden_scene(key:String,title:String,body:String,routes:Array,back:Callable)->void:
	if not _home_projects_available():return
	_economy_load()
	_render_market_view(key,"forest_camp",{"mode":"quest","title":title,"wallet":economy_engine.wallet(),"notice":_garden_notice,
		"body":body,"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,"subtitle":"Optional ingredients · no daily action · no crop spoilage",
		"back_label":"Back","back":back,"preview_factory":_garden_factory,"workshop":true,"workshop_actor":"res://assets/love_beyond/dialogue_portraits/asmodeus/neutral.webp"})
	_home_projects_background()

func _garden_overview()->void:
	if not _home_projects_available():return
	_garden_view_mode="overview";_garden_active_slot="";_garden_seed_id="";_garden_tool_id=""
	var routes:Array=[]
	if not _garden_context():
		routes.append(_bounty_route("Switch to Asmodeus","GardenSwitch",_garden_switch))
	else:
		for slot:String in IngredientGarden.slots(save_data):
			routes.append(_bounty_route(IngredientGarden.slot_name(slot),"GardenPlot_"+slot,_garden_plot.bind(slot,"","")))
		var r:=IngredientGarden.read(save_data)
		if r.copper_can:routes.append(_bounty_route("Water all · copper can","GardenWaterAll",_garden_water_all))
	routes.append(_bounty_route("Ingredient basket","GardenPantry",_garden_pantry))
	routes.append(_bounty_route("Go to town","GardenTown",_open_market.bind("daily")))
	_garden_scene("ingredient_garden","ASMODEUS’S GARDEN","Choose a bed or orchard plot. Water once per day to grow it through the next dawn. Skipped days pause growth; plants never wither. The normal garden still supplies ordinary food.",routes,_homestead_return)

func _garden_pantry()->void:
	if not _home_projects_available():return
	_garden_view_mode="pantry";_garden_active_slot="";_garden_seed_id="";_garden_tool_id=""
	var r:=IngredientGarden.read(save_data)
	_garden_scene("ingredient_pantry","INGREDIENT BASKET","%d/%d ingredients discovered. Keep harvested ingredients for future recipes. Ordinary shared food remains separate." % [r.discovered.size(),IngredientGarden.CROPS.size()],[],_garden_overview)

func _garden_plot(slot:String,seed_id:String="",tool:String="")->void:
	if not _garden_context() or not IngredientGarden.slots(save_data).has(slot):return
	var p:=IngredientGarden.plot(save_data,slot)
	if p.is_empty() and seed_id.is_empty():_garden_seeds(slot,0);return
	_garden_view_mode="plot";_garden_active_slot=slot;_garden_seed_id=seed_id
	var routes:Array=[];var body:="";var day:=HomeLife.day(save_data)
	if p.is_empty():
		_garden_tool_id="plant"
		body="Selected "+str(IngredientGarden.CROPS[seed_id].name)+". Tap the soil to plant, or use the button. One seed or sapling is consumed."
		routes.append(_bounty_route("Plant "+str(IngredientGarden.CROPS[seed_id].name),"GardenPlant",_garden_action.bind(slot,day,"plant",seed_id),IngredientGarden.owned(save_data,seed_id)<=0))
		routes.append(_bounty_route("Change selected seed","GardenChangeSeed",_garden_seeds.bind(slot,0)))
	elif IngredientGarden.ripe(p):
		_garden_tool_id="harvest"
		body=str(IngredientGarden.CROPS[p.id].name)+" is ripe. Tap to harvest. "+("The tree remains and grows another crop." if IngredientGarden.kind(slot)=="tree" else "Plant a new crop afterward.")
		routes.append(_bounty_route("Harvest produce","GardenHarvest",_garden_action.bind(slot,day,"harvest","")))
	else:
		var can_water:=IngredientGarden.can_water(save_data,slot)
		var can_fertilize:bool=IngredientGarden.read(save_data).compost>0 and not p.get("fertilized",false)
		_garden_tool_id="fertilize" if tool=="fertilize" and can_fertilize else ("water" if can_water else "")
		body=IngredientGarden.status(save_data,slot)+". Tap the soil with the selected tool. Compost adds one ingredient at harvest."
		routes.append(_bounty_route("Water the soil","GardenWater",_garden_action.bind(slot,day,"water",""),not can_water))
		routes.append(_bounty_route("Pick up compost","GardenSelectCompost",_garden_plot.bind(slot,"","fertilize"),not can_fertilize))
		if _garden_tool_id=="fertilize":routes.append(_bounty_route("Apply compost","GardenFertilize",_garden_action.bind(slot,day,"fertilize",""),not can_fertilize))
	if not p.is_empty() and IngredientGarden.kind(slot)=="tree":
		routes.append(_bounty_route("Return tree to nursery","GardenTransplant",_garden_transplant_menu.bind(slot)))
	_garden_scene("ingredient_plot",IngredientGarden.slot_name(slot).to_upper(),body,routes,_garden_overview)

func _garden_seeds(slot:String,page:int)->void:
	if not _garden_context() or not IngredientGarden.slots(save_data).has(slot) or not IngredientGarden.plot(save_data,slot).is_empty():return
	_garden_view_mode="plot";_garden_active_slot=slot;_garden_seed_id="";_garden_tool_id=""
	var ids:Array=IngredientGarden.CROPS.keys().filter(func(id):return IngredientGarden.CROPS[id].kind==IngredientGarden.kind(slot))
	page=clampi(page,0,ceili(ids.size()/4.0)-1)
	var routes:Array=[]
	for id:String in ids.slice(page*4,mini((page+1)*4,ids.size())):
		var count:=IngredientGarden.owned(save_data,id)
		routes.append(_bounty_route(str(IngredientGarden.CROPS[id].name)+" · "+str(count)+" in bag","GardenSeed_"+id,_garden_plot.bind(slot,id,""),count<=0 or not IngredientGarden.unlocked(save_data,id)))
	if page>0:routes.append(_bounty_route("Previous seeds","GardenSeedPrev",_garden_seeds.bind(slot,page-1)))
	if (page+1)*4<ids.size():routes.append(_bounty_route("More seeds","GardenSeedNext",_garden_seeds.bind(slot,page+1)))
	routes.append(_bounty_route("Buy seeds in town","GardenShopLink",_open_market.bind("daily")))
	_garden_scene("ingredient_seeds","CHOOSE A "+("SAPLING" if IngredientGarden.kind(slot)=="tree" else "SEED"),"Pick something from your seed bag. Joren sells more seeds, saplings and supplies in town.",routes,_garden_overview)

func _garden_action(slot:String,day:int,action:String,item:String)->void:
	if not _garden_context() or _market_view_key!="ingredient_plot" or slot!=_garden_active_slot:return
	var c:Dictionary={}
	match action:
		"plant":c=IngredientGarden.plant(save_data,slot,item,day)
		"water":c=IngredientGarden.water(save_data,slot,day)
		"fertilize":c=IngredientGarden.fertilize(save_data,slot,day)
		"harvest":c=IngredientGarden.harvest(save_data,slot,day)
	if c.is_empty():return
	var before:=IngredientGarden.plot(save_data,slot)
	if _home_commit(c):
		_garden_notice="Harvested "+str(IngredientGarden.CROPS[before.id].name)+"!" if action=="harvest" else ("Watered for today." if action=="water" else ("Compost applied." if action=="fertilize" else "Planted! Water it today."))
		_garden_plot(slot,"","")
		if is_instance_valid(_garden_canvas):_garden_canvas.feedback(action)
	else:
		_garden_notice=_home_life_notice;_garden_plot(slot,item,"")

func _garden_water_all()->void:
	if not _garden_context():return
	var c:=IngredientGarden.water(save_data,"",HomeLife.day(save_data),true)
	if not c.is_empty() and _home_commit(c):
		_garden_notice="Watered every growing plot."
		CombatAudio.play_named(get_node_or_null("BattleMusic"),"water_splash","",1.0,-7.0)
	else:_garden_notice="Nothing needs water today."
	_garden_overview()


func _garden_transplant_menu(slot:String)->void:
	if not _garden_context() or IngredientGarden.plot(save_data,slot).is_empty():return
	_garden_view_mode="plot";_garden_active_slot=slot;_garden_seed_id="";_garden_tool_id=""
	_garden_scene("ingredient_transplant","RETURN TREE TO NURSERY","This returns the sapling to your seed bag so you can try another tree. Its current growth will reset; harvested ingredients and discovery records remain.",
		[_bounty_route("Return sapling","GardenTransplantConfirm",_garden_transplant_confirm.bind(slot,HomeLife.day(save_data))),_bounty_route("Keep the tree","GardenTransplantCancel",_garden_plot.bind(slot,"",""))],_garden_plot.bind(slot,"",""))

func _garden_transplant_confirm(slot:String,day:int)->void:
	if not _garden_context() or _market_view_key!="ingredient_transplant":return
	var c:=IngredientGarden.transplant(save_data,slot,day)
	if not c.is_empty() and _home_commit(c):_garden_notice="Sapling returned to your bag."
	else:_garden_notice="Cannot return this sapling."
	_garden_plot(slot,"","")

const MealCatalog:=preload("res://scripts/core/meal_catalog.gd")
var _recipe_preview_id:=""

func _home_recipe_book()->void:
	if not _home_projects_available():return
	var routes:Array=[]
	var r:=HomeLife.read(save_data);var cooked:Dictionary=r.get("cooked_recipes",{})
	var total_tasted:=0
	for i in MealCatalog.GROUPS.size():
		var group:String=MealCatalog.GROUPS[i]
		var total:=0;var known:=0;var tasted:=0
		for id in HomeLife.MEALS:
			if HomeLife.MEALS[id].group!=group:continue
			total+=1
			if HomeLife.recipe_known(save_data,id):known+=1
			if bool(cooked.get(id,false)):tasted+=1
		total_tasted+=tasted
		routes.append(_bounty_route(group+" · "+str(known)+"/"+str(total)+" discovered","HomeRecipeCategory_"+str(i),_home_recipe_category.bind(group)))
	_economy_load()
	_render_market_view("home_recipe_book","forest_camp",{"mode":"quest","title":"TROPICAL RECIPE BOOK","wallet":economy_engine.wallet(),
		"notice":"","body":"%d/%d dishes cooked. Harvest ingredients or catch fish to discover recipes; actual stock is spent when served." % [total_tasted,HomeLife.MEALS.size()-2],
		"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,"subtitle":"One shared meal per dawn · ordinary pantry meals still available","back_label":"Back to kitchen","back":_show_home_kitchen})
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _home_recipe_category(group:String)->void:
	if not _home_projects_available() or not MealCatalog.GROUPS.has(group):return
	var routes:Array=[]
	var cooked:Dictionary=HomeLife.read(save_data).get("cooked_recipes",{})
	for id:String in HomeLife.MEALS:
		var m:Dictionary=HomeLife.MEALS[id]
		if m.group!=group:continue
		var tag:=" · Cooked" if cooked.get(id,false) else (" · Ready" if HomeLife.recipe_supplied(save_data,id) else (" · Need stock" if HomeLife.recipe_known(save_data,id) else " · Discover"))
		routes.append(_bounty_route(str(m.name)+tag,"HomeRecipe_"+id,_home_recipe_detail.bind(id)))
	_economy_load()
	_render_market_view("home_recipe_category","forest_camp",{"mode":"quest","title":group.to_upper(),"wallet":economy_engine.wallet(),"notice":"","body":"Choose any recipe to see its ingredients, preparation and meal effects.",
		"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,"subtitle":"Discover new dishes by harvesting named ingredients","back_label":"Recipe book","back":_home_recipe_book})
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _home_recipe_preview_factory()->Control:
	var canvas:=CookingSurface.new();canvas.name="RecipeDishPreview";canvas.preview_only=true
	canvas.setup({"recipe":_recipe_preview_id,"step":4,"token":-1,"plated":[0,1]})
	return canvas

func _home_recipe_detail(id:String)->void:
	if not _home_projects_available() or not HomeLife.MEALS.has(id):return
	var m:Dictionary=HomeLife.MEALS[id];var owned:Array[String]=[]
	for ingredient in m.ingredients:
		owned.append(str(IngredientGarden.CROPS[ingredient].name)+" "+str(IngredientGarden.count(save_data,ingredient))+"/"+str(m.ingredients[ingredient]))
	var fish:=str(m.get("fish",""))
	if not fish.is_empty():owned.append(str(Fishing.FISH[fish].name)+" "+str(Fishing.count(save_data,fish))+"/1")
	var body:=str(m.description)+"\n"+str(m.cost)+" shared food · "+", ".join(owned)+"\n−"+str(m.relief)+" hunger · "+MealCatalog.label(id)
	if not HomeLife.recipe_known(save_data,id):body+="\nDiscover all listed ingredients and fish"+(" and complete project "+str(m.stage) if HomeLife.stage(save_data)<int(m.stage) else "")+" to discover."
	var routes:Array=[]
	var ready:=HomeLife.can_cook(save_data,id) and Cooking.job(save_data).is_empty()
	routes.append(_bounty_route("Quick cook","HomeRecipeQuick",_home_cook.bind(id,HomeLife.day(save_data)),not ready))
	if current_profile.get("pov")=="asmodeus":routes.append(_bounty_route("Cook by hand","HomeRecipeHand",_home_cooking_begin.bind(id),not ready))
	else:routes.append(_bounty_route("Switch to Asmodeus","HomeRecipeSwitch",_home_recipe_switch.bind(id),not ready))
	_recipe_preview_id=id;_economy_load()
	_render_market_view("home_recipe_detail","forest_camp",{"mode":"quest","title":str(m.name).to_upper(),"wallet":economy_engine.wallet(),"notice":"","body":body,
		"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"destinations":routes,"subtitle":"Ingredients are charged only when the meal is served",
		"back_label":"Back to recipes","back":_home_recipe_category.bind(str(m.group)),"preview_factory":_home_recipe_preview_factory,"workshop":true,"workshop_actor":"res://assets/love_beyond/dialogue_portraits/asmodeus/neutral.webp"})
	scene_image.texture=_polish_texture(CARPENTRY_ART+"cave.webp")

func _home_recipe_switch(id:String)->void:
	if not _home_projects_available():return
	_enter_homestead("asmodeus");_home_recipe_detail(id)

# Fishing is part of live Love Beyond homestead only; never in chapter replay.
const Fishing:=preload("res://scripts/core/fishing.gd")
const FishingSurface:=preload("res://scripts/core/fishing_canvas.gd")
var _fish_spot:="river"
var _fish_notice:=""
var _fish_canvas:Control
var _fish_last:=""
var _fish_page:=0
func _fishing_context()->bool:
	return _home_projects_available() and current_profile.get("pov")=="asmodeus" and selected_campaign=="love_beyond"
func _fishing_switch()->void:
	if not _home_projects_available():return
	_enter_homestead("asmodeus");_fishing_menu()
func _fishing_menu()->void:
	if not _home_projects_available():return
	_fish_last=""
	var r:=Fishing.read(save_data)
	var routes:Array=[]
	if not _fishing_context():
		routes.append(_bounty_route("Switch to Asmodeus","FishSwitch",_fishing_switch))
	elif not r.job.is_empty():
		routes.append(_bounty_route("Resume cast","FishResume",_fishing_water.bind(str(r.job.spot))))
	else:
		for id:String in Fishing.SPOTS:routes.append(_bounty_route(str(Fishing.SPOTS[id].name),"FishSpot_"+id,_fishing_water.bind(id)))
	routes.append(_bounty_route("Catch basket & journal","FishBasket",_fishing_basket.bind(0)))
	routes.append(_bounty_route("Supplies in town","FishTown",_open_market.bind("daily")))
	_fishing_screen("fishing_menu","FISHING","%d/%d fish landed today · %d/%d in basket\nChoose a fishing spot. Relax or chase rare catches. No daily action is spent." % [r.caught_today,Fishing.DAILY_LIMIT,Fishing.basket_size(r),Fishing.BASKET_LIMIT],routes,_homestead_return)
func _fishing_screen(key:String,title:String,body:String,routes:Array,back:Callable,preview:bool=false)->void:
	_economy_load()
	var model:Dictionary={"mode":"quest","title":title,"wallet":economy_engine.wallet(),"notice":_fish_notice,"body":body,"destinations":routes,"subtitle":"Fishing · no daily action",
		"town_art":_polish_texture(CARPENTRY_ART+"cave.webp"),"back_label":"Back","back":back}
	if preview:model["preview_factory"]=_fishing_factory;model["workshop"]=true;model["workshop_actor"]="res://assets/love_beyond/dialogue_portraits/asmodeus/neutral.webp"
	if key=="fish_basket":model["preview_factory"]=_fishing_journal_factory;model["workshop"]=true
	_render_market_view(key,"forest_camp",model)
func _fishing_factory()->Control:
	var c:=FishingSurface.new();c.name="FishingCanvas";c.setup(_fish_spot,Fishing.read(save_data).job,_fish_last)
	c.resolved.connect(_fishing_resolved);_fish_canvas=c;return c
func _fishing_water(spot:String)->void:
	if not _fishing_context() or not Fishing.SPOTS.has(spot):return
	var r:=Fishing.read(save_data);_fish_spot=spot
	var routes:Array=[]
	var body:="Tap the water when the bobber dips. Hold to reel, release to ease tension. Keep the amber bar between 22% and 82%."
	if r.job.is_empty():
		body="Asmodeus: Perfectly calm. I've all the patience in the world.\nRod: %s · Bait: %d · Today's catches: %d/%d" % [["Basic rod","Sturdy rod","Fine reel"][int(r.rod)],r.bait,r.caught_today,Fishing.DAILY_LIMIT]
		routes.append(_bounty_route("Cast without bait","FishCast",_fishing_cast.bind(false),not Fishing.can_cast(save_data,spot,false)))
		routes.append(_bounty_route("Cast with bait","FishCastBait",_fishing_cast.bind(true),not Fishing.can_cast(save_data,spot,true)))
		routes.append(_bounty_route("Catch basket","FishWaterBasket",_fishing_basket.bind(0)))
	else:
		_fish_spot=str(r.job.spot)
		routes.append(_bounty_route("Reel in empty line","FishCancel",_fishing_cancel.bind(int(r.job.token))))
	_fishing_screen("fishing_water",str(Fishing.SPOTS[_fish_spot].name).to_upper(),body,routes,_fishing_menu,true)
func _fishing_cast(bait:bool)->void:
	if not _fishing_context() or _market_view_key!="fishing_water":return
	_fish_last=""
	var c:=Fishing.start(save_data,_fish_spot,bait)
	if _home_commit(c):
		_fish_notice="Cast made. Wait for the bite."
		CombatAudio.play_named(get_node_or_null("BattleMusic"),"water_splash","",.78,-7.0)
	else:_fish_notice="Cannot cast. Check your basket, daily catches and bait."
	_fishing_water(_fish_spot)
func _fishing_cancel(token:int)->void:
	if not _fishing_context():return
	if _home_commit(Fishing.finish(save_data,token,false)):_fish_notice="Asmodeus reels in his line and sighs."
	_fishing_water(_fish_spot)
func _fishing_resolved(token:int,success:bool)->void:
	if not _fishing_context() or _market_view_key!="fishing_water":return
	var j:Dictionary=Fishing.read(save_data).job
	if j.is_empty() or int(j.token)!=token:return
	var fish:Dictionary=Fishing.FISH[j.fish]
	if _home_commit(Fishing.finish(save_data,token,success)):
		CombatAudio.play_named(get_node_or_null("BattleMusic"),"water_splash","",1.25 if success else .72,-5.0)
		_fish_last=str(j.fish) if success else ""
		_fish_notice="Caught "+str(fish.name)+"! "+("Asmodeus: Naturally." if fish.rarity!="Rare" else "Asmodeus: Finally! A worthy opponent.")
		if not success:_fish_notice=["Asmodeus: I was being merciful.","Asmodeus: That fish has a personal grudge.","Asmodeus: ...Don't tell Haniel."][token%3]
	else:_fish_notice="Could not record result. Resume the cast to retry."
	_fishing_water(_fish_spot)
func _fishing_basket(page:int)->void:
	if not _home_projects_available():return
	var r:=Fishing.read(save_data)
	_fish_page=clampi(page,0,2)
	var ids:Array=Fishing.FISH.keys();var start:=_fish_page*3
	var routes:Array=[];var lines:Array[String]=[]
	for i in range(start,start+3):
		var id:String=ids[i];var f:Dictionary=Fishing.FISH[id]
		lines.append(("%s · %s · %d caught / %d held" % [f.name,f.rarity,int(r.journal.get(id,0)),Fishing.count(save_data,id)]) if Fishing.known(save_data,id) else "??? · "+str(f.rarity))
		if Fishing.count(save_data,id)>0:routes.append(_bounty_route("Prepare "+str(f.name)+" · +"+str(f.food)+"F","FishPrep_"+id,_fishing_prepare.bind(id,page)))
	if page>0:routes.append(_bounty_route("Previous fish","FishPrevious",_fishing_basket.bind(page-1)))
	if page<2:routes.append(_bounty_route("Next fish","FishNext",_fishing_basket.bind(page+1)))
	_fishing_screen("fish_basket","FISH JOURNAL · %d/9" % r.journal.size(),"\n".join(lines)+"\nKeep fish to cook or sell at the General Store. Preparing a fish converts it to shared food. Page %d/3." % (page+1),routes,_fishing_menu)
func _fishing_prepare(id:String,page:int)->void:
	if not _home_projects_available() or _market_view_key!="fish_basket":return
	if _home_commit(Fishing.consume(save_data,id,"food")):_fish_notice="Prepared "+str(Fishing.FISH[id].name)+" · +"+str(Fishing.FISH[id].food)+" food."
	else:_fish_notice="No room in pantry, or fish missing."
	_fishing_basket(page)
func _fishing_shop()->void:
	if selected_campaign!="love_beyond" or _replay_part!=0 or not Fishing.available(save_data):return
	_economy_load();var r:=Fishing.read(save_data);var items:Array[Dictionary]=[]
	for id:String in Fishing.SHOP:
		var item:Dictionary=Fishing.SHOP[id]
		items.append({"id":id,"name":item.name,"group":"Fishing","price":item.cost,"owned":r.bait if id=="bait" else (1 if int(r.rod)>=(1 if id=="sturdy" else 2) else 0),
			"description":{"bait":"Improves odds of uncommon and rare fish. One bait per cast.","sturdy":"Easier tension control and faster reeling.","fine":"Further improves the reel. Requires sturdy rod."}[id],"effects":"Reusable" if id!="bait" else "3 per purchase","disabled":not Fishing.can_buy(save_data,id),"icon":_polish_icon("accessory")})
	_render_market_view("fishing_shop","cliffside_general_store",{"mode":"buy","title":"Fishing Supplies","subtitle":"Bait and permanent rod upgrades","wallet":economy_engine.wallet(),"notice":market_message,"items":items,"back":_market_menu,"commit":_fishing_buy,"tagline":"A little patience goes a long way."})
func _fishing_buy(id:String)->void:
	if _market_view_key!="fishing_shop" or selected_campaign!="love_beyond" or _replay_part!=0:return
	var c:=Fishing.buy(save_data,id)
	if not c.is_empty() and (party_disable_disk_writes or _write_campaign_save(c)):save_data=c;market_message="Purchased "+str(Fishing.SHOP[id].name)+"."
	else:market_message="Purchase unavailable."
	_fishing_shop()

func _fishing_journal_factory()->Control:
	var canvas:=preload("res://scripts/core/fishing_journal.gd").new()
	canvas.setup(save_data,_fish_page)
	return canvas

# Homestead navigation and isolated temporary test access.
const HomesteadMapSurface:=preload("res://scripts/core/homestead_map.gd")
const HomeTestFixture:=preload("res://scripts/core/homestead_test_fixture.gd")
var _home_hub_active:=false
var _home_hub_routes:Array=[]
var _home_test_active:=false
var _home_test_launching:=false
var _home_test_original:Dictionary={}
var _home_test_cursor:=0
var _home_test_previous_disk_gate:=false
const HOME_TEST_ENTRIES:=[
	["kitchen","Cooking","asmodeus"],
	["garden","Ingredient Garden","asmodeus"],
	["fishing","Fishing","asmodeus"],
	["carpentry","Carpentry","haniel"],
	["carve","2D Figurine Carving","haniel"],
	["volume","3D Sculpting Workshop","haniel"],
	["decor","Cave Decorating","haniel"],
	["shelf","Figurine Shelf Display","haniel"],
	["wyvern","Wyvern Care","haniel"]
]
func _homestead_destination(id:String,label:String,short:String,anchor:Vector2,action:Callable,hint:String)->Dictionary:
	return {"id":id,"label":label,"short":short,"anchor":anchor,"action":action,"hint":hint}
func _homestead_hub()->void:
	if not _home_projects_available():return
	_home_hub_active=true
	_home_hub_routes=[
		_homestead_destination("Decor","Decorate the cave","Decor",Vector2(.13,.31),_homestead_decor,"Arrange furniture and display your creations."),
		_homestead_destination("Carpentry","Carpentry & furniture","Woodwork",Vector2(.24,.70),_carpentry_menu,"Haniel's workbench."),
		_homestead_destination("Figurines","Figurine station","Sculpt",Vector2(.34,.46),_figure_station,"Design, carve, sculpt and collect figurines."),
		_homestead_destination("Kitchen","Kitchen","Kitchen",Vector2(.48,.29),_show_home_kitchen,"Cook and share meals."),
		_homestead_destination("Projects","Home projects","Projects",Vector2(.65,.17),_show_home_projects,"Improve the household and see it change."),
		_homestead_destination("Garden","Garden & orchard","Garden",Vector2(.86,.54),_garden_overview,"Grow, water and harvest ingredients."),
		_homestead_destination("Fishing","Fishing spots","Fishing",Vector2(.80,.86),_fishing_menu,"Walk down to the water."),
		_homestead_destination("Moments","Home moments","Moments",Vector2(.45,.85),_show_home_moments,"Quiet optional household scenes.")
	]
	if WyvernCare.read(save_data).adopted and WyvernCare.available(save_data):
		_home_hub_routes.append(_homestead_destination("Wyvern","Wyvern care","Wyvern",Vector2(.64,.63),_wyvern_care,"Care for "+str(WyvernCare.read(save_data).name)+"."))
	var routes:Array=[]
	for i in _home_hub_routes.size():
		var entry:Dictionary=_home_hub_routes[i]
		var r:=_bounty_route(str(i+1)+" · "+str(entry.label),"Homestead_"+str(entry.id),entry.action)
		r["hint"]=entry.hint;r["short_label"]=str(i+1)+" "+str(entry.short);routes.append(r)
	var status:=HomeProjects.status(save_data)
	_economy_load()
	_render_market_view("homestead_hub","forest_camp",{"mode":"quest","title":"THE HOMESTEAD","wallet":economy_engine.wallet(),
		"notice":"%d/%d home projects complete" % [status.stage,status.total],
		"body":"Tap a marked place in your growing home, or choose a destination.",
		"destinations":routes,"subtitle":"No daily action cost to visit a location.","back_label":"Back to daily routine","back_id":"HomesteadHubBack",
		"back":_homestead_hub_back,"preview_factory":_homestead_map_factory,"workshop":true,"homestead_map":true})
	_home_projects_background()
func _homestead_decor()->void:
	_carpentry_from_hub=true;_carpentry_return_to_figures=false;_carpentry_decorate()
func _homestead_map_factory()->Control:
	var map:=HomesteadMapSurface.new();map.name="HomesteadLocationMap"
	map.configure(_polish_texture(CURATED_STORY_ROOT+HomeProjects.art(save_data)),_home_hub_routes)
	return map
func _homestead_hub_back()->void:
	_home_hub_active=false
	if _home_test_active:_home_test_exit()
	else:_draw_interlude()
func _homestead_return()->void:
	if _home_test_active:
		_home_test_exit()
	elif _home_hub_active and _home_projects_available():
		_homestead_hub()
	else:
		_draw_interlude()

func _home_test_shortcuts()->void:
	if _home_test_active:_home_test_restore()
	_home_hub_active=false
	var panel:=_title_panel("HOMESTEAD TEST LAB","Temporary shortcuts • disposable test supplies and progress")
	_front_label(panel,"Open a real minigame with a fresh practice fixture. Returning discards all test changes. Your campaign save and unlocks stay untouched.",15,UI_ICE).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for row in HOME_TEST_ENTRIES:
		_front_button(panel,str(row[1]),_home_test_start.bind(str(row[0])),44).name="HomeTest_"+str(row[0])
	_front_button(panel,"BACK TO EXTRAS",_show_love_extras,44).name="HomeTestBack"
func _home_test_start(id:String)->void:
	if selected_campaign!="love_beyond" or _home_test_active or _replay_part!=0:return
	var row:Array=[]
	for item in HOME_TEST_ENTRIES:
		if item[0]==id:row=item;break
	if row.is_empty():return
	_home_test_original=save_data
	_home_test_cursor=event_index
	_home_test_previous_disk_gate=party_disable_disk_writes
	_home_test_active=true;_home_test_launching=true
	party_disable_disk_writes=true
	save_data=HomeTestFixture.build()
	party_engine=null;inventory_engine=null;economy_engine=null;training_engine=null
	_enter_homestead(str(row[2]))
	_home_test_launching=false
	match id:
		"kitchen":_home_cooking_begin("root_stew")
		"garden":_garden_overview()
		"fishing":_fishing_water("river")
		"carpentry":_carpentry_start("bench")
		"carve":_figure_start()
		"volume":_figure_volume_open()
		"decor":_carpentry_open_room()
		"shelf":_figure_shelf(1)
		"wyvern":_wyvern_care()
func _home_test_restore()->void:
	if not _home_test_active:return
	_home_test_active=false;_home_test_launching=false;_home_hub_active=false
	save_data=_home_test_original;_home_test_original={}
	event_index=_home_test_cursor;party_disable_disk_writes=_home_test_previous_disk_gate
	party_engine=null;inventory_engine=null;economy_engine=null;training_engine=null;interlude_engine=null
	interlude_mode=false;story_mode=false;current_interlude_id="";current_profile={}
	last_activity_text="";_home_life_notice="";_carpentry_notice="";_figure_notice="";_fish_notice="";_garden_notice="";_cooking_notice="";_wyvern_notice=""
func _home_test_exit()->void:
	_home_test_restore()
	_home_test_shortcuts()

# Shared soundtrack follows the live screen, not save bytes or resize events.
func _audio_context() -> Dictionary:
	if is_instance_valid(_title_home) and _title_home.visible:
		return {}
	if is_instance_valid(_blades_opening) and _blades_opening.is_inside_tree():
		return _blades_opening.audio_context()
	if selected_campaign.is_empty() and not is_instance_valid(_intro_duel):
		return {}
	if party_battle_active and party_battle != null:
		return {"music": "tournament" if not party_battle.finished else ""}
	if is_instance_valid(_intro_duel) and not frontend.visible:
		return {"music": "tempest" if not _intro_music_stopped else "", "ambience": ""}
	if not frontend.visible and (bear_mode or hunt_mode or alley_mode):
		return {"music": "tournament"}
	if story_mode and not frontend.visible and event_index >= 0 and event_index < story_events.size():
		var event: Dictionary = story_events[event_index]
		var background := str(event.get("background", event.get("image", ""))).to_lower()
		var key := str(event.get("arc_key", ""))
		var ambient := "cave" if "cave" in background else ("wind" if "forest" in background or "cliff" in background else "")
		# Keep authored dialogue unobscured rather than forcing vocals over it.
		var arc_sfx := str({"ice":"ice", "white_fire":"fire", "crimson":"fire",
			"gravity":"gravity", "chains":"metal_hit", "feathers":"dragon_wing"}.get(str(event.get("arc_effect","")),""))
		# The climax already has a dedicated audio/presentation layer.
		if key.begins_with("17/"):arc_sfx=""
		return {"music": "", "ambience": ambient, "story_key": "love:%d:%s" % [event_index,key],"cue":arc_sfx}
	if selected_campaign == "love_beyond" and interlude_mode:
		if is_instance_valid(_fish_canvas) and _fish_canvas.is_visible_in_tree() and _market_view_key=="fishing_water":
			return {"ambience":"wind"}
		return {"ambience": "fire_crackle" if _home_hub_active else ""}
	return {}


# Love Beyond passive slots. Recovery uses the normal live-save gate, never
# the disposable chapter replay or Extras test context.
func _seed_power_recoveries() -> void:
	# Old or below-floor saves already passed the first level milestone.
	# They keep access to Recover Power without a migration popup blocking
	# the first unrelated minigame, story screen or menu they open.
	var prior_part := int(save_data.get("campaigns",{}).get("love_beyond",{}).get("opening_parts_completed",0))
	for who in LoveAbilities.LEADS:
		if prior_part >= 3 or LoveAbilities.eligible(save_data,who):
			_ability_seen[who] = true

func _ability_safe() -> bool:
	return is_instance_valid(_love_abilities) and selected_campaign == "love_beyond" and _replay_part == 0 and not _home_test_active and not party_battle_active and not hunt_mode and not bear_mode and not alley_mode and not busy_animating

func _offer_queued_power() -> void:
	if not _ability_safe() or _love_abilities.visible:
		return
	# Never interrupt a story line, secret-choice screen or battle results.
	var daily := frontend_body.find_child("DailyActivitiesScroll",true,false) as Control
	var hub := frontend_body.find_child("LoveBegin",true,false) as Control
	if (daily == null or not daily.is_visible_in_tree()) and (hub == null or not hub.is_visible_in_tree()):
		return
	while not _ability_queue.is_empty():
		var who: String = _ability_queue.pop_front()
		if LoveAbilities.eligible(save_data, who):
			_open_power_recovery(who)
			return

func _open_pending_power() -> void:
	if not _ability_safe(): return
	var pending := LoveAbilities.pending(save_data)
	if not pending.is_empty(): _open_power_recovery(pending[0])

func _open_power_recovery(who: String) -> void:
	if not _ability_safe() or not LoveAbilities.eligible(save_data, who): return
	_ability_showing = who
	_love_abilities.offer(who)

func _ability_closed() -> void:
	_ability_showing = ""
	call_deferred("_offer_queued_power")

func _ability_chosen(who: String, id: String) -> void:
	if not _ability_safe() or who != _ability_showing: return
	var candidate := save_data.duplicate(true)
	if not LoveAbilities.choose(candidate, who, id):
		_love_abilities.fail("This power cannot be selected."); return
	if not _write_campaign_save(candidate):
		_love_abilities.fail("Could not save your choice. Please retry."); return
	save_data = candidate
	_ability_queue.erase(who)
	_love_abilities.dismiss()
	# Updating the current screen removes a spent recovery button without
	# advancing story or spending a daily action.
	if is_instance_valid(frontend_body.find_child("CharacterAbilitySlots", true, false)):
		_show_character_sheet(who)
	elif is_instance_valid(frontend_body.find_child("LoveRecoverPower", true, false)):
		_show_love_campaign()
	elif is_instance_valid(frontend_body.find_child("DailyRecoverPower", true, false)):
		_draw_interlude()

func _show_character_sheet(id: String) -> void:
	super._show_character_sheet(id)
	if party_engine == null or not party_engine.is_unlocked(id): return
	var scroller := frontend_body.find_child("PartyPanelScroll", true, false) as ScrollContainer
	if scroller == null or scroller.get_child_count() == 0: return
	var content := scroller.get_child(0).get_child(0) as VBoxContainer
	var sheet: Dictionary = party_engine.sheet(id, save_data)
	if sheet.is_empty(): return
	var index := content.get_child_count()
	for child in content.get_children():
		if child is Label and child.text.begins_with("UNIQUE ABILITY — "):
			index = child.get_index()
			child.hide()
			if index + 1 < content.get_child_count(): content.get_child(index+1).hide()
			break
	var count := 0
	for slot in LoveAbilities.slots(sheet):
		if not slot.is_empty(): count += 1
	var button := _front_button(content, "INNATE ABILITIES  •  %d / 3" % count,
		_love_abilities.inspect.bind([{"name":sheet.get("name",id),"unit":sheet,"enemy":false}]), 42)
	button.name = "CharacterAbilitySlots"
	content.move_child(button, mini(index, content.get_child_count()-1))
	if LoveAbilities.eligible(save_data,id) and _ability_safe():
		var recover := _front_button(content, "RECOVER ONE POWER", _open_power_recovery.bind(id), 42)
		recover.name = "CharacterRecoverPower"
		content.move_child(recover, button.get_index()+1)

func _love_combat_abilities(focus: Dictionary = {}) -> void:
	if not is_instance_valid(_love_abilities): return
	var rows: Array = []
	var selected := 0
	var feedback := ""
	if party_battle_active and party_battle != null:
		for unit in party_battle.allies:
			rows.append({"name":unit.get("name","Ally"),"unit":unit,"enemy":false})
		for unit in party_battle.enemies:
			if not focus.is_empty() and unit == focus: selected = rows.size()
			rows.append({"name":unit.get("name","Enemy"),"unit":unit,"enemy":true})
		feedback = party_battle.last_log
	elif alley_mode and wave_engine != null:
		rows.append({"name":wave_engine.player.get("name","Hero"),"unit":wave_engine.player,"enemy":false})
		rows.append({"name":"Alric","unit":wave_engine.alric,"enemy":false})
		for unit in wave_engine.enemies: rows.append({"name":unit.get("name","Enemy"),"unit":unit,"enemy":true})
	elif duel != null:
		rows.append({"name":duel.player.get("name","Hero"),"unit":duel.player,"enemy":false})
		rows.append({"name":duel.enemy.get("name","Enemy"),"unit":duel.enemy,"enemy":true})
	_love_abilities.inspect(rows, selected, feedback)

func _start_hunt() -> void:
	super._start_hunt()
	if hunt_mode and duel != null and _replay_part == 0 and not _home_test_active:
		duel.player["inherited_power"] = LoveAbilities.inherited(save_data,str(duel.player.get("id","")))

func _start_alley_wave(number: int, background_name: String) -> void:
	super._start_alley_wave(number, background_name)
	if alley_mode and wave_engine != null and _replay_part == 0 and not _home_test_active:
		wave_engine.player["inherited_power"] = LoveAbilities.inherited(save_data,str(wave_engine.player.get("id","")))
