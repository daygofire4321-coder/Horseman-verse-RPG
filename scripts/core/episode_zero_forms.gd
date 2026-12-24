extends RefCounted
## Arc completion gives access to a separate practice roster. Never
## treat these IDs as campaign party slots or writable character progress.

const ContentStore := preload("res://scripts/core/content_store.gd")
const LoveAbilities := preload("res://scripts/core/love_abilities.gd")
const ARC_CLEAR := 17
const FORM_IDS := ["asmodeus_full_power", "haniel_full_power"]
const BASE_FORMS := {
	"asmodeus_full_power": "asmodeus",
	"haniel_full_power": "haniel",
}
const LINEUPS := {
	"both": ["asmodeus_full_power", "haniel_full_power"],
	"asmodeus": ["asmodeus_full_power", "haniel"],
	"haniel": ["asmodeus", "haniel_full_power"],
}

static func unlocked(completed_part: int) -> bool:
	return completed_part >= ARC_CLEAR


static func base_form(id: String) -> String:
	return str(BASE_FORMS.get(id, id))


static func is_full_power(id: String) -> bool:
	return BASE_FORMS.has(id)


static func lineup(selection: String, completed_part: int) -> Array:
	return LINEUPS.get(selection, []).duplicate() if unlocked(completed_part) else []


static func sheet(id: String, completed_part: int) -> Dictionary:
	if not unlocked(completed_part) or not is_full_power(id):
		return {}
	var entry := ContentStore.load_character(id)
	if entry.is_empty():
		return {}
	# Each fight starts at this form's own level/HP with its fixed signature
	# loadout; the corresponding Survival fighter's progress is not read.
	entry["hp"] = entry["max_hp"]
	entry["battle_moves"] = entry.get("moves", []).duplicate(true)
	entry["inherited_power"] = ""
	entry["ability_slots"] = LoveAbilities.slots(entry)
	return entry
