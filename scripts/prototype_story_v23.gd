extends "res://scripts/prototype_story_v22.gd"
## Arc 1 continuation. Checkpoints use stable content keys, not array offsets.

const ARC_DATA := "res://data/chapters/love_beyond_parts_10_17.json"
const ARC_TITLES := ["PART TEN", "PART ELEVEN", "PART TWELVE", "PART THIRTEEN",
	"PART FOURTEEN", "PART FIFTEEN", "PART SIXTEEN", "PART SEVENTEEN"]
const ARC_NAMES := ["A Weapon", "Beams and Tables", "Azazel", "Growth or Stagnation",
	"Heartbeat", "Kidnapped", "Home", "The Nature of Judgement"]
const ARC_BASE := "res://assets/love_beyond/"
const ARC_BACKDROPS := {
	"palace_stair": "curated_chapters/arc1_continuation/palace_stair.webp",
	"homestead": "curated_chapters/arc1_continuation/homestead.webp",
	"forest": "curated_chapters/arc1_continuation/forest_overlook.webp",
	"cave_ledge": "curated_chapters/part_09/00_cave_outside.webp",
	"cave": "pixel_battles/forest_camp.png",
	"cliffside_streets": "curated_chapters/arc1_continuation/cliffside_streets.webp",
	"alric_home": "curated_chapters/part_08/00_alric_living_room.webp",
	"sculpture_shop": "curated_chapters/arc1_continuation/sculpture_shop.webp",
	"michael_office": "curated_chapters/part_07/00_michael_office.webp",
	"heaven_bridge": "curated_chapters/arc1_continuation/heaven_bridge.webp",
}
const ARC_TINTS := {
	"azrael_chamber": Color(0.065, 0.052, 0.083), "ruined_tower_exterior": Color(0.068, 0.099, 0.11),
	"ruined_tower_interior": Color(0.070, 0.095, 0.10), "banquet_hall": Color(0.12, 0.089, 0.053),
	"father_chamber": Color(0.044, 0.049, 0.105),
}
const ARC_PLACES := {
	"palace_stair": "HEAVEN • LOWER PALACE", "azrael_chamber": "HEAVEN • SEALED CHAMBER",
	"homestead": "CAVE HOMESTEAD", "forest": "FOREST", "cave_ledge": "CAVE LEDGE",
	"cave": "THE CAVE", "cliffside_streets": "CLIFFSIDE", "alric_home": "ALRIC’S HOME",
	"sculpture_shop": "SCULPTURE SHOP", "ruined_tower_exterior": "ACROSS THE MOUNTAINS",
	"ruined_tower_interior": "RUINED TOWER", "michael_office": "HEAVEN • MICHAEL’S OFFICE",
	"heaven_bridge": "HEAVEN • THE GOLDEN BRIDGE", "banquet_hall": "HEAVEN • BANQUET HALL",
	"father_chamber": "HEAVEN • FATHER’S RESTING CHAMBER",
}

const ARC_PORTRAIT_POSES := {
	"azazel": ["dry_amusement", "concern", "focused"],
	"azrael": ["stern", "tired", "gentle"],
	"gabriel": ["grin", "serious"],
	"father": ["resting", "awakened", "stern"],
}


var arc_entries: Dictionary = {}
var arc_key_index: Dictionary = {}
var arc_tints: Dictionary = {}
var arc_portraits_loaded := false
var arc_fx: ColorRect
var arc_fx_tween: Tween


func _load_portrait_catalog() -> void:
	super._load_portrait_catalog()
	if arc_portraits_loaded:
		return
	var characters: Dictionary = portrait_catalog.get("characters", {})
	for id in ARC_PORTRAIT_POSES:
		var expressions := {"neutral": id + "/neutral.webp"}
		for pose in ARC_PORTRAIT_POSES[id]:
			expressions[pose] = id + "/" + pose + ".webp"
		characters[id] = {
			"aliases": [id.to_upper()], "default": "neutral",
			"default_side": "right" if id == "father" else "left",
			"expressions": expressions,
		}
	portrait_catalog["characters"] = characters
	arc_portraits_loaded = true


