extends RefCounted
## Two ally-assisted, multi-target scripted waves for Cliffside.
## HP represents fighting ability, never permission to kill a story character.

const Abilities = preload("res://scripts/core/love_abilities.gd")

var wave: int = 0
var player: Dictionary = {}
var player_hp: int = 0
var player_max_hp: int = 0
var alric_hp: int = 0
var alric: Dictionary = {}
var enemies: Array = []
var round_number := 0
var enemy_damage_multiplier := 1.0


func setup(number: int, difficulty: Dictionary = {}) -> void:
	wave = number
	player = _character("haniel" if number == 1 else "asmodeus")
	player_max_hp = 55 if number == 1 else 95
	player_hp = player_max_hp
	alric_hp = 110 if number == 1 else 45
	alric=_character("alric")
	player["inherited_power"]=str(difficulty.get("inherited_power",""))
	_sync_units()
	round_number = 0
	enemies.clear()
	var hp_scale: float = maxf(0.1, float(difficulty.get("enemy_hp_multiplier", 1.0)))
	enemy_damage_multiplier = maxf(0.0, float(difficulty.get("enemy_damage_multiplier", 1.0)))
	for index in range(2):
		var max_hp:=maxi(1,roundi(34.0*hp_scale))
		enemies.append({"id":"bandit_thug","name":"Thug %d" % [index+1],"hp":max_hp,"max_hp":max_hp,"damage":7})
	if number == 2:
		var max_hp:=maxi(1,roundi(65.0*hp_scale))
		enemies.append({"id":"joren","name":"Joren (Gang Leader)","hp":max_hp,"max_hp":max_hp,"damage":10,"protected":true})


func _character(id: String) -> Dictionary:
	var text: String = "res://data/characters/%s.json" % id
	if not FileAccess.file_exists(text):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(text))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _sync_units() -> void:
	player["hp"]=player_hp;player["max_hp"]=player_max_hp
	alric["hp"]=alric_hp;alric["max_hp"]=110


func _report(logs:Array[String],notes:Array) -> String:
	if not notes.is_empty():logs.append(" • ".join(notes))
	return "\n".join(logs)


func player_moves() -> Array:
	return player.get("moves", [])


func _next_alive() -> int:
	for index in range(enemies.size()):
		var candidate: Dictionary = enemies[index]
		if int(candidate.get("hp", 0)) > 0:
			return index
	return -1


func enemy_summary() -> String:
	var parts: Array[String] = []
	for value in enemies:
		var enemy: Dictionary = value
		var hp := int(enemy.get("hp", 0))
		if hp > 0:
			parts.append("%s: %d HP" % [str(enemy.get("name", "Enemy")), hp])
	return "    |    ".join(parts)


func _strike(index: int, amount: int, notes:Array) -> String:
	var foe: Dictionary = enemies[index]
	var previous: int = int(foe.get("hp", 0))
	amount=Abilities.defend(foe,amount,round_number,false,true,notes)
	foe["hp"] = maxi(0, previous - maxi(0, amount))
	var damage:=previous-int(foe["hp"])
	if damage>0 and int(foe["hp"])>0:Abilities.recover(foe,true,notes)
	enemies[index] = foe
	return "%s takes %d damage." % [str(foe.get("name", "Enemy")), damage]


func take_turn(move_id: String, target_index: int = -1) -> Dictionary:
	var move: Dictionary = {}
	for candidate in player_moves():
		if str(candidate.get("id", "")) == move_id:
			move = candidate
			break
	if move.is_empty():
		return {"finished":false, "message":"That move is unavailable."}

	round_number += 1
	var logs: Array[String] = []
	var notes:Array=[]
	_sync_units()
	var guard := false
	var kind := str(move.get("kind", "damage"))
	var power: int = maxi(0, int(move.get("power", 0)))
	match kind:
		"damage":
			var target := target_index if target_index >= 0 else _next_alive()
			# Reject invalid/dead explicit targets without consuming a turn.
			if target < 0 or target >= enemies.size() or int(enemies[target].get("hp", 0)) <= 0:
				round_number -= 1
				return {"finished":false, "message":"Choose a living enemy."}
			logs.append(str(player.get("name", "Hero")) + " attacks. " + _strike(target,Abilities.attack(player,power,round_number,move_id,false,notes),notes))
		"heal":
			var healed: int = mini(player_max_hp - player_hp, Abilities.heal_power(player,power,false,notes))
			player_hp += healed
			player["hp"]=player_hp
			logs.append("Haniel restores %d HP." % healed)
		"guard":
			guard = true
			logs.append("Asmodeus guards with black ice.")
		_:
			round_number-=1
			return {"finished":false,"message":"That move is unavailable."}

	# Alric fights alongside the POV character, even while injured in Wave 2.
	if alric_hp > 0:
		var other_target := _next_alive()
		if other_target >= 0:
			var alric_damage := 16 if wave == 1 else 9
			logs.append("Alric swings his hammer. " + _strike(other_target,Abilities.attack(alric,alric_damage,round_number,"hammer",false,notes),notes))

	if _next_alive() < 0:
		return {"finished":true, "won":true, "message":_report(logs,notes)}

	for enemy_data in enemies:
		var foe: Dictionary = enemy_data
		if int(foe.get("hp", 0)) <= 0:
			continue
		var base:=Abilities.attack(foe,int(foe.get("damage",7)),round_number,"attack",true,notes)
		var dmg: int = maxi(1,roundi(float(base)*enemy_damage_multiplier))
		if guard:
			dmg = maxi(1, int(round(float(dmg) * 0.35)))
		# Splitting targeting between the two actors makes Alric a real ally.
		if round_number % 2 == 0 and alric_hp > 0:
			dmg=Abilities.defend(alric,dmg,round_number,false,false,notes)
			dmg=mini(alric_hp,dmg)
			alric_hp-=dmg;alric["hp"]=alric_hp
			if dmg>0 and alric_hp>0:alric_hp=Abilities.recover(alric,false,notes)
			logs.append("%s strikes Alric (%d damage)." % [str(foe["name"]), dmg])
		else:
			dmg=Abilities.defend(player,dmg,round_number,guard,false,notes)
			dmg=mini(player_hp,dmg)
			player_hp-=dmg;player["hp"]=player_hp
			if dmg>0 and player_hp>0:player_hp=Abilities.recover(player,false,notes)
			logs.append("%s strikes %s (%d damage)." % [str(foe["name"]), str(player.get("name", "hero")), dmg])

	var lost: bool = player_hp <= 0 or alric_hp <= 0
	# If either active fighter falls, yield to the scripted scene instead of allowing a fallen character to act.
	return {"finished":lost, "won":not lost, "message":_report(logs,notes)}
