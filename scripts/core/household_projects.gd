extends RefCounted
## Optional, sequential homestead improvements. Transactions work on a cloned
## save and make no change to daily actions, character stats or story cursor.
const Household := preload("res://scripts/core/household_food.gd")
const PROJECTS := [
	{"name":"Tidy Workshop", "gold":8, "woodwork":1, "garden":0, "food":0,
		"description":"Organize tools and shelter the timber from rain."},
	{"name":"Kitchen Garden", "gold":10, "woodwork":0, "garden":1, "food":2,
		"description":"Set out a small vegetable and herb patch. The first harvest adds up to 2 food; future ripe beds yield 5 instead of 4."},
	{"name":"Sheltered Workbench", "gold":12, "woodwork":2, "garden":0, "food":0,
		"description":"Add simple shelter and a place to sit. The timber house stays unfinished."},
	{"name":"Expanded Garden", "gold":18, "woodwork":2, "garden":2, "timber":2, "food":0, "description":"A second crop bed. Stagger planting to harvest more often."},
	{"name":"Pantry & Dining Table", "gold":20, "woodwork":4, "garden":0, "timber":3, "food":0, "description":"Raise pantry capacity to 129 food and unlock Hearty Roast."},
	{"name":"Sheltered Rest Nook", "gold":24, "woodwork":5, "garden":0, "timber":3, "food":0, "description":"Rest at home restores 50 HP instead of 35."},
	{"name":"Wyvern Roost", "gold":20, "woodwork":5, "garden":0, "timber":3, "food":0, "requires_wyvern":true, "description":"A safe shelter for the adopted wyvern. A new household scene; no upkeep or combat power."},
]
const BASE_ART := "arc1_continuation/homestead.webp"

static func stage(data: Dictionary) -> int:
	var love: Dictionary = data.get("campaigns", {}).get("love_beyond", {})
	var raw: Variant = love.get("home_projects", {})
	if not raw is Dictionary:
		return 0
	return clampi(int(raw.get("stage", 0)), 0, PROJECTS.size())

static func art(data: Dictionary) -> String:
	var level := stage(data)
	return BASE_ART if level == 0 else "homestead_projects/stage_%d.webp" % level

static func status(data: Dictionary) -> Dictionary:
	var love: Dictionary = data.get("campaigns", {}).get("love_beyond", {})
	var stages := stage(data)
	var interludes: Dictionary = love.get("interludes", {})
	var work := maxi(0, int(interludes.get("homestead_haniel", {}).get("woodwork_sessions", 0)))
	var garden := maxi(0, int(interludes.get("homestead_asmodeus", {}).get("gardening_sessions", 0)))
	var gold := maxi(0, int(love.get("economy", {}).get("gold", 0)))
	var next: Dictionary = PROJECTS[stages] if stages < PROJECTS.size() else {}
	var adopted: bool = love.get("wyvern_companion",{}).get("adopted",false)
	if next.get("requires_wyvern",false) and not adopted: next={}
	var timber := maxi(0,work-maxi(0,int(love.get("home_projects",{}).get("timber_spent",0))))
	var total := PROJECTS.size() if adopted else PROJECTS.size()-1
	return {"stage":stages, "gold":gold, "woodwork":work, "garden":garden, "next":next, "timber":timber, "total":total,
		"ready": not next.is_empty() and gold >= int(next.get("gold", 0)) and work >= int(next.get("woodwork", 0)) and garden >= int(next.get("garden", 0)) and timber >= int(next.get("timber",0))}

static func contribute(data: Dictionary, expected: int) -> Dictionary:
	var s := status(data)
	if expected != int(s["stage"]) or not bool(s["ready"]):
		return {}
	var candidate := data.duplicate(true)
	var love: Dictionary = candidate["campaigns"]["love_beyond"]
	var economy: Dictionary = love.get_or_add("economy", {})
	economy["gold"] = int(s["gold"]) - int(s["next"]["gold"])
	var ledger: Dictionary=love.get("home_projects",{}).duplicate(true)
	ledger["stage"]=expected+1
	ledger["timber_spent"]=maxi(0,int(ledger.get("timber_spent",0)))+int(s.next.get("timber",0))
	love["home_projects"]=ledger
	var reward := int(s["next"]["food"])
	if reward > 0:
		var pantry := Household.read(candidate)
		Household.add_food(pantry, reward)
		Household.write(candidate, pantry)
	return candidate