func _portrait_state_at(index: int) -> Dictionary:
	if index < 0 or index >= story_events.size() or not story_events[index].has("arc_part"):
		return super._portrait_state_at(index)
	# Treat the authored camera sides as fixed for each scene. A third
	# speaker may temporarily take the left side; Haniel stays visible.
	var current: Dictionary = story_events[index]
	var left := ""
	var right := ""
	var expressions := {}
	var i := index
	while i >= 0:
		var beat: Dictionary = story_events[i]
		if not beat.has("arc_part") or str(beat["kind"]) != "line":
			break
		var id := _portrait_speaker_id(str(beat["speaker"]))
		var expression := str(beat.get("portrait_expression", ""))
		if id != "" and expression != "" and not expressions.has(id):
			expressions[id] = expression
		if beat.has("portrait_left"):
			left = str(beat["portrait_left"])
			right = str(beat["portrait_right"])
			break
		i -= 1
	var active := _portrait_speaker_id(str(current.get("speaker", "")))
	if current.get("hidden_speakers", []).has(active):
		active = ""
	if active != "" and active != left and active != right:
		left = active
	return {"left": left, "right": right, "expressions": expressions, "active": active}


func _load_story_if_needed() -> void:
	super._load_story_if_needed()
	if not arc_entries.is_empty() or not chapters_7_9_loaded:
		return
	var story := ContentStore.read_dictionary(ARC_DATA)
	if story.is_empty():
		return
	for part in range(10, 18):
		var entry: Dictionary = story.get(str(part), {})
		var scenes: Array = entry.get("scenes", [])
		if scenes.is_empty():
			push_error("Missing Love Beyond Part %d." % part)
			return
	for part in range(10, 18):
		var entry: Dictionary = story[str(part)]
		var scenes: Array = entry["scenes"]
		var first: Dictionary = scenes[0]
		arc_entries[part] = story_events.size()
		_arc_add({
			"kind": "title", "part": ARC_TITLES[part - 10], "title": ARC_NAMES[part - 10].to_upper(),
			"background": first["background"], "arc_part": part, "arc_save": true,
		}, "%d/title" % part)
		for scene_raw in scenes:
			var scene: Dictionary = scene_raw
			var prefix := "%d/%s" % [part, scene["id"]]
			var interaction := str(scene.get("interaction", ""))
			var lines: Array = scene["lines"]
			var background := str(scene["background"])
			var art_key := background
			var actor_ids: Array = scene.get("characters", [])
			if interaction != "":
				_arc_add({
					"kind": "arc_interaction", "interaction": interaction,
					"background": background, "arc_part": part, "arc_save": true
				}, prefix + "/interact")
			for i in range(lines.size()):
				var line: Array = lines[i]
				var beat := {
					"kind": "line", "speaker": _arc_speaker(str(line[0])), "text": str(line[1]),
					"background": background, "arc_part": part, "arc_save": i == 0,
					"hidden_speakers": scene.get("hidden_speakers", []),
				}
				if i == 0:
					beat["portrait_left"] = str(actor_ids[0]) if actor_ids.size() > 0 else ""
					beat["portrait_right"] = str(actor_ids[1]) if actor_ids.size() > 1 else ""
					beat["arc_flag"] = str(scene.get("flag", ""))
					beat["arc_effect"] = str(scene.get("effect", ""))
				if line.size() > 2:
					beat["portrait_expression"] = str(line[2])
				if line.size() > 3:
					beat["arc_flag"] = str(line[3])
				if line.size() > 4:
					beat["arc_effect"] = str(line[4])
				if line.size() > 5 and not str(line[5]).is_empty():
					art_key = str(line[5])
				beat["arc_art"] = art_key
				if line.size() > 6:
					beat["visual_clean_plate"] = bool(line[6])
				_arc_add(beat, "%s/%d" % [prefix, i])
		_arc_add({"kind": "arc_end", "arc_part": part, "background": scenes.back()["background"]}, "%d/end" % part)


