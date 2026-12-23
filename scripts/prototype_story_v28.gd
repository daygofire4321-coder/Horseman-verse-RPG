extends "res://scripts/prototype_story_v27.gd"
## Optional encounters. The original six field stories and story saves remain compatible.
const Adventure = preload("res://scripts/core/field_adventure.gd")
const EpisodeZeroForms := preload("res://scripts/core/episode_zero_forms.gd")
const ADVENTURE_DATA := "res://data/exploration/love_beyond.json"
const BOND_CATALOG := "res://data/bonds/love_beyond.json"
const CLIFFSIDE_BOSS_DATA := "res://data/encounters/cliffside_wyvern.json"
const CLIFFSIDE_BOSS_ID := "cliffside_wyvern"
const CLIFFSIDE_BOSS_CHANCE := 5
const FIELD_BG := {"forest": "forest_clearing", "cliffside": "market_street", "homestead": "forest_camp"}
const AREA_BG := {"forest": "forest_clearing", "cliffside": "cliffside_alley", "homestead": "forest_camp"}

var adventure_data: Dictionary = {}
var adventure_battling := false
var adventure_feedback := ""
# The just-committed result is presentation only, never a saved reward.
var _adventure_receipt: Dictionary = {}


func _bond_profile(difficulty: Dictionary, practice := false, major := false) -> Dictionary:
	var profile := difficulty.duplicate(true)
	var eligible: Array = []
	var part := _completed_story_part()
	var flags: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {}).get("arc1_story_flags", {})
	for definition in ContentStore.read_dictionary(BOND_CATALOG).get("definitions", []):
		var required := str(definition.get("requires_story_flag", ""))
		if int(definition.get("unlock_after_part", 99)) <= part and (required.is_empty() or bool(flags.get(required, false))):
			eligible.append(definition)
	profile["bond_enabled"] = not eligible.is_empty()
	profile["bond_definitions"] = eligible
	profile["bond_practice"] = practice
	# The gauge starts empty in real outings. Acceleration in boss and
	# multi-wave fights applies to proactive actions, never the +10 block.
	profile["bond_gain_percent"] = 225 if major and not practice else 100
	return profile


func _battle_difficulty_with_progress(player_level: int = 1) -> Dictionary:
	var profile := super._battle_difficulty_with_progress(player_level)
	if balance_region in ["practice", "cliffside"]:
		return _bond_profile(profile, balance_region == "practice")
	return profile


func _load_adventures() -> void:
	if adventure_data.is_empty():
		adventure_data = ContentStore.read_dictionary(ADVENTURE_DATA)


func _adventure_read() -> Dictionary:
	return save_data.get("campaigns", {}).get("love_beyond", {}).get("adventures", {})


func _adventure_write(state: Dictionary) -> void:
	_arc_save_root()["adventures"] = state


func _party_for_outing() -> Array:
	_party_load()
	var present: Array = [str(current_profile.get("pov", "asmodeus"))]
	for id in party_engine.active:
		if id != "" and not present.has(id) and present.size() < 3:
			present.append(id)
	return present


func _present(requirement: Variant, present: Array) -> bool:
	var ids: Array = requirement if requirement is Array else [requirement]
	for id in ids:
		if str(id) == "" or present.has(id):
			return true
	return false


func _eligible_adventures() -> Array:
	_load_adventures()
	var present := _party_for_outing()
	var recent: Dictionary = _adventure_read().get("recent", {})
	var valid: Array = []
	for entry in adventure_data.get(_field_area(), []):
		var id := str(entry["id"])
		if not entry.has("rarity") or int(entry.get("min_part", 0)) > _completed_story_part():
			continue
		if not _present(entry.get("present", ""), present):
			continue
		if _field_outcomes().has(id) and not bool(entry.get("repeatable", false)):
			continue
		# Each repeatable named encounter can pay once per local day, per
		# location (not once per protagonist). See saved day serial below.
		if int(recent.get(id, -1)) == _outing_day():
			continue
		valid.append(entry)
	return valid


func _outing_day() -> int:
	return int(_adventure_read().get("day", 0))


func _ordinary_tomorrow() -> void:
	if interlude_mode and interlude_engine != null and not hunt_mode and not party_battle_active:
		var state := _adventure_read()
		state["day"] = _outing_day() + 1
		_adventure_write(state)
	super._ordinary_tomorrow()


func _discovered_adventure() -> Dictionary:
	var candidates := _eligible_adventures()
	var rng := RandomNumberGenerator.new()
	# A free preview cannot reroll: seed changes when time or actions change.
	rng.seed = hash([current_interlude_id, _outing_day(), int(interlude_engine.state["actions_left"])])
	return Adventure.choose(candidates, rng)


static func _cliffside_boss_roll(seed: int, day: int) -> int:
	# Shared across routes, POVs and reloads. Does not use the ordinary
	# discovery RNG or remaining actions.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, day, CLIFFSIDE_BOSS_ID])
	return rng.randi_range(0, 99)


func _cliffside_boss_offer() -> Dictionary:
	if _field_area() != "cliffside" or not _field_available(field_action):
		return {}
	var state := _adventure_read()
	if _field_outcomes().has(CLIFFSIDE_BOSS_ID) \
			or not state.get("outing", {}).is_empty() \
			or int(state.get("recent", {}).get(CLIFFSIDE_BOSS_ID, -1)) == _outing_day():
		return {}
	_party_load()
	if not party_engine.is_unlocked("joren"):
		return {}
	if not state.has("cliffside_boss_seed"):
		var previous := save_data.duplicate(true)
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		state["cliffside_boss_seed"] = rng.randi()
		_adventure_write(state)
		if not _save_interlude():
			save_data = previous
			return {}
	if _cliffside_boss_roll(int(state["cliffside_boss_seed"]), _outing_day()) >= CLIFFSIDE_BOSS_CHANCE:
		return {}
	return ContentStore.read_dictionary(CLIFFSIDE_BOSS_DATA)


