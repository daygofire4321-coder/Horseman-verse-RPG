extends RefCounted
const Store := preload("res://scripts/core/content_store.gd")
const DATA := "res://data/encounters/tactical_intel.json"
const KEY := "enemy_intel"

static func profile(id: String) -> Dictionary:
	return Store.read_dictionary(DATA).get("profiles", {}).get(id, {}).duplicate(true)

static func records(data: Dictionary) -> Dictionary:
	var raw: Variant = data.get("campaigns", {}).get("love_beyond", {}).get(KEY, {})
	return raw if raw is Dictionary else {}

static func record(data: Dictionary, foes: Array) -> bool:
	var love: Dictionary = data.get_or_add("campaigns", {}).get_or_add("love_beyond", {})
	if not love.get(KEY, {}) is Dictionary:
		love[KEY] = {}
	var ledger: Dictionary = love.get_or_add(KEY, {})
	var changed := false
	for foe: Dictionary in foes:
		var id := str(foe.get("id", ""))
		if not id.is_valid_filename() or ledger.has(id) or profile(id).is_empty():
			continue
		var source := Store.load_character(id)
		if source.is_empty():
			continue
		ledger[id] = true
		changed = true
	return changed

static func note(foe: Dictionary) -> String:
	var id := str(foe.get("id", ""))
	var row := profile(id)
	if foe.has("tactical_profile"):
		return str(row.get("hint", ""))
	match id:
		"cliffside_wyvern":
			return "Guard the marked dive. All attacks hit harder while grounded."
		"bandit_dagger", "forest_lynx":
			return "Fast enemy. Focus your attacks to limit retaliation."
		"bandit_shield":
			return "Shielded attacker. Piercing attacks ignore armor when learned."
		"bandit_heavy":
			return "Heavy attacker. Piercing moves ignore armor when learned."
	return str(row.get("hint", "Focus attacks and guard when needed."))

static func known_ids(data: Dictionary) -> Array:
	var result: Array = []
	for id in records(data):
		if records(data)[id] == true and str(id).is_valid_filename() and not profile(str(id)).is_empty():
			result.append(str(id))
	result.sort()
	return result
