extends RefCounted
## Shared level math for protagonists and companions. Saved levels and
## carried EXP retain their original thresholds and +8 HP per level.
## This operates on one progression dictionary and never writes a save.

static func xp_to_next(level: int) -> int:
	return 30 * maxi(1, level)


static func raise_to_floor(progress: Dictionary, minimum: int, base_hp: int = 100) -> Dictionary:
	var level := maxi(1, int(progress.get("level", 1)))
	var grants := 0
	for step in range(level, minimum):
		grants += xp_to_next(step)
	return grant_xp(progress, grants, base_hp)


static func grant_xp(progress: Dictionary, gained: int, base_hp: int = 100) -> Dictionary:
	var result := progress.duplicate(true)
	var level := maxi(1, int(result.get("level", 1)))
	var xp := maxi(0, int(result.get("xp", 0))) + maxi(0, gained)
	var maximum := maxi(1, int(result.get("max_hp", base_hp)))
	var hp := clampi(int(result.get("hp", maximum)), 0, maximum)
	var levels := 0
	while xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		maximum += 8
		hp = mini(maximum, hp + 8)
		levels += 1
	result["level"] = level
	result["xp"] = xp
	result["hp"] = hp
	result["max_hp"] = maximum
	return {"progress":result, "levels":levels}
