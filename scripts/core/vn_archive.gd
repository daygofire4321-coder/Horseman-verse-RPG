extends RefCounted
## Per-slot read and discovery ledger separate from story checkpoints.
## Replays may add viewed text/art, but never mutate canonical campaign files.
const Slots := preload("res://scripts/core/save_slots.gd")
const PATH := "user://paleverse_vn_v1.json"
const LIMIT := 600
static func _path() -> String:
	return Slots.file_path(PATH)
static func _read() -> Dictionary:
	var path := _path()
	if not FileAccess.file_exists(path):
		path += ".bak"
	if not FileAccess.file_exists(path):
		return {"version":1,"campaigns":{}}
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if value is Dictionary and value.get("version") == 1 and value.get("campaigns") is Dictionary:
		return value
	return {}
static func _write(data: Dictionary) -> bool:
	if data.is_empty() or _read().is_empty():
		return false
	var path := _path()
	var pending := path + ".%d.tmp" % Time.get_ticks_usec()
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(data))
	file.flush()
	var flushed := file.get_error() == OK
	file.close()
	if not stored or not flushed:
		DirAccess.remove_absolute(pending)
		return false
	if FileAccess.file_exists(path) and DirAccess.copy_absolute(path,path+".bak") != OK:
		DirAccess.remove_absolute(pending)
		return false
	if DirAccess.rename_absolute(pending,path) != OK:
		DirAccess.remove_absolute(pending)
		return false
	return true
static func _campaign(data: Dictionary, campaign: String) -> Dictionary:
	if data.is_empty() or campaign not in ["love_beyond","blades"]:
		return {}
	var entry: Variant = data["campaigns"].get(campaign,{})
	var record: Dictionary = entry if entry is Dictionary else {}
	if not record.get("history") is Array: record["history"] = []
	if not record.get("read") is Dictionary: record["read"] = {}
	if not record.get("art") is Array: record["art"] = []
	record["history"] = record["history"].filter(func(item): return item is Dictionary and item.get("text") is String)
	record["art"] = record["art"].filter(func(item): return item is Dictionary and item.get("path") is String)
	data["campaigns"][campaign] = record
	return record
static func key(prefix: String, speaker: String, words: String) -> String:
	return prefix + ":" + (speaker + "\n" + words).sha256_text().left(16)
static func note(campaign: String, id: String, speaker: String, words: String) -> void:
	if words.is_empty():
		return
	var data := _read()
	var record := _campaign(data,campaign)
	if record.is_empty():
		return
	var history: Array = record["history"]
	if not history.is_empty() and history[-1].get("id") == id:
		return
	history.append({"id":id,"speaker":speaker,"text":words})
	if history.size() > LIMIT: history.pop_front()
	_write(data)
static func mark_read(campaign: String, id: String) -> void:
	if id.is_empty():
		return
	var data := _read()
	var record := _campaign(data,campaign)
	if record.is_empty() or record["read"].has(id): return
	record["read"][id] = true
	_write(data)
static func was_read(campaign: String,id: String) -> bool:
	return _campaign(_read(),campaign).get("read",{}).has(id)
static func history(campaign: String) -> Array:
	return _campaign(_read(),campaign).get("history",[])
static func gallery(campaign: String) -> Array:
	return _campaign(_read(),campaign).get("art",[])
static func note_art(campaign: String,path: String,title: String) -> void:
	# Only explicit source code calls on actually-presented cinematic images.
	if not path.begins_with("res://assets/") or not ResourceLoader.exists(path,"Texture2D"):
		return
	var data := _read()
	var record := _campaign(data,campaign)
	if record.is_empty(): return
	var art: Array = record["art"]
	for entry: Dictionary in art:
		if entry.get("path") == path: return
	art.append({"path":path,"title":title})
	_write(data)
