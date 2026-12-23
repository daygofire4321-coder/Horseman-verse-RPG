extends "res://scripts/core/duel_engine.gd"
## The intact powers in the opening are a self-contained encounter. Neither
## this HP pool nor its move list is written back to the survival campaign.

const FULL_POWER_LEVEL := 9
const FULL_POWER_HP := 164
const MODES := {
	"story": [145, 19, 36],
	"normal": [164, 28, 58],
	"hard": [192, 34, 67],
	"nightmare": [228, 39, 78],
}
const KITS := {
	"asmodeus": [
		["obsidian_cataclysm", "Obsidian Cataclysm", "Cataclysm"],
		["hellfire_crown", "Hellfire Crown", "Crown"],
	],
	"haniel": [
		["heavenpiercer", "Heavenpiercer", "Heavenpiercer"],
		["seraphic_volley", "Seraphic Volley", "Volley"],
	],
}
const COUNTER_BONUS := 30

var round_number := 1
var cooldown := 0
var counter_ready := false
var ended := false
var won := false
var reply_power := 28
var charged_power := 58


func setup(player_data: Dictionary, enemy_data: Dictionary, difficulty: Dictionary = {}) -> void:
	var lead := player_data.duplicate(true)
	var rival := enemy_data.duplicate(true)
	var limit: Array = MODES.get(str(difficulty.get("id", "normal")), MODES["normal"])
	lead["max_hp"] = FULL_POWER_HP
	rival["max_hp"] = limit[0]
	var kit: Array = KITS.get(str(lead.get("id", "")), KITS["asmodeus"])
	lead["moves"] = [
		{"id": "attack", "name": "Attack", "short": "Attack", "kind": "damage", "power": 28},
		{"id": kit[0][0], "name": kit[0][1], "short": kit[0][2], "kind": "damage", "power": 46},
		{"id": kit[1][0], "name": kit[1][1], "short": kit[1][2], "kind": "damage", "power": 61, "cooldown": 2},
		{"id": "episode_zero_guard", "name": "Guard", "short": "Guard", "kind": "guard", "power": 0},
	]
	super.setup(lead, rival, {})
	enemy_level = FULL_POWER_LEVEL
	round_number = 1
	cooldown = 0
	counter_ready = false
	ended = false
	won = false
	reply_power = int(limit[1])
	charged_power = int(limit[2])


func charging() -> bool:
	return round_number % 3 == 0


func forecast() -> String:
	if charging():
		return "%s is charging! Guard to brace and power up your next hit." % enemy["name"]
	if counter_ready:
		return "Counter ready: +%d damage on your next attack." % COUNTER_BONUS
	return ""


func can_use(move_id: String) -> bool:
	var move := _find_move(move_id)
	return not ended and not move.is_empty() and (int(move.get("cooldown", 0)) == 0 or cooldown == 0)


func take_turn(move_id: String) -> Dictionary:
	if ended:
		return _outcome("The clash is decided.", true, won)
	if not can_use(move_id):
		return _outcome("That move is not ready.")
	last_enemy_action = ""
	last_player_delta = 0
	last_enemy_delta = 0
	var move := _find_move(move_id)
	var actor := str(player["name"])
	var rival := str(enemy["name"])
	var guard: bool = move["kind"] == "guard"
	var charged := charging()
	var moves_cooldown := int(move.get("cooldown", 0))
	cooldown = moves_cooldown if moves_cooldown > 0 else maxi(0, cooldown - 1)
	var report := "%s braces." % actor
	if not guard:
		var damage := int(move["power"]) + (COUNTER_BONUS if counter_ready else 0)
		counter_ready = false
		var before := enemy_hp
		enemy_hp = maxi(0, enemy_hp - damage)
		last_player_delta = enemy_hp - before
		report = "%s uses %s for %d damage." % [actor, move["name"], -last_player_delta]
		if enemy_hp == 0:
			ended = true
			won = true
			return _outcome(report, true, true)
	var reply := charged_power if charged else reply_power
	last_enemy_action = "charged" if charged else "strike"
	if guard:
		reply = ceili(float(reply) * 0.24)
		counter_ready = counter_ready or charged
	var before := player_hp
	player_hp = maxi(0, player_hp - reply)
	last_enemy_delta = player_hp - before
	report += "\n%s %s for %d damage." % [rival,
		"unleashes a charged strike" if charged else "strikes", -last_enemy_delta]
	round_number += 1
	ended = player_hp == 0
	return _outcome(report, ended, false)
