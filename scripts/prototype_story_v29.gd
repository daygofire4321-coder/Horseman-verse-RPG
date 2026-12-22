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


func _ready() -> void:
	super._ready()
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
	super._button("Exit replay" if _replay_part != 0 and label_text == "Save and exit" else label_text, callback)
	_fit_story_button(action_row.get_child(action_row.get_child_count() - 1) as Button)


func _clear_buttons() -> void:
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
		elif _completed_story_part() in [6, 7, 8]:
			_continue_next_chapter()
		# If the chapter arc is complete, keep its existing campaign hub open.


func _title_collection() -> Array:
	var entries: Array = []
	var roster := _pause_team_roster(save_data)
	for id in roster.unlocked:
		var record := ContentStore.load_character(id)
		if not record.is_empty():
			var label := str(record.get("name", id.capitalize()))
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


func _show_love_campaign() -> void:
	super._show_love_campaign()
	var back := frontend_body.find_child("LoveBackToCampaigns", true, false)
	if is_instance_valid(back):
		back.hide()
		var content := back.get_parent()
		var chapters := _front_button(content, "CHAPTER SELECT", _show_love_chapters, 48.0)
		chapters.name = "LoveChapterSelect"
		var begin := content.get_node("LoveBegin")
		content.move_child(chapters, begin.get_index() + 1)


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
	var hint := "Replay finished. Your save is unchanged." if finished else "Replay only. Your progress and rewards don’t change."
	var content := _title_panel("CHAPTER SELECT", "Love Beyond  •  " + hint)
	_front_label(content, "Only cleared chapters appear." if cleared else "Finish a chapter to unlock it here.", 15, UI_ICE)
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
	return true if _replay_part != 0 else super._write_campaign_save(data)


func _start_love_replay(part: int) -> void:
	if _replay_part != 0 or selected_campaign != "love_beyond" or SaveStore.save_block_reason() != "" or part > _love_cleared_through():
		return
	for row in _love_chapters():
		if row["part"] != part:
			continue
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
	if _replay_part == 0:
		return
	save_data = _replay_original_save
	_replay_original_save = {}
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
	if _replay_part == 0:
		super._skip_story_dialogue()
		return
	if not story_mode or bear_mode or bear_busy or alley_mode or event_index >= _replay_end:
		return
	if story_events[event_index].get("kind") not in ["line", "title"]:
		return
	event_index += 1
	while event_index < _replay_end and story_events[event_index].get("kind") == "line":
		event_index += 1
	_show_event()


