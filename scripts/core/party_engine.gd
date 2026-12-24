extends RefCounted
## Reusable three-character party state. No save-file or story-cursor writes.
## Stat sheets include trained moves and equipped item bonuses.

const ContentStore = preload("res://scripts/core/content_store.gd")
const LevelCurve = preload("res://scripts/core/character_leveling.gd")
const InventoryEngine = preload("res://scripts/core/inventory_engine.gd")
const LoveAbilities = preload("res://scripts/core/love_abilities.gd")
const TRAINING_CATALOG := "res://data/training/love_beyond.json"
const INVENTORY_CATALOG := "res://data/items/love_beyond.json"
const MAX_ACTIVE := 3
const MAX_MOVES := 4
const ITEM_SLOTS := 3

var data: Dictionary = {}
var unlocked: Array[String] = []
var active: Array[String] = ["asmodeus", "haniel", ""]
var error_text := ""


func begin(save_data: Dictionary, config: Dictionary) -> void:
	data = config.duplicate(true)
	unlocked.clear()
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var lb: Dictionary = campaigns.get("love_beyond", {})
	var completed_part := int(lb.get("opening_parts_completed", 0))
	var definitions: Dictionary = data.get("characters", {})
	for raw in data.get("character_order", []):
		var id := str(raw)
		var entry: Dictionary = definitions.get(id, {})
		if entry_unlocked(entry, completed_part, story_flags(lb)):
			unlocked.append(id)

	var old_party: Dictionary = lb.get("party", {})
	var saved_slots: Array = old_party.get("active", ["asmodeus", "haniel", ""])
	active.clear()
	for index in range(MAX_ACTIVE):
		var id: String = str(saved_slots[index]) if index < saved_slots.size() else ""
		if id != "" and unlocked.has(id) and not active.has(id):
			active.append(id)
		else:
			active.append("")
	if member_count() == 0 and not unlocked.is_empty():
		active[0] = unlocked[0]
	error_text = ""


# Derive the adult unlock from the actual care ledger rather than trusting
# a separate flag. This also migrates already-adult legacy saves.
static func story_flags(love: Dictionary) -> Dictionary:
	var flags: Dictionary = _dict(love.get("arc1_story_flags", {})).duplicate()
	var wyvern: Dictionary = _dict(love.get("wyvern_companion", {}))
	flags["wyvern_adult_fighter"] = bool(wyvern.get("adopted",false)) and int(wyvern.get("feeds",0)) >= 14
	return flags

static func display_name(character_id: String, save_data: Dictionary) -> String:
	if character_id == "household_wyvern":
		var care: Dictionary = save_data.get("campaigns",{}).get("love_beyond",{}).get("wyvern_companion",{})
		var chosen := str(care.get("name","Bramble")).strip_edges().left(24)
		return "Bramble" if chosen.is_empty() else chosen
	return str(ContentStore.load_character(character_id).get("name",character_id.capitalize()))