func _available_followups() -> Array:
	_load_adventures()
	var state := _adventure_read()
	var followups: Dictionary = state.get("followups", {})
	var recent: Dictionary = state.get("recent", {})
	return adventure_data.get("followups", []).filter(func(entry):
		return entry["area"] == _field_area() and followups.get(entry["id"], "") == "pending" \
			and int(recent.get(entry["id"], -1)) != _outing_day())


func _pending_here() -> bool:
	return str(_adventure_read().get("outing", {}).get("routine", "")) == current_interlude_id and current_interlude_id != ""


func _draw_interlude() -> void:
	super._draw_interlude()
	if not _adventure_receipt.is_empty():
		_draw_adventure_receipt(_adventure_receipt)
		_adventure_receipt = {}
	if not interlude_mode or interlude_engine == null or (not _pending_here() and _available_followups().is_empty()):
		return
	var scroll := frontend_body.find_child("DailyActivitiesScroll", true, false) as ScrollContainer
	if scroll == null:
		return
	for id in ["explore", "explore_safely"]:
		var button := scroll.find_child("Daily_action_" + id, true, false) as Button
		if button != null:
			button.disabled = false
			button.tooltip_text = "A saved adventure or free follow-up is available."


func _draw_adventure_receipt(receipt: Dictionary) -> void:
	var header := frontend_body.find_child("DailyDashboardHeader", true, false) as PanelContainer
	if header == null:
		return
	var content := header.get_parent()
	var body := _daily_panel(content, "AdventureRewardCard",
		Color(0.104, 0.152, 0.168, 0.97), Color(0.45, 0.78, 0.67, 0.75), 11)
	var card := body.get_parent() as PanelContainer
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.move_child(card, header.get_index() + 1)
	var old_news := content.get_node_or_null("DailyLastActivityBubble") as Control
	if old_news != null:
		old_news.hide()  # Keep the outcome in one place, above the routine buttons.
	_daily_left_label(body, str(receipt["title"]), 16, DAILY_GOLD).name = "AdventureRewardTitle"
	for participant: Dictionary in receipt.get("participants", []):
		var row := "%s  +%d EXP" % [participant["name"], participant["xp"]]
		if int(participant["levels"]) > 0:
			row += "  •  Level up: %d → %d" % [participant["from_level"], participant["level"]]
		_daily_left_label(body, row, 14, DAILY_LILAC).name = "AdventureRewardXP_" + str(participant["id"])
	var resources: Array = receipt.get("resources", [])
	if not resources.is_empty():
		_daily_left_label(body, "  •  ".join(resources), 14, DAILY_MINT).name = "AdventureRewardResources"
	if last_activity_text != "":
		_daily_left_label(body, last_activity_text, 13, DAILY_TEXT).name = "AdventureRewardOutcome"


func _field_story_committed(title: String, resources: Array[String]) -> void:
	_adventure_receipt = {"title": title, "resources": resources}


func _take_interlude_action(id: String) -> void:
	if id in ["explore", "explore_safely"] and interlude_mode and interlude_engine != null 			and not hunt_mode and not party_battle_active and (_pending_here() or not _available_followups().is_empty()):
		_open_field_routes(id)
		return
	super._take_interlude_action(id)


func _open_field_routes(id: String) -> void:
	var panel: VBoxContainer
	var actions := _field_available(id)
	if actions or (interlude_mode and not hunt_mode and not party_battle_active):
		_set_area_background(FIELD_BG.get(_field_area(), "forest_camp"))
	if actions:
		super._open_field_routes(id)
		var cancel := frontend_body.find_child("FieldCancel", true, false) as Button
		if cancel == null:
			return
		panel = cancel.get_parent()
	elif interlude_mode and not hunt_mode and not party_battle_active and (_pending_here() or not _available_followups().is_empty()):
		field_action = id
		field_visit += 1
		panel = _party_panel("ADVENTURE JOURNAL", "Resume an outing or finish a follow-up without spending an action")
		_front_button(panel, "BACK TO DAILY ROUTINE", _draw_interlude, 48).name = "FieldCancel"
	else:
		return
	var row := panel.get_node("FieldCancel").get_index()
	if _pending_here():
		var resume := _front_button(panel, "RESUME SAVED OUTING", Callable(self, "_resume_field_battle").bind(field_visit), 52)
		resume.name = "AdventureResume"
		panel.move_child(resume, 2)
	elif actions:
		var boss := _cliffside_boss_offer()
		if not boss.is_empty():
			var alarm := _front_button(panel, str(boss["name"]) + "  •  " + str(boss["category"]),
				Callable(self, "_show_adventure_story").bind(field_visit, CLIFFSIDE_BOSS_ID), 52)
			alarm.name = "CliffsideWyvernDiscovery"
			panel.move_child(alarm, 2)
		var discovery := _discovered_adventure()
		if not discovery.is_empty():
			var scout := _front_button(panel, str(discovery["name"]) + "  •  " + str(discovery["category"]),
				Callable(self, "_show_adventure_story").bind(field_visit, str(discovery["id"])), 52)
			scout.name = "AdventureDiscovery"
			panel.move_child(scout, 2 if boss.is_empty() else 3)
	for followup in _available_followups():
		var f := _front_button(panel, str(followup["name"]) + "  •  FOLLOW-UP",
			Callable(self, "_show_adventure_story").bind(field_visit, str(followup["id"])), 48)
		f.name = "AdventureFollow_" + str(followup["id"])
		panel.move_child(f, mini(row, panel.get_child_count() - 2))
	if not adventure_feedback.is_empty():
		_field_note(panel, adventure_feedback)
		adventure_feedback = ""


