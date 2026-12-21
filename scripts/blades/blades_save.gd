extends RefCounted
## Blades never opens or modifies Love Beyond's save file.
const PATH := "user://paleverse_blades_v1.json"
const VERSION := 1

static func initial() -> Dictionary:
	return {"version": VERSION, "checkpoint": "", "flags": {}, "day": 1, "deeds": 0, "deed_today": false}

static func _valid(value: Dictionary) -> bool:
	if value.get("version") != VERSION or not value.get("checkpoint") is String:
		return false
	if not value.get("flags") is Dictionary or not value.get("deed_today") is bool:
		return false
	for key in ["day", "deeds"]:
		var count: Variant = value.get(key)
		if (not count is int and not count is float) or count < 0 or count > 1000000 or count != floor(count):
			return false
	return value["day"] >= 1

static func _find_path() -> String:
	if FileAccess.file_exists(PATH):
		return PATH
	return PATH + ".bak" if FileAccess.file_exists(PATH + ".bak") else ""

static func _read(path: String) -> Dictionary:
	var val: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return val if val is Dictionary else {}

static func read() -> Dictionary:
	var path := _find_path()
	if path == "":
		return initial()
	var found := _read(path)
	return found if _valid(found) else initial()

static func is_blocked() -> bool:
	var path := _find_path()
	return DirAccess.dir_exists_absolute(PATH) or (path != "" and not _valid(_read(path)))

static func write(data: Dictionary) -> bool:
	if is_blocked() or not _valid(data):
		return false
	var pending := PATH + ".%s.%s.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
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
	if FileAccess.file_exists(PATH) and DirAccess.copy_absolute(PATH, PATH + ".bak") != OK:
		DirAccess.remove_absolute(pending)
		return false
	if DirAccess.rename_absolute(pending, PATH) != OK:
		DirAccess.remove_absolute(pending)
		return false
	return true
