extends RefCounted
## Blades never opens or modifies Love Beyond's save file.
const PATH := "user://paleverse_blades_v1.json"
const VERSION := 1
const Techniques := preload("res://scripts/blades/techniques.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const Binder := preload("res://scripts/blades/tremor_binder.gd")
const Vault := preload("res://scripts/blades/relic_vault.gd")
const Investigations := preload("res://scripts/blades/special_investigations.gd")
const CloverMystery := preload("res://scripts/blades/clover_mystery.gd")
const Folklore := preload("res://scripts/blades/folklore_cases.gd")
const Secrets := preload("res://scripts/blades/secret_subchapters.gd")
const Epilogue := preload("res://scripts/blades/blades_epilogue.gd")
const Slots := preload("res://scripts/core/save_slots.gd")

static func initial() -> Dictionary:
	return {"version": VERSION, "checkpoint": "", "flags": {}, "day": 1, "deeds": 0, "deed_today": false, "street_savings": 0, "street_today": false, "street_savings_lost": 0}

static func _valid(value: Dictionary) -> bool:
	if value.get("version") != VERSION or not value.get("checkpoint") is String:
		return false
	if not value.get("flags") is Dictionary or not value.get("deed_today") is bool:
		return false
	if not value.get("street_today", false) is bool:
		return false
	for key in ["day", "deeds", "street_savings", "street_savings_lost"]:
		var count: Variant = value.get(key, 0) if key.begins_with("street_") else value.get(key)
		if (not count is int and not count is float) or count < 0 or count > 1000000 or count != floor(count):
			return false
	return value["day"] >= 1 and Techniques.valid_training(value) and Adventures.valid_state(value) and Adventures.Journal.valid_state(value) and Binder.valid_state(value) and Investigations.valid_state(value) and CloverMystery.valid_state(value) and Folklore.valid_state(value) and Secrets.valid_state(value) and Epilogue.valid(value) and Vault.valid_state(value)

static func _find_path(slot: int = 0) -> String:
	var primary := Slots.file_path(PATH, slot)
	if FileAccess.file_exists(primary):
		return primary
	return primary + ".bak" if FileAccess.file_exists(primary + ".bak") else ""

static func _read(path: String) -> Dictionary:
	var val: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return val if val is Dictionary else {}

static func read(slot: int = 0) -> Dictionary:
	var path := _find_path(slot)
	if path == "":
		return initial()
	var found := _read(path)
	return found if _valid(found) else initial()

static func is_blocked(slot: int = 0) -> bool:
	var path := _find_path(slot)
	return DirAccess.dir_exists_absolute(Slots.file_path(PATH, slot)) or (path != "" and not _valid(_read(path)))

static func write(data: Dictionary) -> bool:
	if is_blocked() or not _valid(data):
		return false
	var primary := Slots.file_path(PATH)
	var pending := primary + ".%s.%s.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(data, "\t") + "\n")
	file.flush()
	var flushed := file.get_error() == OK
	file.close()
	if not stored or not flushed:
		DirAccess.remove_absolute(pending)
		return false
	if FileAccess.file_exists(primary) and DirAccess.copy_absolute(primary, primary + ".bak") != OK:
		DirAccess.remove_absolute(pending)
		return false
	if DirAccess.rename_absolute(pending, primary) != OK:
		DirAccess.remove_absolute(pending)
		return false
	return true