func _select_adventure(id: String) -> Dictionary:
	if id == CLIFFSIDE_BOSS_ID:
		return _cliffside_boss_offer()
	for f in _available_followups():
		if str(f["id"]) == id:
			return f
	if _field_available(field_action):
		for entry in _eligible_adventures():
			if str(entry["id"]) == id:
				return entry
	return {}


func _show_adventure_story(ticket: int, key: String) -> void:
	if ticket != field_visit or not interlude_mode:
		return
	var entry := _select_adventure(key)
	if entry.is_empty():
		return
	field_visit += 1
	_set_area_background(FIELD_BG.get(_field_area(), "forest_camp"))
	var subtitle := "Follow-up  •  No action cost" if entry.has("area") else "Optional encounter  •  Choosing an outcome costs one action"
	if key == CLIFFSIDE_BOSS_ID:
		subtitle = "Optional boss  •  Fight for one action or leave for free"
	var panel := _party_panel(str(entry["name"]).to_upper(), subtitle)
	var pov := str(current_profile.get("pov", "asmodeus"))
	_field_note(panel, str(entry.get("intro_by_pov", {}).get(pov, entry["intro"])))
	var present := _party_for_outing()
	for choice in entry["choices"]:
		if not _present(choice.get("present", ""), present):
			continue
		var id := str(choice["id"])
		var title := str(choice["label"])
		if choice.has("battle"):
			title += "  •  COMBAT"
		var button := _front_button(panel, title, Callable(self, "_commit_adventure_choice").bind(field_visit, key, id), 54)
		button.name = "AdventureChoice_" + id
		var issue := _choice_problem(choice)
		if issue != "":
			button.disabled = true
			_field_note(panel, issue)
	_front_button(panel, "BACK WITHOUT SPENDING AN ACTION", Callable(self, "_open_field_routes").bind(field_action), 48).name = "AdventureBack"


func _choice_problem(choice: Dictionary) -> String:
	var pantry := HOUSEHOLD.read(save_data)
	if int(choice.get("supplies", 0)) < -int(interlude_engine.state["supplies"]):
		return "Not enough supplies."
	if int(choice.get("food", 0)) < -int(pantry["food"]):
		return "Not enough shared food."
	if bool(choice.get("meal", false)):
		if int(pantry["food"]) == 0:
			return "The pantry is empty."
		if int(pantry["hunger"]) == 0:
			return "The couple is already satisfied."
	if int(choice.get("gold", 0)) < 0:
		_economy_load()
		if economy_engine.wallet() < -int(choice["gold"]):
			return "Not enough gold."
	if choice.has("battle"):
		if not _adventure_read().get("outing", {}).is_empty():
			return "Finish or leave the saved outing before starting another battle."
		if int(interlude_engine.state["hp"]) <= 0:
			return "Rest before starting a battle."
	return ""


func _choice_result(choice: Dictionary, present: Array) -> String:
	var result := str(choice.get("result", ""))
	var reactions: Dictionary = choice.get("reaction", {})
	for id in present:
		if reactions.has(id):
			result += "\n" + str(reactions[id])
	return result


func _apply_field_rewards(choice: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var supplies := int(choice.get("supplies", 0))
	if supplies != 0:
		var before := int(interlude_engine.state["supplies"])
		interlude_engine.state["supplies"] = maxi(0, before + supplies)
		lines.append("%+d Supplies" % (int(interlude_engine.state["supplies"]) - before))
	var hp := int(choice.get("hp", 0))
	if hp != 0:
		var before := int(interlude_engine.state["hp"])
		interlude_engine.state["hp"] = clampi(before + hp, 1, int(interlude_engine.state["max_hp"]))
		var delta := int(interlude_engine.state["hp"]) - before
		lines.append("%+d HP" % delta if delta != 0 else "HP unchanged")
	var earn_food := int(choice.get("food", 0))
	if bool(choice.get("fish", false)):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_outing_day(), "fishing"])
		earn_food = rng.randi_range(0, 3)
		if earn_food == 0:
			lines.append("No fish bit today")
	if earn_food != 0 or bool(choice.get("meal", false)):
		var pantry := HOUSEHOLD.read(save_data)
		if bool(choice.get("meal", false)):
			if HOUSEHOLD.share_meal(pantry):
				lines.append("−1 Food (shared meal)")
		elif earn_food > 0:
			var stored := HOUSEHOLD.add_food(pantry, earn_food)
			lines.append("+%d Food" % stored if stored > 0 else "Pantry full")
		elif HOUSEHOLD.spend_food(pantry, -earn_food):
			lines.append("%d Food" % earn_food)
		HOUSEHOLD.write(save_data, pantry)
	var gold := int(choice.get("gold", 0))
	if gold != 0:
		_economy_load()
		var before: int = economy_engine.wallet()
		economy_engine.state["gold"] = maxi(0, before + gold)
		economy_engine.write_to(save_data)
		lines.append("%+d Gold" % (economy_engine.wallet() - before))
	return lines


