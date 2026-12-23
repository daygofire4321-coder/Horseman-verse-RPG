extends SceneTree

const BattleEngine := preload("res://scripts/core/party_battle_engine.gd")
const Adventure := preload("res://scripts/core/field_adventure.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _fight(enemy: String, rule: String = "") -> RefCounted:
	var battle := BattleEngine.new()
	var sheets := {}
	var ids := ["fast", "steady", "slow"]
	for i in range(ids.size()):
		var id: String = ids[i]
		sheets[id] = {"id": id, "name": id.capitalize(), "max_hp": 500, "hp": 500,
			"speed": [40, 31, 25][i], "moves": [
				{"id": "attack", "name": "Attack", "kind": "damage", "power": 12}]}
	battle.setup(ids, [], sheets, [enemy])
	# Keep these unit fixtures independent of the encounter catalog's
	# tuning. Integration separately checks actual enemy data and gate.
	if rule != "":
		battle.enemies[0]["boss_rule"] = rule
		battle.enemies[0]["hp"] = 150
		battle.enemies[0]["max_hp"] = 150
		battle.enemies[0]["ai_damage"] = 25
		battle._boss_mark(battle.enemies[0], battle._living_ally_slots(), 0)
	return battle

func _round(battle: RefCounted, guard_id: String = "") -> Array[String]:
	var before: int = battle.round_number
	var actors: Array[String] = []
	while battle.round_number == before and not battle.finished and actors.size() < 3:
		var id := str(battle.current_actor().get("id", ""))
		actors.append(id)
		var move := "boss_guard" if id == guard_id else "attack"
		var outcome: Dictionary = battle.use_move(move, 0)
		_check(bool(outcome.get("ok")), "%s should be able to use %s" % [id, move])
		if not outcome.get("ok"):
			break
	return actors

func _roundtrip(battle: RefCounted) -> RefCounted:
	var restored := BattleEngine.new()
	Adventure.restore(restored, JSON.parse_string(JSON.stringify(Adventure.capture(battle))))
	return restored

func _wyvern() -> void:
	var guarded := _fight("wild_boar", "wyvern_dive")
	var plain := _fight("wild_boar", "wyvern_dive")
	_check("Fast" in guarded.boss_rule_hint(), "Dive telegraphs target before any actions.")
	guarded = _roundtrip(guarded)
	_check("Guard" in guarded.boss_rule_hint(), "Dive mark survives serialized reload.")
	_round(guarded, "fast")
	_round(plain)
	_check(int(guarded.allies[0]["hp"]) > int(plain.allies[0]["hp"]), "Guard soaks the dive.")
	_check("grounded" in guarded.boss_rule_hint(), "Grounded tell appears for the following player round.")
	guarded = _roundtrip(guarded)
	var prior := int(guarded.enemies[0]["hp"])
	guarded.use_move("attack", 0)
	_check(prior - int(guarded.enemies[0]["hp"]) == 16, "A direct 12-power hit gets 4 grounded bonus damage.")
	guarded.use_move("attack", 0)
	guarded.use_move("attack", 0)
	_check(guarded.enemies[0]["boss_phase"] == "marked", "Boss takes flight after one full vulnerable round.")
	_check("Steady" in guarded.boss_rule_hint(), "The next dive rotates its marked slot.")

func _azrael() -> void:
	var guarded := _fight("wild_boar", "azrael_gravity")
	var plain := _fight("wild_boar", "azrael_gravity")
	_check(guarded.order == ["fast", "steady", "slow"], "Normal speed order at battle start.")
	_check("Fast" in guarded.boss_rule_hint(), "Gravity telegraphs its mark before acting.")
	_round(guarded, "fast")
	_round(plain)
	_check(int(guarded.allies[0]["hp"]) > int(plain.allies[0]["hp"]), "Guard reduces gravity damage.")
	_check(guarded.order == ["fast", "steady", "slow"], "Guard denies slow entirely.")
	_check(plain.order == ["steady", "slow", "fast"], "Unblocked gravity slows Fast and reorders allies.")
	_check("slowed" in plain.boss_rule_hint(), "The slow is labeled during the affected round.")
	plain = _roundtrip(plain)
	_check(plain.effective_speed(plain.allies[0]) == 20, "Gravity penalty persists with the battle snapshot.")
	_check(_round(plain) == ["steady", "slow", "fast"], "A slowed character still receives exactly one action.")
	_check(plain.order == ["fast", "steady", "slow"], "Full Speed returns after one round.")
	_check(plain.allies[0]["speed"] == 40, "Gravity never changes a character's base stat.")

func _ordinary() -> void:
	var battle := _fight("wild_boar")
	_check(battle.boss_rule_hint().is_empty(), "Ordinary fights have no boss cues.")
	_check(battle.current_moves().size() == 1, "No general-purpose Guard added to ordinary kits.")
	_round(battle)
	_check(battle.order == ["fast", "steady", "slow"], "Ordinary round ordering is unchanged.")

func _run() -> void:
	_wyvern()
	_azrael()
	_ordinary()
	if failures == 0:
		print("BOSS RULES PASS: telegraphs, counters, grounded timing, gravity ordering, JSON reload and ordinary combat.")
	quit(int(failures > 0))
