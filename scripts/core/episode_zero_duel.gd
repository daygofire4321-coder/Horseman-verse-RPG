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
# Reward the telegraphed guard enough to overcome the full-power rival’s
# native mitigation/recovery on Nightmare, without improving strike spam.
const COUNTER_BONUS := 42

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
	lead["full_power"]=true
	rival["full_power"]=true
	lead.erase("inherited_power")
	rival.erase("inherited_power")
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
	last_player_recovered = 0
	last_enemy_recovered = 0
	_sync_units()
	var notes:Array=[]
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
		damage=Abilities.attack(player,damage,round_number,move_id,false,notes)
		damage=Abilities.defend(enemy,damage,round_number,false,true,notes)
		_hit_enemy(damage,notes)
		report = "%s uses %s for %d damage." % [actor, move["name"], -last_player_delta]
		if enemy_hp == 0:
			ended = true
			won = true
			return _outcome(_passive_text(report,notes), true, true)
	var reply := Abilities.attack(enemy,charged_power if charged else reply_power,round_number,"attack",true,notes)
	last_enemy_action = "charged" if charged else "strike"
	if guard:
		reply = ceili(float(reply) * 0.24)
		counter_ready = counter_ready or charged
	_hit_player(reply,guard,notes)
	report += "\n%s %s for %d damage." % [rival,
		"unleashes a charged strike" if charged else "strikes", -last_enemy_delta]
	round_number += 1
	ended = player_hp == 0
	return _outcome(_passive_text(report,notes), ended, false)