func _pause_exit_description() -> Dictionary:
	if _replay_part != 0 or (is_instance_valid(_blades_opening) and _blades_opening.replaying):
		if bear_busy:
			return {"blocked": true, "action": "Exit Replay", "note": "Let the current action finish first."}
		return {"action": "Exit Replay", "note": "Return to Chapter Select. Your campaign save won’t change."}
	if is_instance_valid(_blades_opening):
		var mode := _blades_opening.mode
		if mode == "story" and not _blades_opening.replaying:
			return {"action": "Exit to Checkpoint", "blades_menu": true,
				"note": "Blades resumes at its last saved story checkpoint, not this exact line."}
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
	if _replay_part != 0:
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
		names[id] = str(ContentStore.load_character(id).get("name", id.capitalize()))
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
	var content := super._battle_panel(title_text)
	var duplicate := content.get_node_or_null("BattlePartyStatus") as Control
	if duplicate != null:
		duplicate.hide()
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
	var partner := str(bond.get("partner_id", "")).capitalize()
	var caption := str(bond.get("name", id))
	var pair_meter := "%s · %d%%" % [partner, int(bond.get("gauge", 0))]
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
	var select := _front_button(card, "Use · spends both turns" if ready else reason,
		_pick_bond_target.bind(id, str(actor.get("id", "")), int(party_battle.round_number)), 39.0)
	select.name = "CombatAction_Bond_" + id
	select.disabled = not ready
	select.tooltip_text = "Both fighters must have an unused action this round." if ready else reason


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
	if tex != null:
		SpriteFacing.pose(sprite, tex)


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
	var asset := _polish_texture(POLISH_CAST + EpisodeZeroForms.base_form(id) + "_" + pose + ".png")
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
	super._draw_interlude()
	var meal := frontend_body.find_child("HouseholdShareMeal", true, false) as Button
	if meal != null:
		_button_polish_icon(meal, "food")
	var market := frontend_body.find_child("Daily_VisitMarket", true, false) as Button
	if market != null:
		_button_polish_icon(market, "market")
	var scroller := frontend_body.find_child("DailyActivitiesScroll", true, false) as ScrollContainer
	if interlude_engine == null or scroller == null:
		return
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
	RoutineScreens.daily(self, scroller, interlude_engine.state, lead.capitalize(),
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
	super._bedtime_question()
	if frontend_body.get_child_count() == 0:
		return
	var screen := frontend_body.get_child(0)
	var panel := screen.get_child(0) if screen is ScrollContainer else screen
	var content := panel.get_child(0) as VBoxContainer
	if content != null and content.get_child_count() > 0:
		RoutineScreens.paged(self, content.get_child(content.get_child_count() - 1) as Button)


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


func _market_menu() -> void:
	_economy_load()
	_inventory_load()
	var destinations: Array[Dictionary] = []
	for entry: Dictionary in economy_engine.merchants():
		var merchant_id := str(entry.get("id", ""))
		destinations.append({"label": str(entry.get("name", "Merchant")),
			"id": "MarketMerchant_" + merchant_id, "hint": str(entry.get("tagline", "")),
			"action": _market_buy_menu.bind(merchant_id)})
	if economy_engine.market_unlocked():
		var ledger := HOUSEHOLD.read(save_data)
		destinations.append({"label": "Pantry  ·  %d food / %d G" % [HOUSEHOLD.MARKET_FOOD, HOUSEHOLD.MARKET_PRICE],
			"id": "HouseholdBuyRations", "hint": "Stocks the couple's pantry, not battle healing items.",
			"disabled": economy_engine.wallet() < HOUSEHOLD.MARKET_PRICE or
				int(ledger["food"]) + HOUSEHOLD.MARKET_FOOD > HOUSEHOLD.MAX_FOOD,
			"action": _buy_household_rations})
	destinations.append({"label": "Sell from Backpack", "id": "MarketSell", "action": _market_sell_menu})
	_render_market_view("market", "market_street", {"mode": "market", "title": "Cliffside Market",
		"notice": market_message, "wallet": economy_engine.wallet(), "destinations": destinations,
		"subtitle": "Trades cost no daily actions.", "back": _market_close})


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
	_render_market_view("sell", "market_street", {"mode": "sell", "title": "Sell from Backpack",
		"subtitle": "Unequip an item before selling it.", "notice": market_message,
		"wallet": economy_engine.wallet(), "items": items, "empty": "The backpack is empty.",
		"back": _market_menu, "commit": _market_sell})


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
	for compatible in definition.get("compatible", []):
		stats.append(str(compatible).capitalize() + " only")
	return {"id": id, "name": str(definition.get("name", id)), "group": group, "price": price,
		"owned": inventory_engine.backpack_count(id), "description": str(definition.get("description", "")),
		"effects": " · ".join(stats), "disabled": unavailable, "icon": _polish_icon(icon)}


func _render_market_view(key: String, background: String, data: Dictionary) -> void:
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
	if _replay_part != 0 and event_index >= _replay_end:
		_leave_love_replay(true)
		return
	if story_mode and event_index >= 0 and event_index < story_events.size():
		_mark_early_replay_clear(story_events[event_index])
	if is_instance_valid(sculpture_preview):
		sculpture_preview.hide()
	scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	super._show_event()
	if not story_mode or event_index < 0 or event_index >= story_events.size():
		_clear_arc_finale()
		return
	var event: Dictionary = story_events[event_index]
	_present_arc_finale(str(event.get("arc_key", "")))
	if bool(event.get("visual_clean_plate", false)) and _uses_compact_ui():
		scene_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if _replay_part != 0:
		subheading.text += "  •  REPLAY"
	if not frontend.visible and not bear_mode and not hunt_mode and not alley_mode and str(event.get("kind", "")) in ["line", "title", "arc_end"]:
		_open_story_reader()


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
		"partner": _bond_sprite(str(roles[1])) if roles.size() >= 2 else null, "foes": []}
	var effect_labels := {"enemy_labels": [], "ally_labels": []}
	for i in range(engine.enemies.size()):
		var enemy: Dictionary = engine.enemies[i]
		effect_labels["enemy_labels"].append(str(enemy.get("name", "")))
		if int(enemy.get("hp", 0)) > 0 and (target_index < 0 or target_index == i):
			visuals["foes"].append(_bond_sprite(str(enemy.get("id", ""))))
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
				landing.tween_callback(_set_wyvern_pose.bind(art, "grounded"))
		if str(foe.get("boss_rule", "")) == "azrael_gravity" and is_instance_valid(victim):
			var impact := victim.create_tween()
			impact.tween_interval(delay + 0.12)
			impact.tween_callback(CombatAudio.play.bind(victim, "gravity"))
		CombatPoseFX.party_enemy_reply(frame, victim, foe_id, delay)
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


func _hide_pixel_stage() -> void:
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
	super._draw_battle()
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
		if bool(outcome.get("victory", false)):
			_intro_duel.dismiss_defeated_opponent()
		transition.tween_interval(IntroDuelStage.STORM_BEAT)
		transition.tween_callback(_finish_battle.bind(bool(outcome.get("victory", false))))
	else:
		transition.tween_interval(0.36)
		transition.tween_callback(_resume_battle)
