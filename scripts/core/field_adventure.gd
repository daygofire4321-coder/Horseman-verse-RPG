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
		"track_participation": battle.track_participation, "household_damage_bonus": battle.household_damage_bonus,"household_defense_bonus":battle.household_defense_bonus,"household_speed_bonus":battle.household_speed_bonus,"household_slow_resistance":battle.household_slow_resistance,
		"trained_tactics": battle.trained_tactics, "participated": battle.participated.duplicate(true),
		"bond_enabled": battle.bond_enabled, "bond_definitions": battle.bond_definitions.duplicate(true),
		"bond_gain_percent": battle.bond_gain_percent,
		"bond_gauges": battle.bond_gauges.duplicate(true), "bond_used": battle.bond_used.duplicate(true),
		"bond_spent": battle.bond_spent.duplicate(true), "ally_guards": battle.ally_guards.duplicate(true)
	}


static func restore(battle: RefCounted, state: Dictionary) -> void:
	battle.last_enemy_strikes.clear()
	battle.allies = state["allies"].duplicate(true)
	battle.enemies = state["enemies"].duplicate(true)
	battle.reserves = state["reserves"].duplicate(true)
	battle.order.assign(state["order"])
	for field in ["cursor", "round_number", "household_damage_bonus","household_defense_bonus","household_speed_bonus","household_slow_resistance"]:
		battle.set(field, int(state.get(field,0)))
	for field in ["finished", "victory", "level_scaling_enabled", "track_participation", "trained_tactics"]:
		battle.set(field, bool(state[field]))
	battle.last_log = str(state["last_log"])
	battle.enemy_damage_scale = float(state["enemy_damage_scale"])
	battle.participated = state["participated"].duplicate(true)

	# Saves made before this feature safely resume their current fight with
	# no bond state. New battles derive unlocks from the existing chapter.
	battle.bond_enabled = bool(state.get("bond_enabled", false))
	battle.bond_definitions.assign(state.get("bond_definitions", []).duplicate(true))
	battle.bond_gain_percent = int(state.get("bond_gain_percent", 100))
	battle.bond_gauges = state.get("bond_gauges", {}).duplicate(true)
	battle.bond_used = state.get("bond_used", {}).duplicate(true)
	battle.bond_spent = state.get("bond_spent", {}).duplicate(true)
	battle.ally_guards = state.get("ally_guards", {}).duplicate(true)
	battle.last_bond_resolution.clear()
