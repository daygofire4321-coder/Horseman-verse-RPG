extends RefCounted
## Save-neutral selection and serialization for optional adventures.
const WEIGHTS := {"common": 60, "uncommon": 30, "rare": 10}


static func choose(candidates: Array, rng: RandomNumberGenerator) -> Dictionary:
	var groups := {"common": [], "uncommon": [], "rare": []}
	for entry in candidates:
		var rarity := str(entry.get("rarity", "common"))
		if groups.has(rarity):
			groups[rarity].append(entry)
	var total := 0
	for rarity in WEIGHTS:
		if not groups[rarity].is_empty():
			total += int(WEIGHTS[rarity])
	if total == 0:
		return {}
	var roll := rng.randi_range(1, total)
	for rarity in WEIGHTS:
		var bucket: Array = groups[rarity]
		if bucket.is_empty():
			continue
		roll -= int(WEIGHTS[rarity])
		if roll <= 0:
			return bucket[rng.randi_range(0, bucket.size() - 1)]
	return {}


static func capture(battle: RefCounted) -> Dictionary:
	return {
		"allies": battle.allies.duplicate(true), "enemies": battle.enemies.duplicate(true),
		"reserves": battle.reserves.duplicate(true), "order": Array(battle.order),
		"cursor": battle.cursor, "round_number": battle.round_number, "finished": battle.finished,
		"victory": battle.victory, "last_log": battle.last_log,
		"enemy_damage_scale": battle.enemy_damage_scale, "level_scaling_enabled": battle.level_scaling_enabled,
		"track_participation": battle.track_participation, "household_damage_bonus": battle.household_damage_bonus,
		"trained_tactics": battle.trained_tactics, "participated": battle.participated.duplicate(true)
	}


static func restore(battle: RefCounted, state: Dictionary) -> void:
	battle.last_enemy_strikes.clear()
	battle.allies = state["allies"].duplicate(true)
	battle.enemies = state["enemies"].duplicate(true)
	battle.reserves = state["reserves"].duplicate(true)
	battle.order.assign(state["order"])
	for field in ["cursor", "round_number", "household_damage_bonus"]:
		battle.set(field, int(state[field]))
	for field in ["finished", "victory", "level_scaling_enabled", "track_participation", "trained_tactics"]:
		battle.set(field, bool(state[field]))
	battle.last_log = str(state["last_log"])
	battle.enemy_damage_scale = float(state["enemy_damage_scale"])
	battle.participated = state["participated"].duplicate(true)
