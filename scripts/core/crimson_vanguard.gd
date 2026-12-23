extends RefCounted
## Campaign-local special bounty. No chapter progress or permanent guest roster.
const ID := "crimson_vanguard"
const REWARD := "vanguards_insignia"
const GUEST := "tavia_guest"
const CLUES := {
 "wagon": ["Damaged merchant wagon", "Its cargo straps were cut from behind. A real escort would have approached from the road.", "forest_caravan_stop"],
 "witness": ["Merchant witness", "The merchant saw the uniforms, but the attackers ignored shouted orders and turned on each other over the cargo.", "forest_caravan_stop"],
 "fabric": ["Recovered fabric", "The white fabric bears rough red stitching over an older patch. It is a hastily altered coat.", "forest_caravan_stop"],
 "marks": ["Weapon marks", "The wagon has jagged axe cuts and crude hacking marks, not the precise sword cuts of a trained patrol.", "forest_caravan_stop"],
 "tracks": ["Tracks", "Heavy footprints lead from the wagon to a hidden outlaw camp. A much larger group moved together.", "camp_lookout"]
}

static func read(save: Dictionary) -> Dictionary:
	var raw: Variant = save.get("campaigns", {}).get("love_beyond", {}).get("guard_bounties", {}).get(ID, {})
	return raw.duplicate(true) if raw is Dictionary else {}

static func put(save: Dictionary, record: Dictionary) -> void:
	save.get_or_add("campaigns", {}).get_or_add("love_beyond", {}).get_or_add("guard_bounties", {})[ID] = record.duplicate(true)

static func recommended(difficulty: Dictionary) -> int:
	return clampi(6 + int(difficulty.get("level_offset",-1)), 1, 40)

static func profile(difficulty: Dictionary) -> Dictionary:
	var p := difficulty.duplicate(true)
	p["story_part"] = 15
	p["trained_tactics"] = true
	p["track_participation"] = true
	p["party_budgets"] = {"1":{"hp":0.48,"damage":0.65}, "2":{"hp":0.72,"damage":0.82}}
	return p

static func guest_sheet() -> Dictionary:
	return preload("res://scripts/core/content_store.gd").load_character(GUEST)
