extends RefCounted
## Three player slots; Slot 1 has the original unchanged paths. Only title UI
## selects a slot. This separate selector file remembers the chosen profile.
const SELECTOR := "user://paleverse_active_slot_v1.txt"
static var active := _load_active()
static func _load_active() -> int:
	if not FileAccess.file_exists(SELECTOR): return 1
	var raw := FileAccess.get_file_as_string(SELECTOR).strip_edges()
	var selected := int(raw) if raw.is_valid_int() else 1
	return selected if valid(selected) else 1
static func valid(slot: int) -> bool:
	return slot >= 1 and slot <= 3
static func select(slot: int) -> bool:
	if not valid(slot):
		return false
	if slot == active: return true
	var pending := SELECTOR + ".tmp"
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(str(slot))
	file.flush()
	var good := file.get_error()==OK
	file.close()
	if not stored or not good or DirAccess.rename_absolute(pending,SELECTOR)!=OK:
		DirAccess.remove_absolute(pending)
		return false
	active=slot
	return true
static func file_path(original: String, slot: int = 0) -> String:
	var number := active if slot == 0 else slot
	return original if number == 1 else original.get_basename() + "_slot%d." % number + original.get_extension()
