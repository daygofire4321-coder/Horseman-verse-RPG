extends RefCounted
## One pantry for Asmodeus and Haniel, stored at campaign scope, not per POV/day.
const MealCatalog:=preload("res://scripts/core/meal_catalog.gd")
const MAX_HUNGER := 100
const MAX_FOOD := 99
const UPGRADED_FOOD := 129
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
	var size := UPGRADED_FOOD if int(campaign.get("home_projects",{}).get("stage",0)) >= 5 else MAX_FOOD
	var result := {"hunger":clampi(int(stored.get("hunger",START_HUNGER)),0,MAX_HUNGER),"food":clampi(int(stored.get("food",START_FOOD)),0,size)}
	if size>MAX_FOOD: result["capacity"]=size
	var home: Dictionary=campaign.get("homestead_life",{})
	var day:=int(campaign.get("adventures",{}).get("day",0))
	if int(home.get("meal_day",-1))==day:
		var meal_id:=str(home.get("meal_id",""))
		var effect:=MealCatalog.benefit(meal_id)
		var amount:=int(effect.value)
		if amount>0:
			result["meal_id"]=meal_id
			match str(effect.kind):
				"attack":result["meal_bonus"]=amount
				"defense":result["meal_defense"]=amount
				"speed":result["meal_speed"]=amount
				"resistance":result["meal_resistance"]=amount
				"heal":result["meal_healed"]=true # already applied at serving, never re-applied here
	return result

static func capacity(ledger: Dictionary)->int:
	return clampi(int(ledger.get("capacity",MAX_FOOD)),MAX_FOOD,UPGRADED_FOOD)


static func write(save_data: Dictionary, ledger: Dictionary) -> void:
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var love: Dictionary = campaigns.get("love_beyond", {})
	love["household_food"] = {"hunger":int(ledger.hunger),"food":int(ledger.food)}
	campaigns["love_beyond"] = love
	save_data["campaigns"] = campaigns


static func add_food(ledger: Dictionary, amount: int) -> int:
	var previous := int(ledger["food"])
	ledger["food"] = mini(capacity(ledger), previous + maxi(0, amount))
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
	var meal := clampi(int(ledger.get("meal_bonus",0)),0,2)
	return (2 if hunger<=20 else (-2 if hunger>=65 else 0))+meal


static func apply_profile(profile:Dictionary,ledger:Dictionary,include_hunger:bool=true)->void:
	var attack:=damage_bonus(ledger) if include_hunger else clampi(int(ledger.get("meal_bonus",0)),0,2)
	profile["household_damage_bonus"]=attack
	profile["household_defense_bonus"]=clampi(int(ledger.get("meal_defense",0)),0,2)
	profile["household_speed_bonus"]=clampi(int(ledger.get("meal_speed",0)),0,2)
	profile["household_slow_resistance"]=clampi(int(ledger.get("meal_resistance",0)),0,25)

static func status(ledger: Dictionary) -> String:
	var meal_id:=str(ledger.get("meal_id",""))
	if not meal_id.is_empty():
		var hunger:=int(ledger.get("hunger",0))
		var hunger_mod:=2 if hunger<=20 else (-2 if hunger>=65 else 0)
		if ledger.has("meal_bonus"):
			return "HOME COOKING • %+d damage until dawn" % damage_bonus(ledger)
		var label:="Dessert recovery used" if ledger.get("meal_healed",false) else MealCatalog.label(meal_id)+" until dawn"
		return "HOME COOKING • "+label+(" · Hunger %+d damage" % hunger_mod if hunger_mod!=0 else "")
	match damage_bonus(ledger):
		2:return "WELL FED • +2 damage in optional fights"
		-2:return "HUNGRY • −2 damage in optional fights"
	return "COMFORTABLE • No combat modifier"