func _record_adventure(entry: Dictionary, option: String, followup_key: String = "") -> void:
	var key := str(entry["id"])
	var state := _adventure_read()
	if entry.has("area"):
		var followups: Dictionary = state.get("followups", {})
		followups[key] = "done"
		state["followups"] = followups
	elif bool(entry.get("repeatable", false)):
		var recent: Dictionary = state.get("recent", {})
		recent[key] = _outing_day()
		state["recent"] = recent
	else:
		var outcomes := _field_outcomes()
		outcomes[key] = option
		_arc_save_root()["field_outcomes"] = outcomes
	if followup_key != "":
		var links: Dictionary = state.get("followups", {})
		if not links.has(followup_key):
			links[followup_key] = "pending"
		state["followups"] = links
	_adventure_write(state)


func _commit_adventure_choice(ticket: int, key: String, id: String) -> void:
	if ticket != field_visit or not interlude_mode or party_battle_active:
		return
	var entry := _select_adventure(key)
	if entry.is_empty():
		return
	var choice: Dictionary = {}
	var present := _party_for_outing()
	for candidate in entry["choices"]:
		if candidate["id"] == id and _present(candidate.get("present", ""), present):
			choice = candidate
			break
	if choice.is_empty() or _choice_problem(choice) != "":
		return
	field_visit += 1
	var previous := save_data.duplicate(true)
	var before: Dictionary = interlude_engine.snapshot()
	if key == CLIFFSIDE_BOSS_ID and id == "decline":
		var state := _adventure_read()
		var recent: Dictionary = state.get("recent", {})
		recent[key] = _outing_day()
		state["recent"] = recent
		_adventure_write(state)
		last_activity_text = _choice_result(choice, present)
		if not _save_interlude():
			save_data = previous
			interlude_engine.state = before
			last_activity_text = "Could not save the choice. No action or resource was spent."
		_draw_interlude()
		return
	if not entry.has("area"):
		interlude_engine.spend(field_action)
		interlude_engine.state["supplies"] = int(before["supplies"])
		interlude_engine.state["discovered"] = int(before["discovered"]) + 1
	if choice.has("battle"):
		_begin_adventure_battle(entry, choice, present, previous, before)
		return
	last_activity_text = _choice_result(choice, present)
	for context in entry.get("chapter_reactions", []):
		if _completed_story_part() >= int(context["part"]) and id != "avoid":
			last_activity_text += "\n" + str(context["text"])
	var rewards := _apply_field_rewards(choice)
	_record_adventure(entry, id, str(choice.get("followup", "")))
	if int(choice.get("ward", 0)) > 0:
		var state := _adventure_read()
		state["ward"] = int(choice["ward"])
		_adventure_write(state)
		rewards.append("Ward for the next optional battle")
	if not _save_interlude():
		save_data = previous
		interlude_engine.state = before
		last_activity_text = "Could not save the choice. No action or resource was spent."
	else:
		_adventure_receipt = {"title": entry["name"], "resources": rewards}
	_draw_interlude()


func _begin_adventure_battle(entry: Dictionary, choice: Dictionary, present: Array, previous: Dictionary, before: Dictionary) -> void:
	var state := _adventure_read()
	var area := _field_area()
	var spec: Dictionary = choice["battle"]
	var lead := str(current_profile.get("pov", "asmodeus"))
	var active := present.duplicate()
	var reserves: Array = []
	if bool(spec.get("single", false)):
		var highest := -1
		for id in present:
			var sheet: Dictionary = party_engine.sheet(id, save_data)
			if int(sheet["hp"]) > 0 and int(sheet["attack"]) > highest:
				highest = int(sheet["attack"])
				active = [id]
	else:
		for id in party_engine.unlocked:
			if not active.has(id):
				reserves.append(id)
	var cap := 5 if area == "forest" else 9
	var profile := ARC_BALANCE.profile_for(selected_profile, mini(_completed_story_part(), cap), "cliffside")
	profile["trained_tactics"] = true
	HOUSEHOLD.apply_profile(profile,HOUSEHOLD.read(save_data))
	if bool(spec.get("prey", false)):
		var hunting := ARC_BALANCE.profile_for(selected_profile, _completed_story_part(), "forest")
		profile["enemy_hp_multiplier"] = hunting["enemy_hp_multiplier"]
		profile["enemy_damage_multiplier"] = hunting["enemy_damage_multiplier"]
	var trip := {"routine": current_interlude_id, "region": area, "lead": lead, "name": entry["name"],
		"entry": {"id": entry["id"], "repeatable": entry.get("repeatable", false)},
		"choice": choice.duplicate(true), "phase": "battle", "wave": 0, "xp": {}, "profile": profile}
	if entry.has("area"):
		trip["entry"]["area"] = area
	var fight := _new_adventure_wave(trip, active, reserves, {})
	var ward := int(state.get("ward", 0))
	if str(spec.get("guard_with", "")) in present:
		ward = maxi(ward, 25)
	if ward > 0:
		for ally in fight.allies:
			ally["ward"] = ward
	state.erase("ward")
	fight.last_log = str(entry["intro"]) + (" Azazel has already warned the party where to stand." if str(spec.get("guard_with", "")) in present else "")
	trip["combat"] = Adventure.capture(fight)
	state["outing"] = trip
	_adventure_write(state)
	if not _save_interlude():
		save_data = previous
		interlude_engine.state = before
		last_activity_text = "Could not save the outing. No action was spent."
		_draw_interlude()
		return
	_display_adventure_battle(trip, fight)