static func entry_unlocked(entry: Dictionary, completed_part: int, story_flags: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var flag := str(entry.get("unlock_story_flag", ""))
	if bool(entry.get("requires_unlock_flag", false)):
		return flag != "" and bool(story_flags.get(flag, false))
	# Completed-chapter fallback keeps old saves (including ones that skipped
	# these lines before an unlock existed) from needing to replay the chapter.
	return completed_part >= int(entry.get("unlock_after_part", 0)) or (flag != "" and bool(story_flags.get(flag, false)))


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func member_count() -> int:
	var total := 0
	for id in active:
		if id != "":
			total += 1
	return total


func assign(slot: int, character_id: String) -> bool:
	error_text = ""
	if slot < 0 or slot >= MAX_ACTIVE:
		error_text = "Invalid party slot."
		return false
	if character_id != "" and not is_unlocked(character_id):
		error_text = "That character is not unlocked yet."
		return false
	if character_id == "" and active[slot] != "" and member_count() <= 1:
		error_text = "At least one party member must remain active."
		return false
	if character_id != "":
		var previous := active.find(character_id)
		if previous != -1 and previous != slot:
			# Swapping is more useful than silently duplicating the character.
			active[previous] = active[slot]
	active[slot] = character_id
	return true


func write_to(save_data: Dictionary) -> void:
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var lb: Dictionary = campaigns.get("love_beyond", {})
	# Preserve chapter checkpoints, EXP, free-time state and every unrelated key.
	lb["party"] = {"active": active.duplicate(), "unlocked": unlocked.duplicate()}
	campaigns["love_beyond"] = lb
	save_data["campaigns"] = campaigns


# Store an opt-out list so an old save and a newly learned technique both
# start with the complete repertoire. Only the selected character is changed.
static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


static func _list(value: Variant) -> Array:
	return value if value is Array else []


func _loadout_unlocked(character_id: String, lb: Dictionary) -> bool:
	var definition: Dictionary = data.get("characters", {}).get(character_id, {})
	return entry_unlocked(definition, int(lb.get("opening_parts_completed", 0)),
		story_flags(lb))


func _trained_ids(character_id: String, lb: Dictionary) -> Array:
	var training := _dict(_dict(lb.get("training", {})).get(character_id, {}))
	return _list(training.get("learned", []))


func _move_rows(character_id: String, definition: Dictionary, original: Dictionary, lb: Dictionary) -> Array:
	var excluded := _list(_dict(lb.get("move_loadouts", {})).get(character_id, []))
	var learned := _trained_ids(character_id, lb)
	var rows: Array = []
	var seen := {}
	for candidate: Dictionary in definition.get("battle_base_moves", original.get("moves", [])):
		var id := str(candidate.get("id", ""))
		if id == "" or seen.has(id):
			continue
		seen[id] = true
		var row := candidate.duplicate(true)
		row["enabled"] = true
		row["locked"] = true
		rows.append(row)
	var train_config: Dictionary = ContentStore.read_dictionary(TRAINING_CATALOG)
	for candidate: Dictionary in train_config.get("paths", {}).get(character_id, []):
		var id := str(candidate.get("id", ""))
		if id == "" or seen.has(id) or not learned.has(id):
			continue
		seen[id] = true
		var row := candidate.duplicate(true)
		row["enabled"] = not excluded.has(id)
		row["locked"] = false
		rows.append(row)
	return rows


func loadout_moves(character_id: String, save_data: Dictionary) -> Array:
	var lb := _dict(_dict(save_data.get("campaigns", {})).get("love_beyond", {}))
	if not _loadout_unlocked(character_id, lb):
		return []
	return _move_rows(character_id, data.get("characters", {}).get(character_id, {}),
		ContentStore.load_character(character_id), lb)


func set_loadout_move(character_id: String, move_id: String, enabled: bool, save_data: Dictionary) -> bool:
	error_text = ""
	var rows := loadout_moves(character_id, save_data)
	var found := false
	var excluded: Array[String] = []
	for row: Dictionary in rows:
		var id := str(row["id"])
		if id == move_id:
			if row["locked"]:
				error_text = "Starter moves are always available."
				return false
			found = true
		if not row["locked"] and not (enabled if id == move_id else row["enabled"]):
			excluded.append(id)
	if not found:
		error_text = "That move isn't in this character's learned set."
		return false
	_write_loadout(character_id, excluded, save_data)
	return true


func reset_loadout(character_id: String, save_data: Dictionary) -> bool:
	error_text = ""
	var lb := _dict(_dict(save_data.get("campaigns", {})).get("love_beyond", {}))
	if not _loadout_unlocked(character_id, lb):
		error_text = "That character is not unlocked yet."
		return false
	_write_loadout(character_id, [], save_data)
	return true


static func _write_loadout(character_id: String, excluded: Array[String], save_data: Dictionary) -> void:
	var campaigns := _dict(save_data.get("campaigns", {}))
	var lb := _dict(campaigns.get("love_beyond", {}))
	var loadouts := _dict(lb.get("move_loadouts", {}))
	if excluded.is_empty():
		loadouts.erase(character_id)
	else:
		loadouts[character_id] = excluded
	if loadouts.is_empty():
		lb.erase("move_loadouts")
	else:
		lb["move_loadouts"] = loadouts
	campaigns["love_beyond"] = lb
	save_data["campaigns"] = campaigns


func sheet(character_id: String, save_data: Dictionary) -> Dictionary:
	var definition: Dictionary = data.get("characters", {}).get(character_id, {})
	if definition.is_empty():
		return {}
	var original: Dictionary = ContentStore.load_character(character_id)
	if original.is_empty():
		return {}
	var campaigns: Dictionary = save_data.get("campaigns", {})
	var lb: Dictionary = campaigns.get("love_beyond", {})
	var progress: Dictionary = lb.get("progression", {}).get(character_id, {})
	var initial_level := 5 if character_id == "household_wyvern" else 1
	var level := maxi(1, int(progress.get("level", initial_level)))
	var base_hp := maxi(1, int(original.get("max_hp", 100)))
	var default_hp := base_hp + (initial_level - 1) * 8
	var max_hp := maxi(base_hp, int(progress.get("max_hp", default_hp)))
	var current_hp := clampi(int(progress.get("hp", max_hp)), 0, max_hp)
	var base: Dictionary = definition.get("base_stats", {})
	var inventory = InventoryEngine.new()
	inventory.begin(save_data, ContentStore.read_dictionary(INVENTORY_CATALOG))
	var bonuses: Dictionary = inventory.bonuses_for(character_id)
	# Legacy prototypes still have four display slots. New optional
	# battles can also opt into the full learned repertoire.
	var moves: Array = []
	for row: Dictionary in _move_rows(character_id, definition, original, lb):
		if row["enabled"]:
			row.erase("enabled")
			row.erase("locked")
			moves.append(row)
	var known := _trained_ids(character_id, lb)
	var move_slots: Array = []
	for i in range(MAX_MOVES):
		move_slots.append(moves[i].duplicate(true) if i < moves.size() else {})
	var result := {
		"id":character_id,
		"name":display_name(character_id,save_data),
		"role":str(definition.get("role", "")),
		"level":level,
		"xp":maxi(0, int(progress.get("xp", 0))),
		"xp_target":LevelCurve.xp_to_next(level),
		"hp":current_hp,
		"max_hp":max_hp,
		"attack":int(base.get("attack", 10)) + (level - 1) * 2 + int(bonuses.get("attack", 0)),
		"defense":int(base.get("defense", 10)) + (level - 1) * 2 + int(bonuses.get("defense", 0)),
		"speed":int(base.get("speed", 10)) + (level - 1) + int(bonuses.get("speed", 0)),
		"ability":definition.get("ability", {}),
		"inherited_power":LoveAbilities.inherited(save_data, character_id),
		"moves":move_slots,
		"battle_moves":moves,
		"learned_move_count":known.size(),
		"item_slots":ITEM_SLOTS,
		"item_slot_details":inventory.equipped_details(character_id),
		"equipment_bonuses":bonuses,
		"damage_reduction":int(bonuses.get("damage_reduction", 0)),
		"party_slot":active.find(character_id),
		"unlocked":is_unlocked(character_id),
		"unlock_after_part":int(definition.get("unlock_after_part", 0))
	}
	result["ability_slots"] = LoveAbilities.slots(result)
	return result
