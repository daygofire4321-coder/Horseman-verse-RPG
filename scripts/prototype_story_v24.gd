extends "res://scripts/prototype_story_v23.gd"
## Prototype 024: use a separate optional-combat budget and preserve authored fights.
const ARC_BALANCE = preload("res://scripts/core/arc_one_balance.gd")

var balance_region := "practice"


func _record_part(part: int) -> void:
	# Story milestones provide a minimum, never downgrade a higher-level save.
	ARC_BALANCE.apply_floor(save_data, maxi(part, _completed_story_part()))
	super._record_part(part)


func _party_load() -> void:
	# Backfill old saves lazily without a save format change or a full heal.
	ARC_BALANCE.apply_floor(save_data, _completed_story_part())
	super._party_load()


func _enter_interlude(id: String) -> void:
	_load_story_if_needed()
	ARC_BALANCE.apply_floor(save_data, _completed_story_part())
	super._enter_interlude(id)


func _battle_difficulty_with_progress(player_level: int = 1) -> Dictionary:
	return ARC_BALANCE.profile_for(selected_profile, _completed_story_part(), balance_region, player_level)


func _start_hunt() -> void:
	balance_region = "homestead" if _is_homestead_day() else "forest"
	super._start_hunt()
	balance_region = "practice"


func _start_outlaw_encounter(forced_id: String = "") -> void:
	balance_region = "cliffside"
	super._start_outlaw_encounter(forced_id)
	balance_region = "practice"
	if live_outlaw_active:
		live_outlaw_scenario["exp"] = ARC_BALANCE.patrol_reward(str(live_outlaw_scenario.get("id", "")),
			int(live_outlaw_scenario.get("exp", 15)))


func _daily_action_detail(id: String) -> Dictionary:
	var detail := super._daily_action_detail(id)
	if id == "train":
		detail["description"] = "Practice a technique with any unlocked character in this campaign."
	return detail


func _training_roster_intro() -> String:
	return "Pick any unlocked character. One session uses one action from this day’s routine."


func _training_roster_footer() -> String:
	return "%d actions remaining. Your party and current routine stay the same." % int(
		interlude_engine.state.get("actions_left", 0))


func _training_available_here() -> bool:
	# The shared scene can retain a Love Beyond routine while Blades is open.
	# A stale Love Beyond menu callback must not spend food or award training.
	return selected_campaign != "blades" and super._training_available_here()


func _open_training_menu() -> void:
	if not _training_available_here():
		return
	training_menu_version += 1
	_party_load()
	_training_load()
	var panel := _party_panel("TRAIN  •  LOVE BEYOND", _training_roster_intro())
	var summary := _front_label(panel, _training_roster_footer(), 15, UI_TEXT)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for id in party_engine.unlocked:
		var character: Dictionary = ContentStore.load_character(id)
		var label_name := str(character.get("name", id.capitalize()))
		var next: Dictionary = training_engine.next_move(id, _completed_story_part())
		var status := "No techniques remaining"
		if not next.is_empty():
			status = "%s (%d/%d)" % [str(next.get("name", "")), int(next.get("progress", 0)), int(next.get("points_required", 30))]
			if bool(next.get("locked", false)):
				status += " • Technique opens after Part %d" % int(next.get("unlock_after_part", 0))
		var choice := _front_button(panel, label_name + "  •  " + status,
			Callable(self, "_open_training_for").bind(id), 48.0)
		choice.name = "TrainSelect_" + id
	_front_button(panel, "BACK TO DAILY ROUTINE", _draw_interlude, 44.0)


func _training_target_allowed(id: String) -> bool:
	_party_load()
	return party_engine.is_unlocked(id)


func _training_back() -> void:
	_open_training_menu()


func _take_interlude_action(id: String) -> void:
	if id == "rest" and _completed_story_part() >= 6 and interlude_mode and interlude_engine != null \
			and interlude_engine.can_spend_action():
		for action in current_profile.get("actions", []):
			if str(action.get("id", "")) == "rest":
				_rest_active_companions()
				break
	super._take_interlude_action(id)


