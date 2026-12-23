extends RefCounted
## Optional conversation ledger. No affinity points or resource charges.
const Store := preload("res://scripts/core/content_store.gd")
const Household := preload("res://scripts/core/household_food.gd")
const DATA := "res://data/conversations/love_beyond.json"
static func rows() -> Array:
	return Store.read_dictionary(DATA).get("scenes", [])
static func seen(save_data: Dictionary, id: String) -> bool:
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	return id in love.get("bond_conversations_seen", [])
static func available(row: Dictionary, save_data: Dictionary, area: String, part: int) -> bool:
	if row.get("area") != area or int(row.get("part", 99)) > part:
		return false
	if seen(save_data, str(row.get("id"))):
		return true
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	var condition := str(row.get("condition", ""))
	match condition:
		"meal":
			return bool(love.get("bond_moment_first_meal", false)) or int(Household.read(save_data)["hunger"]) <= 20
		"train_leads", "train_humans":
			var ids := ["haniel", "asmodeus"] if condition == "train_leads" else ["joren", "alric"]
			var training: Dictionary = love.get("training", {})
			for id in ids:
				var state: Dictionary = training.get(id, {})
				if int(state.get("points", 0)) > 0 or not state.get("learned", []).is_empty():
					return true
			return false
		"outing":
			var adventures: Dictionary = love.get("adventures", {})
			return not love.get("field_outcomes", {}).is_empty() or not adventures.get("recent", {}).is_empty()
	return true
static func choices(save_data: Dictionary, area: String, part: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in rows():
		if available(row, save_data, area, part):
			result.append(row)
	return result
static func completed_copy(save_data: Dictionary, id: String) -> Dictionary:
	var result := save_data.duplicate(true)
	var love: Dictionary = result.get_or_add("campaigns", {}).get_or_add("love_beyond", {})
	var viewed: Array = love.get("bond_conversations_seen", [])
	if not viewed.has(id):
		viewed.append(id)
	love["bond_conversations_seen"] = viewed
	return result
