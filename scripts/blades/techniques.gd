extends RefCounted
## Game-exclusive drills inspired by the first twelve chapters. No new forms,
## lore, resources or changes to the canonical outcomes.
const PATHS := {
	"clover": [
		{"id":"street_counter", "name":"Street Counter", "after":3, "sessions":2, "damage":6, "counter":0.25, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Brace and retaliate. 6 damage; reduce the counter to 25%. +30 gauge out of Blade mode."},
		{"id":"dragon_breath", "name":"Dragon Breath", "after":5, "sessions":2, "damage":18, "counter":1.0, "charge":20, "cooldown":2, "form":"normal", "cue":"strike", "description":"Exhale a jet of black fire. 18 damage, +20 gauge. Unarmed only."},
		{"id":"black_flame_wave", "name":"Black Flame Wave", "after":8, "sessions":3, "damage":35, "counter":1.0, "charge":0, "cooldown":3, "form":"blade", "cue":"strike", "description":"Gram sweeps a wave of black fire through the target. 35 damage. Blade mode only."},
		{"id":"claw_rush", "name":"Claw Rush", "after":12, "sessions":3, "damage":21, "counter":0.75, "charge":15, "cooldown":3, "form":"normal", "cue":"strike", "description":"Rush with the manifested right claw. 21 damage, counter reduced to 75%, +15 gauge. Unarmed only."}
	],
	"calysta": [
		{"id":"turning_kick", "name":"Turning Kick", "after":3, "sessions":2, "damage":18, "counter":1.0, "charge":20, "cooldown":2, "form":"normal", "cue":"strike", "description":"A quick turning kick to push an attacker away. 18 damage, +20 gauge. Unarmed only."},
		{"id":"calis_guidance", "name":"Cali’s Guidance", "after":4, "sessions":2, "damage":6, "counter":0.25, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Follow Cali’s warning, defend and counter. 6 damage; counter reduced to 25%. +30 gauge out of Blade mode."},
		{"id":"radiant_break", "name":"Radiant Break", "after":6, "sessions":3, "damage":24, "counter":1.0, "charge":0, "cooldown":2, "form":"blade", "cue":"strike", "description":"A golden overhead cut to break an opponent’s attack. 24 damage. Blade mode only."},
		{"id":"phoenix_shelter", "name":"Phoenix Shelter", "after":9, "sessions":3, "damage":12, "counter":0.15, "charge":0, "cooldown":3, "form":"blade", "cue":"guard", "description":"Cali’s non-burning golden wings shield the wielder as she counters. 12 damage; counter reduced to 15%. Blade mode only."}
	]
}

static func definition(id: String) -> Dictionary:
	for who in PATHS:
		for entry in PATHS[who]:
			if entry.id == id:
				return entry
	return {}

static func actor_has(who: String, id: String) -> bool:
	for entry in PATHS.get(who, []):
		if entry.id == id:
			return true
	return false

static func completed_chapter(data: Dictionary) -> int:
	var key := str(data.get("checkpoint", ""))
	if key == "chapter12_complete":
		return 12
	if key == "opening_complete":
		return 3
	if key.begins_with("ch") and key.length() >= 5 and key.substr(2, 2).is_valid_int() and key[4] == "_":
		return clampi(int(key.substr(2, 2)) - 1, 0, 11)
	return 3 if bool(data.get("flags", {}).get("grocery_store_resolved", false)) else 0

static func entry(data: Dictionary, who: String) -> Dictionary:
	var training: Dictionary = data.get("training", {})
	return training.get(who, {"points":0, "learned":[], "last_day":0})

static func next_move(data: Dictionary, who: String) -> Dictionary:
	var state := entry(data, who)
	for move in PATHS.get(who, []):
		if move.id not in state.learned:
			return move
	return {}

static func known(data: Dictionary, who: String, chapter_cap := 12) -> Array:
	var result: Array = []
	var cap := mini(completed_chapter(data), chapter_cap)
	for move in PATHS.get(who, []):
		if move.id in entry(data, who).learned and int(move.after) <= cap:
			result.append(move.id)
	return result

static func can_train(data: Dictionary, who: String) -> bool:
	var move := next_move(data, who)
	return not move.is_empty() and completed_chapter(data) >= int(move.after) and int(entry(data, who).last_day) < int(data.get("day", 1))

## Mutate only a caller-owned save copy; the UI commits that copy atomically.
static func train(data: Dictionary, who: String) -> String:
	if not can_train(data, who):
		return ""
	var move := next_move(data, who)
	var state := entry(data, who).duplicate(true)
	state.last_day = int(data.day)
	state.points = int(state.points) + 1
	var note := "%s practiced %s (%d/%d)." % [who.capitalize(), move.name, state.points, move.sessions]
	if int(state.points) >= int(move.sessions):
		state.points = 0
		state.learned.append(move.id)
		note = "%s learned %s!" % [who.capitalize(), move.name]
	var training: Dictionary = data.get("training", {})
	training[who] = state
	data["training"] = training
	return note

static func valid_training(data: Dictionary) -> bool:
	var training: Variant = data.get("training", {})
	if not training is Dictionary:
		return false
	for who in training:
		if not PATHS.has(who) or not training[who] is Dictionary:
			return false
		var row: Dictionary = training[who]
		var learned: Variant = row.get("learned")
		if not learned is Array or learned.size() > PATHS[who].size():
			return false
		# Unlock order is stable; older saves with no training field are valid.
		for i in learned.size():
			if learned[i] != PATHS[who][i].id:
				return false
		for key in ["points", "last_day"]:
			var n: Variant = row.get(key)
			if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n != floor(n):
				return false
		if int(row.last_day) > int(data.get("day", 1)):
			return false
		var ceiling := int(PATHS[who][learned.size()].sessions) if learned.size() < PATHS[who].size() else 1
		if int(row.points) >= ceiling:
			return false
	return true

static func sanitize_known(who: String, ids: Array) -> Array:
	var result: Array = []
	for move in PATHS.get(who, []):
		if move.id in ids:
			result.append(move.id)
	return result

static func unavailable(who: String, id: String, ids: Array, cooldowns: Dictionary, active: bool) -> String:
	if id not in ids or not actor_has(who, id):
		return "Not learned"
	var move := definition(id)
	if int(cooldowns.get(id, 0)) > 0:
		return "Cooldown %d" % int(cooldowns[id])
	if move.form == "blade" and not active:
		return "Blade mode"
	if move.form == "normal" and active:
		return "Unarmed only"
	return ""

static func tick(cooldowns: Dictionary, used: String = "") -> void:
	for key in cooldowns.keys():
		var remaining := int(cooldowns[key]) - 1
		if remaining <= 0:
			cooldowns.erase(key)
		else:
			cooldowns[key] = remaining
	var move := definition(used)
	if not move.is_empty():
		cooldowns[used] = int(move.cooldown)
