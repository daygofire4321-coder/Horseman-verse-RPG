extends RefCounted
## Arc One optional tuning; never apply this profile to scripted battles.
const DATA = preload("res://scripts/core/content_store.gd")
const CURVE = preload("res://scripts/core/character_leveling.gd")
const ROSTER = preload("res://scripts/core/party_engine.gd")
const BALANCE_PATH := "res://data/arc1_balance.json"
const ROSTER_PATH := "res://data/party/love_beyond.json"


static func config() -> Dictionary:
	return DATA.read_dictionary(BALANCE_PATH)


static func minimum_level(part: int) -> int:
	var result := 1
	var floors: Dictionary = config().get("minimum_levels", {})
	for threshold in floors:
		if part >= int(threshold):
			result = maxi(result, int(floors[threshold]))
	return result


static func profile_for(base: Dictionary, part: int, region: String, player_level: int = 1) -> Dictionary:
	var result := base.duplicate(true)
	var tuning := config()
	var modes: Dictionary = tuning["modes"]
	var mode: Dictionary = modes.get(str(base.get("id", "normal")), modes["normal"])
	var cap := int(tuning["regions"].get(region, 9))
	var hunt := region in ["forest", "homestead"]
	result.merge({
		"story_part": clampi(part, 0, cap),
		"player_level": maxi(1, player_level),
		"level_offset": mode["level_offset"],
		"enemy_hp_multiplier": mode["hunt_hp"] if hunt else mode["hp"],
		"enemy_damage_multiplier": mode["hunt_damage"] if hunt else mode["damage"],
		"hp_per_level": 5 if hunt else 8,
		"damage_per_level": 1 if hunt else 2,
		"armor_divisor": 2 if hunt else 1,
		"balanced_hunt": hunt,
		"track_participation": region == "cliffside",
	}, true)
	if region == "cliffside":
		result["party_budgets"] = tuning["cliffside_party_budgets"]
	return result


static func adventure_wave_profile(base: Dictionary, encounter_id: String, wave: int, total: int) -> Dictionary:
	var result := base.duplicate(true)
	var change := 0
	if encounter_id == "cliffside_wyvern":
		change = 2
	elif encounter_id == "bandit_encampment" and total >= 3:
		if wave == 0:
			change = -1
		elif wave == total - 1 and str(base.get("id", "normal")) in ["story", "normal"]:
			change = 1
	if change != 0:
		result["level_offset"] = int(result.get("level_offset", -1)) + change
	return result


static func first_duel_profile(base: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	var modes: Dictionary = config()["duel_modes"]
	var mode: Dictionary = modes.get(str(base.get("id", "normal")), modes["normal"])
	result["enemy_hp_multiplier"] = mode["hp"]
	result["enemy_damage_multiplier"] = mode["damage"]
	return result


static func alley_profile(base: Dictionary, wave: int) -> Dictionary:
	if wave != 2 or str(base.get("id", "")) != "nightmare":
		return base
	var result := base.duplicate(true)
	var budget: Dictionary = config()["injured_alric_wave"]
	result["enemy_hp_multiplier"] = budget["hp"]
	result["enemy_damage_multiplier"] = budget["damage"]
	return result


static func patrol_reward(encounter_id: String, authored: int) -> int:
	return int(config().get("patrol_exp", {}).get(encounter_id, authored))


static func apply_floor(save: Dictionary, part: int) -> void:
	var floor_level := minimum_level(part)
	if floor_level <= 1:
		return
	var campaigns: Dictionary = save.get("campaigns", {})
	var love: Dictionary = campaigns.get("love_beyond", {})
	var progress: Dictionary = love.get("progression", {})
	var roster: Dictionary = DATA.read_dictionary(ROSTER_PATH).get("characters", {})
	for id in roster:
		if not ROSTER.entry_unlocked(roster[id], part, ROSTER.story_flags(love)):
			continue
		var previous: Dictionary = progress.get(id, {})
		if id=="household_wyvern" and previous.is_empty():
			previous = {"level":5,"xp":0,"hp":148,"max_hp":148}
			progress[id]=previous
		if previous.is_empty():
			# Older imported saves may only have a location snapshot.
			var stages: Dictionary = love.get("interludes", {})
			var profiles: Array = DATA.read_dictionary("res://data/interludes/love_beyond.json").get("stages", [])
			for profile in profiles:
				if str(profile.get("pov", "")) != id:
					continue
				var snapshot: Dictionary = stages.get(str(profile.get("id", "")), {})
				if not snapshot.is_empty() and (int(snapshot.get("level", 1)) > int(previous.get("level", 0))
					or (snapshot.get("level", 1) == previous.get("level", 0) and int(snapshot.get("xp", 0)) > int(previous.get("xp", 0)))):
					previous = {}
					for key in ["level", "xp", "hp", "max_hp", "supplies"]:
						if snapshot.has(key):
							previous[key] = snapshot[key]
			if not previous.is_empty():
				progress[id] = previous
		if int(previous.get("level", 1)) >= floor_level:
			continue
		var base_hp := int(DATA.load_character(id).get("max_hp", 100))
		progress[id] = CURVE.raise_to_floor(previous, floor_level, base_hp)["progress"]
	love["progression"] = progress
	campaigns["love_beyond"] = love
	save["campaigns"] = campaigns