func _arc_add(event: Dictionary, key: String) -> void:
	event["arc_key"] = key
	arc_key_index[key] = story_events.size()
	story_events.append(event)


func _arc_speaker(raw: String) -> String:
	return raw.to_upper().replace(" (SIGNING)", " [SIGNING]").replace(" (SIGNED)", " [SIGNING]") \
		.replace(" (THOUGHT)", " [THOUGHT]").replace(" (MEMORY)", " [MEMORY]")


func _arc_save_root() -> Dictionary:
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var love: Dictionary = campaigns.get("love_beyond", {})
	campaigns["love_beyond"] = love
	save_data["campaigns"] = campaigns
	return love


func _arc_checkpoint() -> String:
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	return str(love.get("arc1_continuation_checkpoint", ""))


func _arc_next_part() -> int:
	var part := _completed_story_part() + 1
	return part if part >= 10 and part <= 17 else 0


func _arc_save_event(beat: Dictionary, force: bool = false) -> void:
	var love := _arc_save_root()
	var new_flag := _arc_apply_flag(love, str(beat.get("arc_flag", "")))
	var moved := _arc_checkpoint() != str(beat["arc_key"])
	if force or new_flag or (bool(beat.get("arc_save", false)) and moved):
		love["arc1_continuation_checkpoint"] = beat["arc_key"]
		_write_campaign_save(save_data)


func _arc_apply_flag(love: Dictionary, flag: String) -> bool:
	if flag.is_empty():
		return false
	var flags: Dictionary = love.get("arc1_story_flags", {})
	if bool(flags.get(flag, false)):
		return false
	flags[flag] = true
	love["arc1_story_flags"] = flags
	return true


func _skip_story_dialogue() -> void:
	if event_index < 0 or event_index >= story_events.size() or not story_events[event_index].has("arc_part"):
		super._skip_story_dialogue()
		return
	var here: Dictionary = story_events[event_index]
	if str(here["kind"]) not in ["line", "title"] or not story_mode:
		return
	var target := event_index + 1
	var love := _arc_save_root()
	while target < story_events.size():
		var beat: Dictionary = story_events[target]
		if _story_choice_pending(beat) or str(beat["kind"]) != "line":
			break
		_arc_apply_flag(love, str(beat.get("arc_flag", "")))
		target += 1
	event_index = target
	_show_event()


func _arc_begin_or_resume() -> void:
	_load_story_if_needed()
	var part := _arc_next_part()
	if not arc_entries.has(part):
		return
	var resume_at: int = int(arc_key_index.get(_arc_checkpoint(), -1))
	if resume_at < 0 or int(story_events[resume_at].get("arc_part", 0)) != part:
		resume_at = int(arc_entries[part])
	story_mode = true
	interlude_mode = false
	bear_mode = false
	hunt_mode = false
	alley_mode = false
	battle_demo = false
	live_outlaw_active = false
	event_index = resume_at
	_show_event()


func _arc_menu_button(parent: VBoxContainer) -> Button:
	_load_story_if_needed()
	var part := _arc_next_part()
	if parent == null or part == 0 or not arc_entries.has(part):
		return null
	var resumes := _arc_checkpoint().begins_with("%d/" % part)
	var verb := "Resume" if resumes else "Start"
	var chapter := "Part %d: %s" % [part, ARC_NAMES[part - 10]]
	var button := _front_button(parent, "%s %s" % [verb, chapter], _arc_begin_or_resume, 52.0)
	button.name = "ArcOneContinueStory"
	button.set_meta("routine_story_label", "%s Part %d  ›" % [verb, part])
	button.tooltip_text = "%s %s. No food or daily actions needed." % [verb, chapter]
	return button


func _show_love_campaign() -> void:
	super._show_love_campaign()
	var menu := frontend_body.find_child("CampaignMenuContent", true, false) as VBoxContainer
	var button := _arc_menu_button(menu)
	if button != null:
		menu.move_child(button, mini(2, menu.get_child_count() - 1))


