extends RefCounted
## One pantry for Asmodeus and Haniel, stored at campaign scope, not per POV/day.
const MAX_HUNGER := 100
const MAX_FOOD := 99
const START_HUNGER := 30
const START_FOOD := 4
const DAY_HUNGER := 25
const MEAL_RELIEF := 35
const MEAL_COST := 1
const TRAIN_COST := 2
const MARKET_FOOD := 3
const MARKET_PRICE := 6
const MEAT := {"wild_boar": 3, "gray_wolf": 2, "forest_lynx": 2}


static func read(save_data: Dictionary) -> Dictionary:
	var campaign: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	var raw: Variant = campaign.get("household_food", {})
	var stored: Dictionary = raw if raw is Dictionary else {}
	return {
		"hunger": clampi(int(stored.get("hunger", START_HUNGER)), 0, MAX_HUNGER),
		"food": clampi(int(stored.get("food", START_FOOD)), 0, MAX_FOOD),
	}


static func write(save_data: Dictionary, ledger: Dictionary) -> void:
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var love: Dictionary = campaigns.get("love_beyond", {})
	love["household_food"] = ledger.duplicate(true)
	campaigns["love_beyond"] = love
	save_data["campaigns"] = campaigns


static func add_food(ledger: Dictionary, amount: int) -> int:
	var previous := int(ledger["food"])
	ledger["food"] = mini(MAX_FOOD, previous + maxi(0, amount))
	return int(ledger["food"]) - previous


static func spend_food(ledger: Dictionary, cost: int) -> bool:
	if cost <= 0 or int(ledger["food"]) < cost:
		return false
	ledger["food"] = int(ledger["food"]) - cost
	return true


static func share_meal(ledger: Dictionary) -> bool:
	if int(ledger["hunger"]) <= 0 or not spend_food(ledger, MEAL_COST):
		return false
	ledger["hunger"] = maxi(0, int(ledger["hunger"]) - MEAL_RELIEF)
	return true


static func next_day(ledger: Dictionary) -> void:
	ledger["hunger"] = mini(MAX_HUNGER, int(ledger["hunger"]) + DAY_HUNGER)


static func damage_bonus(ledger: Dictionary) -> int:
	var hunger := int(ledger["hunger"])
	if hunger <= 20:
		return 2
	if hunger >= 65:
		return -2
	return 0


static func status(ledger: Dictionary) -> String:
	match damage_bonus(ledger):
		2:
			return "WELL FED • +2 damage in optional fights"
		-2:
			return "HUNGRY • −2 damage in optional fights"
		_:
			return "COMFORTABLE • No combat modifier"
