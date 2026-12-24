extends RefCounted
## Separate character routines. Completing any one of the authored events
## grants identical XP. Read-only event selection cannot reroll or advance it.
const Content := preload("res://scripts/core/content_store.gd")
const Techniques := preload("res://scripts/blades/techniques.gd")
const PATHS := {"clover":"res://data/blades/adventures_clover.json", "calysta":"res://data/blades/adventures_calysta.json","tremors":"res://data/blades/adventures_tremors.json"}
const XP_PER_EVENT := 25
const XP_PER_LEVEL := 100
const MAX_LEVEL := 8
const MAX_COUNT := 1000000
const LEGACY_SEED := 726137
static var _catalogs: Dictionary = {}


static func catalog(who: String) -> Array:
	if not PATHS.has(who):
		return []
	if not _catalogs.has(who):
		var raw: Variant = Content.read_dictionary(PATHS[who]).get("events", [])
		var events: Array = []
		var seen := {}
		if raw is Array:
			for item in raw:
				if not valid_event(item, who) or seen.has(item.id):
					continue
				events.append(item)
				seen[item.id] = true
		_catalogs[who] = events
	return _catalogs[who]


static func _lines(value: Variant) -> bool:
	if not value is Array or value.is_empty() or value.size() > 12:
		return false
	for line in value:
		if not line is Dictionary or not line.get("speaker") is String or not line.get("text") is String or line.text.strip_edges().is_empty():
			return false
	return true


static func valid_event(value: Variant, who: String) -> bool:
	if not value is Dictionary:
		return false
	var id := str(value.get("id", ""))
	var kind := str(value.get("kind", ""))
	if not id.begins_with(who + "_") or str(value.get("title", "")).is_empty() or str(value.get("location", "")).is_empty():
		return false
	if not _lines(value.get("intro")) or not _lines(value.get("resolution")):
		return false
	if kind == "dialogue":
		var choices: Variant = value.get("choices")
		if not choices is Array or choices.size() != 2:
			return false
		for choice in choices:
			if not choice is Dictionary or str(choice.get("label", "")).is_empty() or not _lines(choice.get("reply")):
				return false
		return true
	if kind == "combat":
		var battle: Variant = value.get("battle")
		if not battle is Dictionary or str(battle.get("enemy", "")).is_empty() or str(battle.get("enemy_sprite", "")).is_empty():
			return false
		for key in ["enemy_hp", "enemy_attack"]:
			var n: Variant = battle.get(key)
			if not (n is int or n is float) or not is_finite(float(n)) or n < 1 or n != floor(n):
				return false
		return int(battle.enemy_hp) <= 200 and int(battle.enemy_attack) <= 20
	return false


static func valid_state(data: Dictionary) -> bool:
	var state: Variant = data.get("adventures", {})
	if not state is Dictionary:
		return false
	for key in state:
		if key not in ["seed", "clover", "calysta", "tremors", "tremor_last_day"]:
			return false
		var n: Variant = state[key]
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n != floor(n):
			return false
		if key == "seed" and n > 2147483647:
			return false
		if key=="tremor_last_day" and n > int(data.get("day",1)):
			return false
		if key != "seed" and n > MAX_COUNT:
			return false
	return true


static func completed(data: Dictionary, who: String) -> int:
	if who in Techniques.CURRENT_TRIO: who="tremors"
	if not PATHS.has(who):
		return 0
	var state: Dictionary = data.get("adventures", {})
	if state.has(who):
		return clampi(int(state[who]), 0, MAX_COUNT)
	# Legacy saves had a deed counter and $35 per street victory. Retro-credit
	# both, including money lost in the canon theft, without modifying saves.
	if who=="tremors":return 0
	if who == "calysta":
		return clampi(int(data.get("deeds", 0)), 0, MAX_COUNT)
	return clampi(int(float(int(data.get("street_savings", 0)) + int(data.get("street_savings_lost", 0))) / 35.0), 0, MAX_COUNT)