func _open_homestead_selector() -> void:
	super._open_homestead_selector()
	var asmo := frontend_body.find_child("HomesteadChooseAsmodeus", true, false) as Button
	var menu := asmo.get_parent() as VBoxContainer if asmo != null else null
	var button := _arc_menu_button(menu)
	if button != null:
		menu.move_child(button, mini(2, menu.get_child_count() - 1))


func _draw_interlude() -> void:
	super._draw_interlude()
	if not _is_homestead_day():
		return
	var scroller := frontend_body.find_child("DailyActivitiesScroll", true, false) as ScrollContainer
	if scroller == null:
		return
	if scroller.get_child_count() == 0:
		return
	var margin := scroller.get_child(0)
	if margin.get_child_count() == 0:
		return
	var daily := margin.get_child(0) as VBoxContainer
	var button := _arc_menu_button(daily)
	if button != null:
		daily.move_child(button, mini(1, daily.get_child_count() - 1))


func _bedtime_question() -> void:
	if not _is_homestead_day():
		super._bedtime_question()
		return
	var menu := _party_panel("EVENING AT THE CAVE HOMESTEAD",
		"Another day is optional. Continue the story whenever you’re ready.")
	_arc_menu_button(menu)
	_front_button(menu, "AN ORDINARY DAY  •  Stay at the homestead", _ordinary_tomorrow, 51.0)
	_front_button(menu, "NOT YET  •  Back to activities", _draw_interlude, 45.0)


func _show_event() -> void:
	_load_story_if_needed()
	if event_index < 0 or event_index >= story_events.size():
		super._show_event()
		return
	var beat: Dictionary = story_events[event_index]
	if not beat.has("arc_part"):
		super._show_event()
		return
	var part := int(beat["arc_part"])
	part_label = ARC_TITLES[part - 10]
	current_part = ARC_NAMES[part - 10].to_upper()
	var kind := str(beat["kind"])
	match kind:
		"arc_interaction":
			_arc_save_event(beat)
			_arc_interaction(beat)
		"arc_end":
			_arc_finish_part(part, str(beat["background"]))
		_:
			super._show_event()
			_arc_save_event(beat)
			_arc_art(str(beat["background"]), str(beat.get("arc_art", "")))
			_arc_scene_effect(str(beat.get("arc_effect", "")))
			# Scene-boundary autosaves are backed by an explicit bookmark button.
			_button("Save and exit", _arc_bookmark_and_exit)


func _arc_bookmark_and_exit() -> void:
	_arc_save_event(story_events[event_index], true)
	_show_love_campaign()


func _arc_reset_panel(background: String) -> void:
	_clear_buttons()
	_set_hp_visible(false)
	_hide_pixel_stage()
	_hide_speaking_portraits()
	portraits.hide()
	frontend.hide()
	if is_instance_valid(boss_hud):
		boss_hud.hide()
	heading.text = part_label + "  /  " + current_part
	subheading.text = str(ARC_PLACES.get(background, "LOVE BEYOND"))
	_arc_art(background)
	_arc_scene_effect("")


func _arc_finish_part(part: int, background: String) -> void:
	# Commit completion and remove the in-progress marker in the same write.
	var love := _arc_save_root()
	love.erase("arc1_continuation_checkpoint")
	_record_part(part)
	_arc_reset_panel(background)
	speaker.text = "ARC ONE COMPLETE" if part == 17 else "PART %d COMPLETE" % part
	message.text = "Father asks to speak with Azrael alone." if part == 17 else "Continue the story now, or return when you’re ready."
	if part < 17:
		_button("Continue to Part %d" % (part + 1), _arc_begin_or_resume)
	_button("Return to Love Beyond", _show_love_campaign)