func _new_adventure_wave(trip: Dictionary, active: Array, reserves: Array, carry_hp: Dictionary) -> RefCounted:
	var sheets := {}
	for id in active + reserves:
		var sheet: Dictionary = party_engine.sheet(id, save_data)
		if carry_hp.has(id):
			sheet["hp"] = int(carry_hp[id])
		elif id == trip["lead"]:
			sheet["hp"] = int(interlude_engine.state["hp"])
			sheet["max_hp"] = int(interlude_engine.state["max_hp"])
		sheets[id] = sheet
	var fight := PartyBattleEngine.new()
	var waves: Array = trip["choice"]["battle"]["waves"]
	var wave_index := int(trip["wave"])
	var encounter := str(trip["entry"]["id"])
	var major: bool = encounter == CLIFFSIDE_BOSS_ID or waves.size() >= 3
	# Only a new wave receives tuning. An in-progress save restores its actual
	# enemy stats, and the saved base profile never compounds the level offsets.
	var wave_profile := ARC_BALANCE.adventure_wave_profile(trip["profile"], encounter, wave_index, waves.size())
	fight.setup(active, reserves, sheets, waves[wave_index], _bond_profile(wave_profile, false, major))
	return fight


func _display_adventure_battle(trip: Dictionary, fight: RefCounted) -> void:
	adventure_battling = true
	party_battle = fight
	party_battle_area = "market_street" if trip["entry"]["id"] == CLIFFSIDE_BOSS_ID else AREA_BG.get(trip["region"], "forest_clearing")
	live_outlaw_scenario = {"title": "%s  •  Wave %d of %d" % [
		trip["name"], int(trip["wave"]) + 1, trip["choice"]["battle"]["waves"].size()]}
	live_outlaw_active = true
	live_outlaw_resolved = false
	party_battle_active = true
	_party_battle_draw()


func _resume_field_battle(ticket: int) -> void:
	if ticket != field_visit or not _pending_here() or adventure_battling:
		return
	field_visit += 1
	var trip: Dictionary = _adventure_read()["outing"]
	if trip["phase"] == "between":
		_adventure_break(trip)
	else:
		var fight := PartyBattleEngine.new()
		Adventure.restore(fight, trip["combat"])
		_display_adventure_battle(trip, fight)


func _adventure_break(trip: Dictionary) -> void:
	field_visit += 1
	var cleared := int(trip["wave"]) + 1
	var total: int = trip["choice"]["battle"]["waves"].size()
	var panel := _party_panel(str(trip["name"]).to_upper(), "Wave %d of %d cleared" % [cleared, total])
	var progress := _daily_panel(panel, "AdventureWaveProgress",
		Color(0.104, 0.152, 0.168, 0.97), Color(0.45, 0.78, 0.67, 0.58), 10)
	_daily_left_label(progress, "Rewards pending  •  Clear all %d waves to claim EXP and the cache." % total, 14, DAILY_GOLD).name = "AdventureRewardsPending"
	_daily_left_label(progress, "Your wounds and used items are saved. Withdrawing forfeits the rewards.", 13, DAILY_TEXT)
	if adventure_feedback != "":
		_field_note(panel, adventure_feedback)
		adventure_feedback = ""
	_front_button(panel, "CONTINUE TO NEXT WAVE  •  NO EXTRA ACTION", Callable(self, "_next_adventure_wave").bind(field_visit), 52).name = "AdventureNextWave"
	_front_button(panel, "RETURN TO ROUTINE  •  RESUME LATER", _draw_interlude, 48).name = "AdventurePause"
	_front_button(panel, "WITHDRAW FROM THE OUTING", Callable(self, "_withdraw_between").bind(field_visit), 48).name = "AdventureWithdraw"


func _next_adventure_wave(ticket: int) -> void:
	if ticket != field_visit or not _pending_here() or adventure_battling:
		return
	var trip: Dictionary = _adventure_read()["outing"]
	if trip["phase"] != "between":
		return
	field_visit += 1
	var previous := save_data.duplicate(true)
	var before: Dictionary = interlude_engine.snapshot()
	var active: Array = []
	var reserves: Array = []
	var hp := {}
	for key in ["allies", "reserves"]:
		for unit in trip["combat"][key]:
			var id := str(unit["id"])
			hp[id] = int(unit["hp"])
			if key == "allies":
				active.append(id)
			else:
				reserves.append(id)
	_party_load()
	trip["wave"] = int(trip["wave"]) + 1
	trip["phase"] = "battle"
	var fight := _new_adventure_wave(trip, active, reserves, hp)
	# A multi-wave encounter is one outing: reserve the gauge and the
	# once-per-pair limit, not transient turn spending or ally protection.
	fight.bond_gauges.merge(trip["combat"].get("bond_gauges", {}), true)
	fight.bond_used.merge(trip["combat"].get("bond_used", {}), true)
	for old_bond: Dictionary in trip["combat"].get("bond_definitions", []):
		if old_bond.get("id","") == "guardian_of_the_heavens" and old_bond.get("guardian_fielded",false):
			fight._guardian_field_mode(true)
	fight.last_log = "The next wave arrives. The party keeps its current HP and supplies."
	trip["combat"] = Adventure.capture(fight)
	if not _save_interlude():
		save_data = previous
		interlude_engine.state = before
		adventure_feedback = "Could not save the next wave. The last checkpoint is unchanged."
		_adventure_break(_adventure_read()["outing"])
		return
	_display_adventure_battle(trip, fight)


func _withdraw_between(ticket: int) -> void:
	if ticket != field_visit or not _pending_here() or adventure_battling:
		return
	var trip: Dictionary = _adventure_read()["outing"]
	if trip["phase"] != "between":
		return
	field_visit += 1
	var fight := PartyBattleEngine.new()
	Adventure.restore(fight, trip["combat"])
	var previous := save_data.duplicate(true)
	var before: Dictionary = interlude_engine.snapshot()
	var receipt := _settle_adventure(trip, fight, "retreated")
	if not _save_interlude():
		save_data = previous
		interlude_engine.state = before
		adventure_feedback = "Could not save the withdrawal. The checkpoint is still available."
		_adventure_break(_adventure_read()["outing"])
		return
	_adventure_receipt = receipt
	_draw_interlude()