static func xp(data: Dictionary, who: String) -> int:
	return completed(data, who) * XP_PER_EVENT


static func level(data: Dictionary, who: String) -> int:
	# The separate later incarnation starts at a fixed join level. No
	# legacy street earnings are copied into its independent progression.
	if who in Techniques.CURRENT_TRIO or who=="tremors": return clampi(4+int(float(xp(data,who))/XP_PER_LEVEL),4,MAX_LEVEL)
	return clampi(1 + int(float(xp(data, who)) / XP_PER_LEVEL), 1, MAX_LEVEL)


static func progress_text(data: Dictionary, who: String) -> String:
	var lv := level(data, who)
	return "Lv %d  •  %d XP (MAX)" % [lv, xp(data, who)] if lv >= MAX_LEVEL else "Lv %d  •  %d/%d XP" % [lv, xp(data, who) % XP_PER_LEVEL, XP_PER_LEVEL]


static func available(data: Dictionary, who: String) -> bool:
	if who=="tremors":
		return Techniques.actor_unlocked(data,Techniques.VYRDEN) and completed(data,who)<MAX_COUNT and int(data.get("adventures",{}).get("tremor_last_day",0))<int(data.get("day",1))
	if Techniques.actor_unlocked(data,Techniques.VYRDEN):return false
	if Techniques.completed_chapter(data) < 3 or completed(data, who) >= MAX_COUNT:
		return false
	if who == "calysta":
		return not bool(data.get("deed_today", false))
	if who == "clover":
		var flags: Dictionary = data.get("flags", {})
		return bool(flags.get("blades_streets_unlocked", false)) and not bool(flags.get("ch12_savings_stolen", false)) and not bool(data.get("street_today", false))
	return false


static func order(data: Dictionary, who: String) -> Array:
	var source := catalog(who)
	var prefix := mini(source.size(), 3 if who == "calysta" else 1)
	var front := source.slice(0, prefix)
	var tail := source.slice(prefix)
	var rng := RandomNumberGenerator.new()
	var seed := int(data.get("adventures", {}).get("seed", LEGACY_SEED))
	rng.seed = seed + (397 if who == "calysta" else (1229 if who=="tremors" else 803))
	for i in range(tail.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swapped: Variant = tail[i]
		tail[i] = tail[j]
		tail[j] = swapped
	front.append_array(tail)
	return front


static func next_event(data: Dictionary, who: String) -> Dictionary:
	var events := order(data, who)
	return {} if events.is_empty() else events[completed(data, who) % events.size()]


## Only accepts the exact currently offered event and the caller's COPY.
## The opener commits this together with XP, money and the daily gate.
static func complete(data: Dictionary, who: String, expected_id: String) -> Dictionary:
	if not available(data, who):
		return {}
	var event := next_event(data, who)
	if event.is_empty() or event.id != expected_id:
		return {}
	var old_level := level(data, who)
	var state: Dictionary = data.get("adventures", {}).duplicate(true)
	if not state.has("seed"):
		# The authored first slots are not shuffled. Randomize the remaining
		# deck for new saves; a legacy mid-deck must retain its offered event.
		state.seed = randi_range(1, 2147483647) if completed(data, who) == 0 and completed(data, "calysta" if who == "clover" else "clover") == 0 else LEGACY_SEED
	var old_count := completed(data, who)
	state[who] = mini(MAX_COUNT, old_count + 1)
	data["adventures"] = state
	var gold := 0
	if who=="tremors":
		state.tremor_last_day=int(data.day)
	elif who == "clover":
		data["street_today"] = true
		if event.kind == "combat":
			gold = mini(35, 1000000 - int(data.get("street_savings", 0)))
			data["street_savings"] = int(data.get("street_savings", 0)) + gold
	else:
		data["deed_today"] = true
		data["deeds"] = mini(MAX_COUNT, int(data.get("deeds", 0)) + 1)
	return {"xp":XP_PER_EVENT, "cash":gold, "level":level(data, who), "leveled":level(data, who) > old_level}
