extends RefCounted
## Small versioned local save file for experimental features.
## Uses Godot's user:// directory, NOT the GitHub project directory.

const SAVE_PATH = "user://paleverse_save_v1.json"
const BACKUP_PATH = SAVE_PATH + ".bak"
const SCHEMA_VERSION = 1
const Slots = preload("res://scripts/core/save_slots.gd")
const ContentStore = preload("res://scripts/core/content_store.gd")


static func new_save() -> Dictionary:
	return {
		"version": SCHEMA_VERSION,
		"settings": {"difficulty": "normal"},
		"roster": {"unlocked": []},
		"campaigns": {},
		"battle_records": {}
	}


static func _block_reason(loaded: Dictionary) -> String:
	if loaded.is_empty():
		return "The existing save could not be read."
	var version: Variant = loaded.get("version")
	if (not (version is int) and not (version is float)) or version != SCHEMA_VERSION:
		return "This build does not support the existing save version."
	return ""


static func save_block_reason(slot: int = 0) -> String:
	var primary := Slots.file_path(SAVE_PATH, slot)
	if DirAccess.dir_exists_absolute(primary):
		return "The save location is blocked."
	var existing := _existing_save_path(slot)
	return _block_reason(ContentStore.read_dictionary(existing)) if existing != "" else ""


static func _existing_save_path(slot: int = 0) -> String:
	var primary := Slots.file_path(SAVE_PATH, slot)
	if FileAccess.file_exists(primary):
		return primary
	# Some platforms remove the previous destination before renaming. If
	# the app was interrupted in that gap, use the intact prior save.
	return primary + ".bak" if FileAccess.file_exists(primary + ".bak") else ""


static func load_save(slot: int = 0) -> Dictionary:
	var existing := _existing_save_path(slot)
	if existing == "":
		return new_save()
	var loaded: Dictionary = ContentStore.read_dictionary(existing)
	var reason := _block_reason(loaded)
	if reason != "":
		push_warning(reason + " The original file is protected from writes.")
		return new_save()

	# Merge missing top-level keys, but leave future/unknown fields intact.
	var merged: Dictionary = new_save()
	merged.merge(loaded, true)
	if typeof(merged.get("settings")) != TYPE_DICTIONARY:
		merged["settings"] = {"difficulty": "normal"}
	if typeof(merged.get("roster")) != TYPE_DICTIONARY:
		merged["roster"] = {"unlocked": []}
	if typeof(merged.get("battle_records")) != TYPE_DICTIONARY:
		merged["battle_records"] = {}
	if typeof(merged.get("campaigns")) != TYPE_DICTIONARY:
		merged["campaigns"] = {}
	return merged


static func write_save(data: Dictionary) -> bool:
	# Recheck the destination at write time, including if an incompatible file
	# appeared since launch. Never overwrite an unreadable or newer save.
	var reason := save_block_reason()
	if reason != "":
		push_warning(reason + " Save not written.")
		return false
	var copy: Dictionary = data.duplicate(true)
	copy["version"] = SCHEMA_VERSION
	var primary := Slots.file_path(SAVE_PATH)
	var pending := primary + ".%d.%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		push_error("Could not open a temporary file for the Paleverse save.")
		return false
	var stored := file.store_string(JSON.stringify(copy, "\t") + "\n")
	file.flush()
	var flushed := file.get_error() == OK
	file.close()
	# Write the full replacement beside the old file first; don't truncate
	# the only copy of the player's save if a write is interrupted.
	if not stored or not flushed:
		DirAccess.remove_absolute(pending)
		push_error("Could not finish writing the temporary Paleverse save.")
		return false
	if FileAccess.file_exists(primary) and DirAccess.copy_absolute(primary, primary + ".bak") != OK:
		DirAccess.remove_absolute(pending)
		push_error("Could not protect the previous Paleverse save.")
		return false
	if DirAccess.rename_absolute(pending, primary) != OK:
		DirAccess.remove_absolute(pending)
		push_error("Could not replace the Paleverse save.")
		return false
	return true


static func set_difficulty(data: Dictionary, difficulty_id: String) -> void:
	var settings: Dictionary = data.get("settings", {})
	settings["difficulty"] = difficulty_id
	data["settings"] = settings


static func record_test_victory(data: Dictionary, chapter_id: String, character_id: String, difficulty_id: String) -> void:
	# This is a prototype battle record, not a final campaign unlock rule.
	var key := "%s|%s|%s" % [chapter_id, character_id, difficulty_id]
	var records: Dictionary = data.get("battle_records", {})
	records[key] = int(records.get(key, 0)) + 1
	data["battle_records"] = records


static func unlock_character(data: Dictionary, character_id: String) -> void:
	# Ready for use when narrative campaign unlock rules are implemented.
	var roster: Dictionary = data.get("roster", {"unlocked": []})
	var unlocked: Array = roster.get("unlocked", [])
	if not unlocked.has(character_id):
		unlocked.append(character_id)
	roster["unlocked"] = unlocked
	data["roster"] = roster
