extends RefCounted
## Reusable three-character party state. No save-file or story-cursor writes.
## Stat sheets include trained moves and equipped item bonuses.

const ContentStore = preload("res://scripts/core/content_store.gd")
const LevelCurve = preload("res://scripts/core/character_leveling.gd")
const InventoryEngine = preload("res://scripts/core/inventory_engine.gd")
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
		if entry_unlocked(entry, completed_part, lb.get("arc1_story_flags", {})):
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


static func entry_unlocked(entry: Dictionary, completed_part: int, story_flags: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var flag := str(entry.get("unlock_story_flag", ""))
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
	var level := maxi(1, int(progress.get("level", 1)))
	var base_hp := maxi(1, int(original.get("max_hp", 100)))
	var max_hp := maxi(base_hp, int(progress.get("max_hp", base_hp)))
	var current_hp := clampi(int(progress.get("hp", max_hp)), 0, max_hp)
	var base: Dictionary = definition.get("base_stats", {})
	var inventory = InventoryEngine.new()
	inventory.begin(save_data, ContentStore.read_dictionary(INVENTORY_CATALOG))
	var bonuses: Dictionary = inventory.bonuses_for(character_id)
	# Legacy prototypes still have four display slots. New optional
	# battles can also opt into the full learned repertoire.
	var moves: Array = definition.get("battle_base_moves", original.get("moves", [])).duplicate(true)
	var training: Dictionary = lb.get("training", {}).get(character_id, {})
	var known: Array = training.get("learned", [])
	var train_config: Dictionary = ContentStore.read_dictionary("res://data/training/love_beyond.json")
	for candidate in train_config.get("paths", {}).get(character_id, []):
		var move: Dictionary = candidate
		if known.has(str(move.get("id", ""))):
			var already_equipped := false
			for present in moves:
				if str(present.get("id", "")) == str(move.get("id", "")):
					already_equipped = true
			if not already_equipped:
				moves.append(move.duplicate(true))
	var move_slots: Array = []
	for i in range(MAX_MOVES):
		move_slots.append(moves[i].duplicate(true) if i < moves.size() else {})
	return {
		"id":character_id,
		"name":str(original.get("name", character_id.capitalize())),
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
