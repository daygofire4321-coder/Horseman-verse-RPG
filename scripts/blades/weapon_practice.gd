extends RefCounted
## One practice encounter. Charge belongs to the fighter, never to their team.
const Techniques := preload("res://scripts/blades/techniques.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const LIMIT := 100
const MAX_HP := 100
const MAX_TARGET_HP := 122
const PARTNERS := {"calysta":"Excalibur", "clover":"Gram", Techniques.DRAGON:"Gram", Techniques.JACKET:"Excalibur",Techniques.VYRDEN:"White Butterflies"}
var fighter := ""
var partner := ""
var gauge := 0
var turn := 0
var hp := MAX_HP
var max_hp := MAX_HP
var level := 1
var damage_bonus := 0
var max_target_hp := MAX_TARGET_HP
var target_hp := MAX_TARGET_HP
var active_turns := 0
var known_moves: Array = []
var cooldowns: Dictionary = {}

func _init(chosen: String, learned: Array = [], player_level := 1) -> void:
	fighter = chosen
	partner = Techniques.finale_partner(chosen) if Techniques.is_finale(chosen) else PARTNERS.get(chosen, "")
	known_moves = Techniques.starters(chosen) if Techniques.is_finale(chosen) else Techniques.sanitize_known(chosen, learned)
	level = Adventures.MAX_LEVEL if Techniques.is_finale(chosen) else clampi(player_level, 1, Adventures.MAX_LEVEL)
	damage_bonus = level - 1
	max_hp = (112 if fighter == Techniques.DRAGON else (106 if fighter==Techniques.JACKET else (94 if fighter==Techniques.VYRDEN else MAX_HP))) + damage_bonus * 4
	if Techniques.is_finale(fighter):
		max_hp = Techniques.finale_base_hp(fighter) + damage_bonus*4
		max_target_hp = 300
		target_hp = max_target_hp
	hp = max_hp

func finished() -> bool:
	return hp == 0 or target_hp == 0

func can_activate() -> bool:
	return not Techniques.is_finale(fighter) and partner != "" and not finished() and gauge == LIMIT and active_turns == 0

func unavailable(move: String) -> String:
	return Techniques.unavailable(fighter, move, known_moves, cooldowns, active_turns > 0)

func can_use(move: String) -> bool:
	return not finished() and unavailable(move).is_empty()

func act(move: String) -> String:
	var technique := Techniques.definition(move)
	if finished() or partner == "" or (move not in ["strike", "guard", "activate"] and not can_use(move)):
		return ""
	if move == "activate" and not can_activate():
		return ""
	turn += 1
	var guarding := move == "guard"
	var activated := move == "activate"
	var damage := 0
	var note := ""
	if activated:
		active_turns = 2
		gauge = 0
		note = "%s answers! %s for the next 2 turns." % [partner,
			"A protective ward holds" if Techniques.is_calysta(fighter) else "Your strikes burn stronger"]
	elif not technique.is_empty():
		damage = int(technique.damage) + damage_bonus
		target_hp = maxi(0, target_hp - damage)
		note = "%s deals %d damage." % [technique.name, damage]
		if active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + int(technique.charge))
	elif move == "strike":
		damage = Techniques.basic_damage(fighter,active_turns>0)+damage_bonus
		target_hp = maxi(0, target_hp - damage)
		note = "Strike deals %d damage." % damage
		if active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + 25)
	else:
		note = "You brace for the counter."
	if target_hp > 0:
		var ratio := 0.375 if guarding or (Techniques.is_calysta(fighter) and active_turns > 0) else 1.0
		if not technique.is_empty():
			ratio = minf(ratio, float(technique.counter))
		if fighter==Techniques.EXCALIBUR:ratio=minf(ratio,.65)
		var incoming := maxi(1, ceili((20.0 if Techniques.is_finale(fighter) else 8.0) * ratio))
		hp = maxi(0, hp - incoming)
		note += " Counter: %d HP." % incoming
		if guarding and active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + 35)
	if not activated and active_turns > 0:
		active_turns -= 1
	Techniques.tick(cooldowns, move)
	return note