func _keep_adventure_wounds(trip: Dictionary, fight: RefCounted) -> void:
	var love := _arc_save_root()
	var progress: Dictionary = love.get("progression", {})
	for unit in fight.allies + fight.reserves:
		var id := str(unit["id"])
		var hp := maxi(1, int(unit["hp"]))
		if id == trip["lead"]:
			interlude_engine.state["hp"] = hp
		else:
			var stats: Dictionary = progress.get(id, {})
			stats["hp"] = hp
			stats["max_hp"] = int(unit["max_hp"])
			progress[id] = stats
	love["progression"] = progress


func _accumulate_wave_xp(trip: Dictionary, fight: RefCounted) -> void:
	var payout: Variant = trip["choice"]["battle"].get("xp", 0)
	var amount := int(payout[int(trip["wave"])]) if payout is Array else int(payout)
	for id in fight.participated:
		var xp: Dictionary = trip["xp"]
		xp[id] = int(xp.get(id, 0)) + amount


func _settle_adventure(trip: Dictionary, fight: RefCounted, outcome: String) -> Dictionary:
	_keep_adventure_wounds(trip, fight)
	var choice: Dictionary = trip["choice"]
	var state := _adventure_read()
	state.erase("outing")
	_adventure_write(state)
	if outcome == "won":
		var details := _apply_field_rewards(choice["battle"])
		var reward_item := str(choice["battle"].get("reward_item", ""))
		if not reward_item.is_empty():
			# Stage the item in the same transaction as XP, gold and completion.
			var inventory := InventoryEngine.new()
			inventory.begin(save_data, ContentStore.read_dictionary(ITEM_CATALOG))
			if inventory.add_to_backpack(reward_item):
				inventory.write_to(save_data)
				details.append("+1 %s" % inventory.name_of(reward_item))
		var progress: Dictionary = _arc_save_root().get("progression", {})
		var participants: Array[Dictionary] = []
		for key in trip["xp"]:
			var gained := int(trip["xp"][key])
			var current: Dictionary = interlude_engine.state if key == trip["lead"] else progress.get(key, {})
			var old_level := int(current.get("level", 1))
			var grant: Dictionary = CharacterLeveling.grant_xp(current, gained)
			if key == trip["lead"]:
				interlude_engine.state = grant["progress"]
			else:
				progress[key] = grant["progress"]
			var fighter := ContentStore.load_character(str(key))
			participants.append({"id": key, "name": PartyEngine.display_name(str(key),save_data) if key=="household_wyvern" else fighter.get("name", str(key).capitalize()), "xp": gained,
				"from_level": old_level, "level": grant["progress"]["level"], "levels": grant["levels"]})
		_arc_save_root()["progression"] = progress
		_record_adventure(trip["entry"], str(choice["id"]), str(choice.get("followup", "")))
		last_activity_text = str(choice["battle"].get("victory", choice.get("result", "The party wins the outing.")))
		return {"title": "%s cleared" % trip["name"], "participants": participants, "resources": details}
	# A failed outing cannot immediately reroll that event. It can be
	# attempted on a later day. A pending delivery is still deliverable.
	var recent: Dictionary = state.get("recent", {})
	recent[trip["entry"]["id"]] = _outing_day()
	state["recent"] = recent
	_adventure_write(state)
	last_activity_text = "Wounds and items used are kept. No cache or EXP was awarded."
	return {"title": "Outing withdrawn" if outcome == "retreated" else "Outing failed"}


func _close_adventure_battle() -> void:
	adventure_battling = false
	party_battle_active = false
	live_outlaw_active = false
	live_outlaw_resolved = true
	live_outlaw_scenario = {}
	party_battle = null


func _persist_adventure_turn(previous: Dictionary, before: Dictionary, old_fight: Dictionary, retreated: bool = false) -> bool:
	var trip: Dictionary = _adventure_read()["outing"]
	var won: bool = party_battle.finished and party_battle.victory and not retreated
	var done: bool = party_battle.finished or retreated
	var receipt: Dictionary = {}
	var between: bool = won and int(trip["wave"]) + 1 < trip["choice"]["battle"]["waves"].size()
	if won:
		_accumulate_wave_xp(trip, party_battle)
	if between:
		trip["phase"] = "between"
		trip["combat"] = Adventure.capture(party_battle)
		_keep_adventure_wounds(trip, party_battle)
	elif done:
		receipt = _settle_adventure(trip, party_battle, "won" if won else ("retreated" if retreated else "lost"))
	else:
		trip["combat"] = Adventure.capture(party_battle)
	if not _save_interlude():
		save_data = previous
		interlude_engine.state = before
		Adventure.restore(party_battle, old_fight)
		party_battle.last_log = "Could not save the turn. Nothing was spent. Try again when saving is available."
		_party_battle_draw()
		return false
	if done:
		_close_adventure_battle()
		if between:
			_adventure_break(trip)
		else:
			_adventure_receipt = receipt
			_draw_interlude()
	else:
		_party_battle_draw()
	return true