func _rest_active_companions() -> void:
	# Uses the same existing action, in the same save as the POV's rest.
	# Without this, Alric had no personal daily menu to recover his wounds.
	_party_load()
	var love: Dictionary = save_data["campaigns"]["love_beyond"]
	var progress: Dictionary = love.get("progression", {})
	var pov := str(current_profile.get("pov", "asmodeus"))
	for id in party_engine.active:
		if id.is_empty() or id == pov:
			continue
		var sheet: Dictionary = party_engine.sheet(id, save_data)
		var prior: Dictionary = progress.get(id, {})
		var maximum := int(sheet.get("max_hp", 1))
		prior["hp"] = mini(maximum, int(sheet.get("hp", maximum)) + 35)
		prior["max_hp"] = maximum
		progress[id] = prior
	love["progression"] = progress


func _draw_interlude() -> void:
	super._draw_interlude()
	if _completed_story_part() < 6:
		return
	var rest := frontend_body.find_child("Daily_action_rest", true, false) as Button
	if rest != null:
		rest.tooltip_text = "Restores up to 35 HP for the current lead and active companions. Costs one daily action."


func _start_battle(chosen: String, enemy_name: String) -> void:
	# Only the playable opening/quick duel uses this method. The bear
	# rescue and Cliffside story waves have separate entry points.
	var legacy := selected_profile
	selected_profile = ARC_BALANCE.first_duel_profile(legacy)
	super._start_battle(chosen, enemy_name)
	selected_profile = legacy


func _start_alley_wave(number: int, background_name: String) -> void:
	var legacy := selected_profile
	selected_profile = ARC_BALANCE.alley_profile(legacy, number)
	super._start_alley_wave(number, background_name)
	selected_profile = legacy


func _draw_alley() -> void:
	super._draw_alley()
	if alley_mode and wave_engine != null and int(wave_engine.wave) == 2:
		message.text += "\nOn even turns they target Alric. Guarding reduces the damage that turn."


func _update_boss_hud() -> void:
	super._update_boss_hud()
	if hunt_mode and duel != null and is_instance_valid(bear_hp_label):
		bear_hp_label.text = "LV %d  •  %s  %d / %d HP" % [
			int(duel.enemy_level), hunt_enemy_name.to_upper(), duel.enemy_hp, duel.enemy_max_hp]


func _draw_hunt() -> void:
	super._draw_hunt()
	if hunt_mode:
		_button("Retreat  •  No EXP", _retreat_balanced_hunt)


func _retreat_balanced_hunt() -> void:
	if not hunt_mode or duel == null:
		return
	interlude_engine.state["hp"] = maxi(1, int(duel.player_hp))
	hunt_mode = false
	boss_hud.hide()
	last_activity_text = "Returned to camp. Current HP is kept; no EXP was awarded."
	_save_interlude()
	_draw_interlude()


func _show_challenge_settings() -> void:
	var part := _completed_story_part()
	var content := _title_panel("CHALLENGE SETTINGS", "Adjust optional battles anytime. EXP is unchanged by difficulty.")
	var note := _front_label(content,
		"Story milestones keep allies at or above Lv %d. Old encounters stop scaling at their region’s ceiling. "
		% ARC_BALANCE.minimum_level(part) + "Fewer fighters reduce patrol pressure. Rest heals the active party before a tough fight.",
		14, UI_TEXT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for difficulty in difficulty_data.get("profiles", []):
		var legacy: Dictionary = difficulty
		var id := str(legacy.get("id", "normal"))
		var patrol := ARC_BALANCE.profile_for(legacy, part, "cliffside")
		var hunt := ARC_BALANCE.profile_for(legacy, part, "homestead" if part >= 9 else "forest")
		var patrol_level := EncounterBalance.target_level(int(patrol["story_part"]), patrol)
		var hunt_level := EncounterBalance.target_level(int(hunt["story_part"]), hunt)
		var marker := "  ✓ CURRENT" if str(selected_profile.get("id", "")) == id else ""
		var button := _front_button(content, "%s  •  PATROL LV %d  /  HUNT LV %d%s" % [
			str(legacy.get("name", id)).to_upper(), patrol_level, hunt_level, marker],
			Callable(self, "_choose_challenge_difficulty").bind(id), 51.0)
		button.name = "ChallengeMode_" + id
		var detail := _front_label(content,
			"Patrol HP %d%% / damage %d%%; hunt HP %d%% / damage %d%%." % [
				roundi(float(patrol["enemy_hp_multiplier"]) * 100.0),
				roundi(float(patrol["enemy_damage_multiplier"]) * 100.0),
				roundi(float(hunt["enemy_hp_multiplier"]) * 100.0),
				roundi(float(hunt["enemy_damage_multiplier"]) * 100.0)], 13, UI_ICE)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_front_button(content, "BACK TO ADVENTURE", _show_love_adventure, 43.0)
