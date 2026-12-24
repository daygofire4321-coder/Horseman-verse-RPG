extends RefCounted
## One practice encounter. Charge belongs to the fighter, never to their team.
const Techniques := preload("res://scripts/blades/techniques.gd")
const Mordred := preload("res://scripts/blades/mordred_boss.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const PassiveAbilities := preload("res://scripts/blades/passive_abilities.gd")
const LIMIT := 100
const MAX_HP := 100
const MAX_TARGET_HP := 122
const PARTNERS := {"calysta":"Excalibur", "clover":"Gram", Techniques.DRAGON:"Gram", Techniques.JACKET:"Excalibur",Techniques.VYRDEN:"White Butterflies"}
var abilities := PassiveAbilities.new()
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
# Finale trials use three independent dummies totaling 300 HP to
# demonstrate the different targeting patterns.
var formation:Array[int]=[]
var formation_max:Array[int]=[]
var selected_target:=1
var last_target:=1
var last_hits:Dictionary={}
var visual_damage:=0
var visual_counter:=0
var helmet_intact:=false
var helmet_just_broke:=false
const TARGET_LABELS:=["Left","Center","Right"]

func _init(chosen: String, learned: Array = [], player_level := 1) -> void:
	fighter = chosen
	helmet_intact=fighter==Techniques.MORDRED
	partner = Techniques.finale_partner(chosen) if Techniques.is_finale(chosen) else PARTNERS.get(chosen, "")
	known_moves = Techniques.starters(chosen) if Techniques.is_finale(chosen) else Techniques.sanitize_known(chosen, learned)
	level = Adventures.MAX_LEVEL if Techniques.is_finale(chosen) else clampi(player_level, 1, Adventures.MAX_LEVEL)
	damage_bonus = level - 1
	max_hp = (112 if fighter == Techniques.DRAGON else (106 if fighter==Techniques.JACKET else (94 if fighter==Techniques.VYRDEN else MAX_HP))) + damage_bonus * 4
	if Techniques.is_finale(fighter):
		max_hp = Techniques.finale_base_hp(fighter) + damage_bonus*4
		max_target_hp = 300
		target_hp = max_target_hp
		if Techniques.is_finale(chosen):
			formation_max=[75,150,75]
			formation=formation_max.duplicate()
	hp = max_hp
	abilities.configure([fighter], {"enemy": "Training dummy"})

func select_target(index:int)->bool:
	if finished() or index<0 or index>=formation.size() or formation[index]<=0:return false
	selected_target=index
	return true

func _damage_target(id:String,amount:int)->String:
	if formation.is_empty():
		target_hp=maxi(0,target_hp-amount)
		return "%d damage" % amount
	last_target=selected_target
	last_hits=Techniques.impact_damage(id,amount,formation,last_target)
	for index in last_hits:
		formation[index]-=int(last_hits[index])
	target_hp=0
	for remaining in formation:target_hp+=remaining
	var parts:=PackedStringArray()
	for index in formation.size():
		if last_hits.has(index):parts.append("%s %d" % [TARGET_LABELS[index],int(last_hits[index])])
	if formation[selected_target]<=0:
		for distance in range(1,formation.size()):
			if selected_target-distance>=0 and formation[selected_target-distance]>0:
				selected_target-=distance
				break
			if selected_target+distance<formation.size() and formation[selected_target+distance]>0:
				selected_target+=distance
				break
	return " / ".join(parts)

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
	abilities.begin_action()
	visual_damage=0;visual_counter=0
	var before_target:=target_hp
	helmet_just_broke=false
	last_hits.clear()
	last_target=selected_target
	var guarding := move == "guard"
	var defensive := guarding or str(technique.get("cue", "")) == "guard"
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
		damage = abilities.attack(fighter, damage, PassiveAbilities.context(hp,max_hp,turn,active_turns>0,defensive))
		note = "%s deals %s." % [technique.name,_damage_target(move,damage)]
		if active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + int(technique.charge))
	elif move == "strike":
		damage = Techniques.basic_damage(fighter,active_turns>0)+damage_bonus
		damage = abilities.attack(fighter, damage, PassiveAbilities.context(hp,max_hp,turn,active_turns>0,defensive))
		note = "Strike deals %s." % _damage_target(move,damage)
		if active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + 25)
	else:
		note = "You brace for the counter."
	if target_hp > 0:
		var ratio := 0.375 if guarding or (Techniques.is_calysta(fighter) and active_turns > 0) else 1.0
		if not technique.is_empty():
			ratio = minf(ratio, float(technique.counter))
		if fighter==Techniques.EXCALIBUR:ratio=minf(ratio,.65)
		var base:=20.0 if Techniques.is_finale(fighter) else 8.0
		if fighter==Techniques.MORDRED and turn%3==0:base=50.0
		var incoming := maxi(1, ceili(base * ratio))
		if fighter==Techniques.MORDRED:
			if helmet_intact and Mordred.heavy(incoming):
				helmet_intact=false;helmet_just_broke=true;incoming=0
				note+=" Fafnir’s Armor absorbed the heavy counter! Helmet shattered."
			else:incoming=maxi(1,ceili(float(incoming)*Mordred.PLAYER_DEFENSE))
		incoming = abilities.defend(fighter, incoming, PassiveAbilities.context(hp,max_hp,turn,active_turns>0,defensive))
		visual_counter = mini(hp,incoming)
		hp = maxi(0, hp - incoming)
		if visual_counter > 0 and hp > 0:
			hp = abilities.recover(fighter, hp, max_hp, turn)
		note += " Counter: %d HP." % visual_counter
		if guarding and active_turns == 0 and not Techniques.is_finale(fighter):
			gauge = mini(LIMIT, gauge + 35)
	if not activated and active_turns > 0:
		active_turns -= 1
	Techniques.tick(cooldowns, move)
	visual_damage=before_target-target_hp
	var feedback:=abilities.feedback()
	if not feedback.is_empty():note += " • " + feedback
	return note