func _do_adventure_turn(kind: String, action: Variant, target: int) -> bool:
	if not adventure_battling or party_battle == null or party_battle.finished:
		return false
	var previous := save_data.duplicate(true)
	var before: Dictionary = interlude_engine.snapshot()
	var old_fight := Adventure.capture(party_battle)
	var result: Dictionary
	match kind:
		"move":
			result = party_battle.use_move(str(action), target)
		"bond":
			result = party_battle.use_bond(str(action), target)
		"guard_ally":
			result = party_battle.guard_ally(target)
		"switch":
			result = party_battle.switch_with_reserve(str(action))
		"item":
			var actor: Dictionary = party_battle.current_actor()
			var items: Array = actor.get("items", [])
			var slot := int(action)
			var id := str(items[slot].get("id", "")) if slot >= 0 and slot < items.size() else ""
			result = party_battle.use_food(slot, target)
			if bool(result.get("ok", false)):
				_inventory_load()
				if not inventory_engine.consume_battle_food(str(actor["id"]), slot, id, party_engine.unlocked):
					Adventure.restore(party_battle, old_fight)
					result = {"ok": false, "message": "That supply is no longer in this slot."}
				else:
					inventory_engine.write_to(save_data)
	if not bool(result.get("ok", false)):
		party_battle.last_log = str(result.get("message", "That action is unavailable."))
		_party_battle_draw()
		return false
	var visual := _combat_hp_snapshot()
	for group in ["allies", "enemies"]:
		visual[group] = old_fight[group]
	var committed := _persist_adventure_turn(previous, before, old_fight)
	if committed and kind != "bond":
		_combat_animate_changes(visual)
	return committed


func _party_battle_use(move_id: String, target_index: int) -> void:
	if adventure_battling:
		_do_adventure_turn("move", move_id, target_index)
	else:
		super._party_battle_use(move_id, target_index)


func _party_battle_use_food(slot_index: int, target_index: int) -> void:
	if adventure_battling:
		_do_adventure_turn("item", slot_index, target_index)
	else:
		super._party_battle_use_food(slot_index, target_index)


func _party_battle_switch(reserve_id: String) -> void:
	if adventure_battling:
		_do_adventure_turn("switch", reserve_id, -1)
	else:
		super._party_battle_switch(reserve_id)


func _finish_outlaw_encounter(retreated: bool) -> void:
	if adventure_battling:
		_persist_adventure_turn(save_data.duplicate(true), interlude_engine.snapshot(), Adventure.capture(party_battle), retreated)
	else:
		super._finish_outlaw_encounter(retreated)


func _start_outlaw_encounter(forced_id: String = "") -> void:
	super._start_outlaw_encounter(forced_id)
	if not live_outlaw_active or party_battle == null or adventure_battling:
		return
	var state := _adventure_read()
	var ward := int(state.get("ward", 0))
	if ward <= 0:
		return
	state.erase("ward")
	_adventure_write(state)
	if _save_interlude():
		for ally in party_battle.allies:
			ally["ward"] = ward
		party_battle.last_log += " The shrine's ward protects the party through the first enemy turn."
		_party_battle_draw()
	else:
		state["ward"] = ward


func _party_battle_select_arena() -> void:
	super._party_battle_select_arena()
	if _completed_story_part() < 16:
		return
	var scroll := frontend_body.find_child("PartyPanelScroll", true, false) as ScrollContainer
	if scroll == null or scroll.get_child_count() == 0:
		return
	var content := scroll.get_child(0).get_child(0) as VBoxContainer
	var back_index := content.get_child_count() - 1
	var trial := _front_button(content, "AZRAEL'S GRAVITY TRIAL", _start_azrael_boss_trial, 52)
	trial.name = "AzraelPractice"
	content.move_child(trial, back_index)
	if EpisodeZeroForms.unlocked(_completed_story_part()):
		var full_power := _front_button(content, "EPISODE 0  ·  FULL POWER PRACTICE", _episode_zero_form_select, 52)
		full_power.name = "FullPowerPractice"
		content.move_child(full_power, back_index + 1)


func _episode_zero_form_select() -> void:
	if not EpisodeZeroForms.unlocked(_completed_story_part()):
		return
	var content := _title_panel("EPISODE 0  ·  FULL POWER",
		"Arc One clear reward. Non-canon practice; no save or EXP changes.")
	_front_button(content, "Both · Full Power", _episode_zero_arena_select.bind("both"), 47).name = "FullPowerLineup_both"
	_front_button(content, "Asmodeus · Full Power", _episode_zero_arena_select.bind("asmodeus"), 47).name = "FullPowerLineup_asmodeus"
	_front_button(content, "Haniel · Full Power", _episode_zero_arena_select.bind("haniel"), 47).name = "FullPowerLineup_haniel"
	_front_button(content, "Back to Practice", _party_battle_select_arena, 44)


func _episode_zero_arena_select(selection: String) -> void:
	var lineup := EpisodeZeroForms.lineup(selection, _completed_story_part())
	if lineup.is_empty():
		return
	var label: String = {
		"both": "Both fighters at full power.",
		"asmodeus": "Full Power Asmodeus and Survival Arc Haniel.",
		"haniel": "Survival Arc Asmodeus and Full Power Haniel.",
	}.get(selection, "")
	var content := _title_panel("CHOOSE A PRACTICE BATTLE", label)
	_front_button(content, "Woodland Skirmish · Boar and Wolf",
		_start_episode_zero_practice.bind(selection, "forest_clearing"), 52).name = "FullPowerArena_forest_clearing"
	_front_button(content, "Cliffside Gauntlet · Veteran Bandits",
		_start_episode_zero_practice.bind(selection, "cliffside_alley"), 52).name = "FullPowerArena_cliffside_alley"
	_front_button(content, "Back to Form Select", _episode_zero_form_select, 44)


