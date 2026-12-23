extends RefCounted
## Optional household companion: all durable state is campaign-scoped.
const HOUSE := preload("res://scripts/core/household_food.gd")
const Content := preload("res://scripts/core/content_store.gd")
const PATH := "res://data/quests/wyvern_trust.json"
const EGG := "wyvern_egg"
const DEFAULT_NAME := "Bramble"
const COST := 2
const ADULT := 14
const BOND := "guardian_of_the_heavens"
const COMPANION := "household_wyvern"

static func definition() -> Dictionary:
	return Content.read_dictionary(PATH)

static func _love(data: Dictionary) -> Dictionary:
	return data.get("campaigns", {}).get("love_beyond", {})

static func available(data: Dictionary) -> bool:
	# Only the genuine victory path writes fight; leaving/failing does not.
	return str(_love(data).get("field_outcomes", {}).get("cliffside_wyvern", "")) == "fight"

static func stage(feeds: int) -> String:
	if feeds >= ADULT: return "adult"
	if feeds >= 7: return "juvenile"
	if feeds >= 3: return "hatchling"
	return "egg"

static func read(data: Dictionary) -> Dictionary:
	var record: Dictionary = _love(data).get("wyvern_companion", {}).duplicate(true)
	record["quest"] = str(record.get("quest", ""))
	record["clues"] = record.get("clues", [])
	record["adopted"] = record.get("adopted", false) == true
	record["name"] = str(record.get("name", DEFAULT_NAME)).strip_edges().left(24)
	if str(record["name"]).is_empty(): record["name"] = DEFAULT_NAME
	record["feeds"] = clampi(int(record.get("feeds", 0)), 0, ADULT)
	record["stage"] = stage(int(record["feeds"]))
	record["last_feed_day"] = int(record.get("last_feed_day", -1))
	record["seen"] = record.get("seen", [])
	record["pending"] = record.get("pending", [])
	record["last_visit_day"] = int(record.get("last_visit_day", -1))
	record["bonus_day"] = int(record.get("bonus_day", -1))
	return record

static func put(data: Dictionary, record: Dictionary) -> void:
	data.get_or_add("campaigns", {}).get_or_add("love_beyond", {})["wyvern_companion"] = record.duplicate(true)

static func adult(data: Dictionary) -> bool:
	var record := read(data)
	return record.adopted and record.feeds >= ADULT

static func day(data: Dictionary) -> int:
	return maxi(0, int(_love(data).get("adventures", {}).get("day", 0)))

static func feed_problem(data: Dictionary) -> String:
	var r := read(data)
	if not r.adopted: return "Adopt the egg first."
	if int(r.last_feed_day) >= day(data): return "Already fed today. Rest for another day."
	if int(HOUSE.read(data).food) < COST: return "Not enough shared food."
	return ""

static func low_food(data: Dictionary) -> bool:
	var pantry := HOUSE.read(data)
	return int(pantry.food) - COST < 2 or (int(pantry.hunger) >= 65 and int(pantry.food) - COST < 3)

static func feed(data: Dictionary, confirmed := false) -> bool:
	if not feed_problem(data).is_empty() or (low_food(data) and not confirmed): return false
	var r := read(data)
	var pantry := HOUSE.read(data)
	if not HOUSE.spend_food(pantry, COST): return false
	r.last_feed_day = day(data)
	if int(r.feeds) < ADULT:
		r.feeds = int(r.feeds) + 1
		r.stage = stage(r.feeds)
		for row: Dictionary in definition().get("milestones", []):
			if int(row.feed) == int(r.feeds) and not r.seen.has(row.id) and not r.pending.has(row.id):
				r.pending.append(row.id)
	HOUSE.write(data, pantry)
	put(data, r)
	ensure_fighter_progress(data)
	return true

static func event(data: Dictionary, id: String) -> Dictionary:
	var r := read(data)
	for key in ["milestones", "visits"]:
		for e: Dictionary in definition().get(key, []):
			if str(e.id) == id:
				var result := e.duplicate(true)
				result.body = str(result.body).replace("{name}", str(r.name))
				return result
	return {}

static func visit_available(data: Dictionary) -> bool:
	var r := read(data)
	if not r.adopted or int(r.last_visit_day) >= day(data): return false
	for row: Dictionary in definition().get("visits", []):
		if row.stage == r.stage and not r.pending.has(row.id) and not r.seen.has(row.id): return true
	return false

static func visit(data: Dictionary) -> String:
	var r := read(data)
	if not r.adopted or int(r.last_visit_day) >= day(data): return ""
	var choices: Array = []
	for row: Dictionary in definition().get("visits", []):
		if row.stage == r.stage and not r.pending.has(row.id) and not r.seen.has(row.id):
			choices.append(row.id)
	if choices.is_empty(): return ""
	var pick: String = str(choices[posmod(hash([day(data), r.feeds, "wyvern_visit"]), choices.size())])
	r.pending.append(pick)
	r.last_visit_day = day(data)
	put(data,r)
	return pick

static func finish_event(data: Dictionary, id: String) -> bool:
	var r := read(data)
	if not r.pending.has(id) or r.seen.has(id): return false
	r.pending.erase(id)
	r.seen.append(id)
	put(data,r)
	return true

static func bonus(data: Dictionary, encounter: String) -> int:
	var r := read(data)
	if not r.adopted or int(r.feeds) < 7 or int(r.bonus_day) >= day(data): return 0
	if posmod(hash([day(data), encounter, "wyvern_food"]), 3) != 0: return 0
	var pantry := HOUSE.read(data)
	var gained := HOUSE.add_food(pantry, 1)
	# Mark the day even at pantry cap, so the passive cannot be rerolled.
	r.bonus_day = day(data)
	put(data,r)
	HOUSE.write(data,pantry)
	return gained

static func bond_definition(data: Dictionary) -> Dictionary:
	if not adult(data): return {}
	var r := read(data)
	return {"id":BOND,"animation":BOND,"name":"Guardian of the Heavens",
		"partners":["haniel",COMPANION],"companion":true,"partner_name":r.name,
		"target":"all","power":29,"ward":22,"preview":"29 base damage to every foe; 22% ward on living allies. Haniel’s turn only. Charge with meaningful damage and healing."}

# Initial level mirrors the other game-exclusive recruit and does not
# overwrite XP or injuries from previous fights.
static func ensure_fighter_progress(data: Dictionary) -> void:
	if not adult(data): return
	var progress: Dictionary = data.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("progression",{})
	if not progress.has(COMPANION):
		progress[COMPANION]={"level":5,"xp":0,"hp":148,"max_hp":148}