func _arc_interaction(beat: Dictionary, inspection: String = "") -> void:
	var background := str(beat["background"])
	_arc_reset_panel(background)
	speaker.text = str(ARC_PLACES.get(background, "STORY"))
	var action := str(beat["interaction"])
	var description := ""
	var label := "Continue"
	match action:
		"set_beam":
			description = "Joren points to the spot Haniel marked for the beam."
			label = "Help Joren set the beam"
		"inspect_table":
			description = "Haniel has finished her table and set it on the platform."
			label = "Back to Joren"
		"return_toren":
			description = "Haniel and Toren make their way through Cliffside."
			label = "Walk to Alric’s door"
		"buy_sculpture":
			description = "Haniel browses the rows of little sculptures, looking for something Asmodeus would like."
			label = "Buy the peacock-otter sculpture"
		"give_sculpture":
			description = "The cave is just ahead. Asmodeus is inside."
			label = "Bring the gift to Asmodeus"
		"enter_tower":
			description = "Azazel’s crimson flames fade. The ruined tower is within reach."
			label = "Enter the ruined tower"
	message.text = description if inspection.is_empty() else inspection
	if action == "inspect_table":
		_button("Inspect the table", _arc_interaction.bind(beat,
			"The wooden table wobbles a little when Haniel pats it."))
	if action == "buy_sculpture":
		_button("Inspect the shelves", _arc_interaction.bind(beat,
			"Little gnomes, dragons, waterfalls and flowers crowd the shelves. The peacock-otter catches Haniel’s eye."))
	_button(label, _arc_accept_interaction.bind(str(beat["arc_key"])))
	_button("Save and exit", _arc_bookmark_and_exit)


func _arc_accept_interaction(key: String) -> void:
	# A queued second click must not advance another event or repeat a purchase.
	if str(story_events[event_index].get("arc_key", "")) != key:
		return
	_advance_event()


func _arc_art(background: String, art_key: String = "") -> void:
	# Prefer a dedicated stage, otherwise curated reuse or a neutral location card.
	var stage := art_key if art_key != "" else background
	var texture := BackgroundPlatePolicy.texture("curated_chapters/arc1_continuation/" + stage + ".webp")
	if texture == null and stage != background:
		texture = BackgroundPlatePolicy.texture("curated_chapters/arc1_continuation/" + background + ".webp")
	if texture == null and ARC_BACKDROPS.has(background):
		texture = BackgroundPlatePolicy.texture(str(ARC_BACKDROPS[background]))
	if texture == null:
		if not arc_tints.has(background):
			var image := Image.create(16, 9, false, Image.FORMAT_RGB8)
			image.fill(ARC_TINTS.get(background, Color(0.040, 0.067, 0.081)))
			arc_tints[background] = ImageTexture.create_from_image(image)
		texture = arc_tints[background]
	scene_image.texture = texture
	scene_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	subheading.text = str(ARC_PLACES.get(background, "LOVE BEYOND"))


func _arc_scene_effect(effect: String) -> void:
	if arc_fx_tween != null and arc_fx_tween.is_valid():
		arc_fx_tween.kill()
	if not is_instance_valid(arc_fx) and effect != "":
		arc_fx = ColorRect.new()
		arc_fx.name = "ArcOneCinematicWash"
		arc_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var background := scene_image.get_parent()
		background.add_child(arc_fx)
		background.move_child(arc_fx, scene_image.get_index() + 1)
	if not is_instance_valid(arc_fx):
		return
	arc_fx.hide()
	if effect == "":
		return
	var colors := {
		"chains": Color(1.0, 0.75, 0.35, 0.21), "ice": Color(0.34, 0.55, 0.76, 0.25),
		"crimson": Color(0.86, 0.17, 0.25, 0.29), "gravity": Color(0.13, 0.07, 0.24, 0.36),
		"feathers": Color(0.10, 0.06, 0.15, 0.39), "white_fire": Color(1.0, 0.93, 0.78, 0.26),
	}
	if not colors.has(effect):
		return
	arc_fx.color = colors[effect]
	arc_fx.show()
	arc_fx_tween = create_tween()
	arc_fx_tween.tween_property(arc_fx, "color:a", 0.0, 0.48)
	arc_fx_tween.tween_callback(arc_fx.hide)