func _start_episode_zero_practice(selection: String, area: String) -> void:
	var part := _completed_story_part()
	var lineup := EpisodeZeroForms.lineup(selection, part)
	if lineup.is_empty() or area not in ["forest_clearing", "cliffside_alley"]:
		return
	# Normal party loading may apply legacy story floor migrations. Work on
	# a copy here so entering this extra mode has no campaign side effects.
	var practice_save := save_data.duplicate(true)
	ARC_BALANCE.apply_floor(practice_save, part)
	var roster := PartyEngine.new()
	roster.begin(practice_save, ContentStore.read_dictionary(PARTY_CONFIG_PATH))
	var sheets := {}
	for id: String in lineup:
		var sheet: Dictionary = EpisodeZeroForms.sheet(id, part) if EpisodeZeroForms.is_full_power(id) else roster.sheet(id, practice_save)
		if sheet.is_empty():
			return
		# Long form names remain in Collection. Show the short fighter name
		# above each HP bar; the practice context and aura identify the form.
		if EpisodeZeroForms.is_full_power(id):
			sheet["name"] = EpisodeZeroForms.base_form(id).capitalize()
		sheet["hp"] = sheet["max_hp"]
		sheets[id] = sheet
	var opponents := ["bandit_heavy", "bandit_veteran"] if area == "cliffside_alley" else ["wild_boar", "gray_wolf"]
	var profile := ARC_BALANCE.profile_for(selected_profile, part, "practice", 9)
	profile["trained_tactics"] = true
	var battle := PartyBattleEngine.new()
	# No reserves here: the alternate form and its Survival counterpart
	# can never appear on the same team, even through the Switch tab.
	battle.setup(lineup, [], sheets, opponents, profile)
	battle.set_meta(&"episode_zero_selection", selection)
	battle.last_log = "Episode 0 · Full Power practice. No rewards or campaign changes."
	party_battle = battle
	party_battle_area = area
	party_battle_active = true
	_party_battle_draw()


func _battle_panel(title_text: String) -> VBoxContainer:
	var content := super._battle_panel(title_text)
	if party_battle != null and party_battle.has_meta(&"episode_zero_selection"):
		var badge := content.get_node_or_null("CombatContext") as Label
		if badge != null:
			badge.text = "EPISODE 0  ·  FULL POWER PRACTICE"
	return content


func _party_battle_retry() -> void:
	if party_battle != null and party_battle.has_meta(&"episode_zero_selection"):
		_start_episode_zero_practice(str(party_battle.get_meta(&"episode_zero_selection")), party_battle_area)
		return
	super._party_battle_retry()


func _start_azrael_boss_trial() -> void:
	if _completed_story_part() < 16:
		return
	_party_load()
	var sheets := {}
	var active: Array = []
	var reserves: Array = []
	for id in party_engine.unlocked:
		if id == "azrael":
			continue
		var sheet: Dictionary = party_engine.sheet(id, save_data)
		sheet["hp"] = sheet["max_hp"]
		sheets[id] = sheet
	for id in party_engine.active:
		if sheets.has(id):
			active.append(id)
	for id in sheets:
		if not active.has(id):
			if active.size() < party_engine.member_count():
				active.append(id)
			else:
				reserves.append(id)
	var profile := ARC_BALANCE.profile_for(selected_profile, 9, "practice")
	profile["trained_tactics"] = true
	party_battle = PartyBattleEngine.new()
	party_battle.setup(active, reserves, sheets, ["azrael_trial"], _bond_profile(profile, true))
	party_battle_area = "thundercloud"
	party_battle_active = true
	party_battle.last_log = "A non-canon sparring bout. Azrael gathers gravity before striking."
	_party_battle_draw()


func _show_love_adventure() -> void:
	super._show_love_adventure()
	if _completed_story_part() < 6:
		return
	var town := frontend_body.find_child("LoveCliffside", true, false) as Button
	if town == null:
		return
	var panel := town.get_parent()
	var forest := _front_button(panel, "FOREST ROAD  •  WALK THE TRAILS", _forest_road_selector, 48)
	forest.name = "LoveForestRoad"
	panel.move_child(forest, town.get_index() + 1)


func _forest_road_selector() -> void:
	if _completed_story_part() < 6:
		return
	var panel := _party_panel("THE FOREST ROAD", "Free travel  •  Explore and revisit the trails outside Cliffside")
	for id in ["asmodeus", "haniel"]:
		_front_button(panel, "WALK WITH " + id.to_upper(), Callable(self, "_enter_forest_road").bind(id), 50)
	_front_button(panel, "BACK TO ADVENTURE", _show_love_adventure, 48)


func _enter_forest_road(id: String) -> void:
	if _completed_story_part() >= 6 and id in ["asmodeus", "haniel"]:
		_enter_interlude("forest_trails_" + id)


func _save_interlude() -> bool:
	if not current_interlude_id.begins_with("forest_trails_") or interlude_engine == null:
		return super._save_interlude()
	var love := _arc_save_root()
	var interludes: Dictionary = love.get("interludes", {})
	interludes[current_interlude_id] = interlude_engine.snapshot()
	love["interludes"] = interludes
	var progress: Dictionary = love.get("progression", {})
	var id := str(current_profile["pov"])
	var record: Dictionary = progress.get(id, {})
	record.merge(interlude_engine.progression(), true)
	progress[id] = record
	love["progression"] = progress
	return _inventory_persist()


func _bedtime_question() -> void:
	if not current_interlude_id.begins_with("forest_trails_"):
		super._bedtime_question()
		return
	var panel := _party_panel("EVENING ON THE FOREST ROAD", "Stay another day or return to your Adventure menu")
	_front_button(panel, "AN ORDINARY DAY", _ordinary_tomorrow, 52)
	_front_button(panel, "BACK TO ADVENTURE", _show_love_adventure, 48)
	_front_button(panel, "BACK TO TODAY'S ROUTINE", _draw_interlude, 48)
