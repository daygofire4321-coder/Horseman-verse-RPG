extends RefCounted
## The first Guard Station contract. Save records are campaign-local and
## never grant loot before a successful battle transaction.
const Store := preload("res://scripts/core/content_store.gd")
const DATA := "res://data/quests/cliffside_bounties.json"
const ID := "quiet_deaths"

static func definition() -> Dictionary:
	for quest: Dictionary in Store.read_dictionary(DATA).get("quests", []):
		if quest.get("id") == ID:
			return quest
	return {}

static func read(save: Dictionary) -> Dictionary:
	var raw: Variant = save.get("campaigns", {}).get("love_beyond", {}).get("guard_bounties", {}).get(ID, {})
	return raw.duplicate(true) if raw is Dictionary else {}

static func put(save: Dictionary, record: Dictionary) -> void:
	var love: Dictionary = save.get_or_add("campaigns", {}).get_or_add("love_beyond", {})
	love.get_or_add("guard_bounties", {})[ID] = record.duplicate(true)

static func comment(quest: Dictionary, party: Array, context: String, salt: String) -> Dictionary:
	var choices: Array[String] = []
	for id in party:
		if quest.get("companions", {}).has(str(id)):
			choices.append(str(id))
	if choices.is_empty():
		return {}
	# Stable variety per scene and party: no rerolling or absent speakers.
	var id := choices[posmod(hash(salt + "|" + "|".join(choices)), choices.size())]
	var entry: Dictionary = quest.companions[id]
	return {"speaker": id.capitalize() + (" (signing)" if id == "haniel" else ""),
		"id": id, "expression": entry.get("expression", "neutral"),
		"text": str(entry.get(context, "")).trim_prefix("(signing) ")}

static func profile(difficulty: Dictionary) -> Dictionary:
	# Fixed recommended target; later levels help, never raise this bounty.
	var out := difficulty.duplicate(true)
	out["story_part"] = 15
	out["trained_tactics"] = true
	out["track_participation"] = true
	out["party_budgets"] = {"1":{"hp":0.50,"damage":0.72}, "2":{"hp":0.78,"damage":0.88}}
	return out

static func recommended(difficulty: Dictionary) -> int:
	return clampi(6 + int(difficulty.get("level_offset", -1)), 1, 40)

static func mercy_eligible(record: Dictionary) -> bool:
	return record.get("response") == "strength" and record.get("loyalty") == "protect"
