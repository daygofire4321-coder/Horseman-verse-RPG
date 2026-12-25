extends RefCounted
## Self-contained Blades encounter. The story controller owns checkpoint writes;
## this engine never touches any save, including practice and Love Beyond.
const Morgan := preload("res://scripts/blades/morgan_boss.gd")
const Mordred := preload("res://scripts/blades/mordred_boss.gd")
const Techniques := preload("res://scripts/blades/techniques.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const Passive := preload("res://scripts/blades/passive_abilities.gd")
var abilities = Passive.new()
const LIMIT := 100
const PARTNERS := {"clover": "Gram", "calysta": "Excalibur", Techniques.DRAGON: "Gram", Techniques.JACKET:"Excalibur", Techniques.VYRDEN:"White Butterflies"}
const MODES := {
	"story": Vector2(0.75, 0.65),
	"normal": Vector2(1.0, 1.0),
	"hard": Vector2(1.12, 1.20),
	"nightmare": Vector2(1.23, 1.40),
}

var spec: Dictionary = {}
var difficulty := "normal"
var fighter := ""
var partner := ""
var enemy := ""
var outcome := "win"
var narrative := ""
var max_hp := 100
var level := 1
var damage_bonus := 0
var hp := 100
var max_target_hp := 1
var target_hp := 1
var enemy_attack := 1
var gauge := 0
var active_turns := 0
var turn := 0
var turn_limit := 0
var last_damage := 0
var last_counter := 0
# Only used by the authored Lerna boss. All other encounters stay unchanged.
var hydra_actor := "clover_dragon"
var hydra_ally_actor := "calysta"
var hydra_round := 1
var hydra_bond := 0
var hydra_attacks := 0
var hydra_guard: Dictionary = {}
var hydra_ally_max_hp := 100
var hydra_ally_hp := 100
var hydra_ally_level := 1
var hydra_ally_gauge := 0
var hydra_ally_blade_turns := 2
var hydra_ally_moves: Array = []
var hydra_ally_cooldowns: Dictionary = {}
var hydra_last_actor := ""
var hydra_last_counter := 0
var hydra_last_ally_counter := 0
var hydra_last_regenerated := 0
var message := ""
var result := ""
var configured := false
var allow_blade := true
var known_moves: Array = []
var cooldowns: Dictionary = {}
var helmet_intact:=false
var helmet_just_broke:=false
# The canonical finale never inherits practice-boss outcomes.
var enemy_helmet:=false
var enemy_helmet_broke:=false
var finale_reflected:=false
var finale_status:Dictionary={}
var finale_last_spell:Dictionary={}
var finale_poison_hit:=0

## The initial blade state is intentional for a canon scene where its wielder
## already drew the weapon. Like practice, summons last two subsequent turns.
func configure(data: Dictionary, mode: String = "normal") -> bool:
	configured = false
	result = ""
	message = ""
	fighter = str(data.get("fighter", ""))
	helmet_intact=fighter==Techniques.MORDRED;helmet_just_broke=false
	partner = Techniques.finale_partner(fighter) if Techniques.is_finale(fighter) else str(PARTNERS.get(fighter, ""))
	enemy = str(data.get("enemy", "")).strip_edges()
	outcome = str(data.get("outcome", "win"))
	narrative = str(data.get("narrative", ""))
	if fighter == "arthur" and data.get("id") == "ch17_clarent_duel" and data.get("memory_duel", false) and outcome == "scripted_loss":
		partner = "Clarent"
	if partner.is_empty() or enemy.is_empty() or outcome not in ["win", "survive", "scripted_loss"]:
		return false
	var raw_hp: int = _bounded_int(data.get("enemy_hp", 0), 0, 2000)
	var raw_attack: int = _bounded_int(data.get("enemy_attack", 0), 0, 200)
	if raw_hp <= 0 or raw_attack <= 0:
		return false
	spec = data.duplicate(true)
	enemy_helmet=is_finale_duet();enemy_helmet_broke=false
	finale_reflected=false;finale_status.clear();finale_last_spell.clear();finale_poison_hit=0
	difficulty = mode.to_lower() if MODES.has(mode.to_lower()) else "normal"
	var scale: Vector2 = MODES[difficulty]
	level = Adventures.MAX_LEVEL if Techniques.is_finale(fighter) else (_bounded_int(data.get("player_level", 1), 1, Adventures.MAX_LEVEL) if outcome == "win" or is_morgan_duel() or is_finale_duet() else 1)
	damage_bonus = level - 1
	max_hp = maxi(1, _bounded_int(data.get("player_hp", Techniques.finale_base_hp(fighter) if Techniques.is_finale(fighter) else 100), 1, 300)) + 4 * damage_bonus
	hp = max_hp
	# Keep optional enemies relevant as the player grows; never scale a
	# scripted story encounter to new daily stats.
	if bool(data.get("daily_adventure", false)):
		# Optional solo fights should teach weapon charge and guarding,
		# not always be a string of unpowered strikes. Keep Story gentle
		# and retain a real advantage from earned levels.
		var pressure:Vector2i={"story":Vector2i(0,0),"normal":Vector2i(6,1),"hard":Vector2i(12,2),"nightmare":Vector2i(18,4)}.get(difficulty,Vector2i.ZERO)
		raw_hp += 3 * damage_bonus + pressure.x
		raw_attack += int(float(damage_bonus) / 3.0) + pressure.y
	max_target_hp = maxi(1, roundi(raw_hp * scale.x))
	target_hp = max_target_hp
	enemy_attack = maxi(1, roundi(raw_attack * scale.y))
	turn_limit = 0 if outcome == "win" else maxi(1, _bounded_int(data.get("turns", 3), 1, 20))
	gauge = 0
	allow_blade = fighter != "arthur" and not Techniques.is_finale(fighter) and data.get("allow_blade", true) != false
	active_turns = 2 if allow_blade and data.get("initial_blade", false) == true else 0
	known_moves = Techniques.starters(fighter) if Techniques.is_finale(fighter) else (Techniques.sanitize_known(fighter, data.get("known_moves", [])) if allow_blade and outcome != "scripted_loss" else [])
	cooldowns.clear()
	turn = 0
	last_damage = 0
	last_counter = 0
	if is_duet():
		hydra_actor = Techniques.DRAGON
		hydra_round = 1; hydra_bond = 0; hydra_attacks = 0
		hydra_guard.clear()
		hydra_ally_actor=str(data.get("ally_fighter","calysta"))
		if is_finale_duet():
			hydra_ally_actor=Techniques.EXCALIBUR;active_turns=2
		elif hydra_ally_actor not in ["calysta",Techniques.JACKET]:hydra_ally_actor="calysta"
		hydra_ally_level = _bounded_int(data.get("ally_level",1),1,Adventures.MAX_LEVEL)
		hydra_ally_max_hp = (Techniques.finale_base_hp(Techniques.EXCALIBUR) if is_finale_duet() else (106 if hydra_ally_actor==Techniques.JACKET else 100)) + 4*(hydra_ally_level-1)
		hydra_ally_hp=hydra_ally_max_hp
		hydra_ally_gauge=0; hydra_ally_blade_turns=0 if is_finale_duet() else 2
		hydra_ally_moves=Techniques.sanitize_known(hydra_ally_actor,data.get("ally_moves",[]))
		hydra_ally_cooldowns.clear()
		hydra_last_actor="";hydra_last_counter=0;hydra_last_ally_counter=0;hydra_last_regenerated=0
	abilities.configure([fighter,hydra_ally_actor] if is_duet() else [fighter],spec,difficulty)
	configured = true
	return true


static func _bounded_int(value: Variant, lower: int, upper: int) -> int:
	if not (value is int or value is float):
		return lower
	if value is float and not is_finite(value):
		return lower
	return int(clampf(float(value), float(lower), float(upper)))


func finished() -> bool:
	return not configured or not result.is_empty()


## Canon loss and survival are authored continuations rather than failed
## challenges. A must-win encounter that actually KOs the lead can be retried.
func success() -> bool:
	return configured and result in ["victory", "survived", "story_defeat"]


func can_activate() -> bool:
	return configured and allow_blade and not finished() and not (is_finale_duet() and hydra_actor==hydra_ally_actor) and current_gauge() == LIMIT and current_blade_turns() == 0


func unavailable(move: String) -> String:
	if is_morgan_finale() and move=="magics_true_nature" and not finale_reflected:return "Reflect needles first"
	if is_finale_duet():
		return Techniques.unavailable(hydra_actor,move,current_known_moves(),current_cooldowns(),hydra_actor==hydra_ally_actor or current_blade_turns()>0)
	if is_hydra():
		if Techniques.definition(move).get("form","")=="normal":return "Blade drawn"
		return Techniques.unavailable(hydra_actor,move,current_known_moves(),current_cooldowns(),true)
	var entry := Techniques.definition(move)
	if bool(spec.get("always_blade", false)) and entry.get("form", "") == "normal":
		return "Unarmed only"
	return Techniques.unavailable(fighter, move, known_moves, cooldowns, active_turns > 0 or bool(spec.get("always_blade", false)))

func can_use(move: String) -> bool:
	return not finished() and unavailable(move).is_empty()

# An authored holdout, not a killable main antagonist. Dramatic spike
# counters are visible one exchange in advance; defensive skill is rewarded.
func is_morgan_duel() -> bool:
	return spec.get("id", "") == "ch22_morgan_duel" and fighter == Techniques.VYRDEN and outcome == "survive"

func is_first_clash()->bool:
	return bool(spec.get("secret_first_clash",false)) and spec.get("id","")=="first_clash" and fighter=="calysta"

func first_clash_attack(exchange:int)->String:
	return ["Claw swipe","Black fireball","Retreating strike"][posmod(exchange-1,3)]

func first_clash_telegraph()->String:
	match first_clash_attack(turn+1):
		"Black fireball":return "Crimson glows in his mouth • GUARD!"
		"Retreating strike":return "His flames fade • opening to strike"
		_:return "The stranger raises his scaled claw"

func morgan_telegraph() -> String:
	return "Black particles condense — guard the spike!" if (turn + 1) % 2 == 0 else "Morgan gathers raw magic"

# Encounter-local passive triggers never modify checkpoint or progression state.
func _enemy_ctx(exchange:int)->Dictionary:
	return Passive.context(target_hp,max_target_hp,exchange)

func _actor_ctx(actor:String,exchange:int,powered:=false,guarding:=false,covering:=false)->Dictionary:
	var ally:=is_duet() and actor==hydra_ally_actor
	return Passive.context(hydra_ally_hp if ally else hp,hydra_ally_max_hp if ally else max_hp,exchange,powered,guarding,covering)

func _append_passives(note:String)->String:
	var feedback:String=abilities.feedback()
	return note if feedback.is_empty() else note+" ["+feedback+"]"

func _outgoing(actor:String,amount:int,exchange:int,powered:bool,cap:int,armor:=1.0)->int:
	if amount<=0 or cap<=0:return 0
	amount=abilities.attack(actor,amount,_actor_ctx(actor,exchange,powered))
	amount=maxi(1,roundi(float(amount)*armor))
	return mini(cap,abilities.defend(Passive.ENEMY,amount,_enemy_ctx(exchange)))

func _incoming(force:float,ratio:float,exchange:int,hit_scale:=1.0)->int:
	# Enemy passive bonuses are applied to the full blow before the
	# native ward or guard scales the hit.
	var raw:=maxi(1,ceili(force))
	raw=abilities.attack(Passive.ENEMY,raw,_enemy_ctx(exchange))
	# Preserve exact native rounding when no passive modifies the blow.
	return maxi(1,ceili((force+float(raw-maxi(1,ceili(force))))*ratio*hit_scale))

func _take_hit(actor:String,incoming:int,exchange:int,guarding:=false,covering:=false)->int:
	if incoming<=0:return 0
	var ally:=is_duet() and actor==hydra_ally_actor
	var current:=hydra_ally_hp if ally else hp
	if current<=0:return 0
	var amount:int=abilities.defend(actor,incoming,_actor_ctx(actor,exchange,false,guarding,covering))
	amount=mini(current,amount)
	current=abilities.recover(actor,current-amount,hydra_ally_max_hp if ally else max_hp,exchange)
	if ally:hydra_ally_hp=current
	else:hp=current
	return amount

func act(move: String) -> String:
	if is_finale_duet():return _act_finale_duet(move)
	if is_finale_holdout():return _act_finale_solo(move)
	if is_hydra(): return _act_hydra(move)
	var technique := Techniques.definition(move)
	if finished() or (move not in ["strike", "guard", "activate"] and not can_use(move)):
		return ""
	if move == "activate" and not can_activate():
		return ""
	abilities.begin_action()
	turn += 1
	helmet_just_broke=false
	last_damage = 0
	last_counter = 0
	var active_before := active_turns > 0
	var guarding := move == "guard"
	var activated := move == "activate"
	var note := ""
	if activated:
		active_turns = 2
		gauge = 0
		note = "Vyrden’s butterflies turn white. Empowered: 2 turns." if fighter == Techniques.VYRDEN else "%s answers. Blade mode: 2 turns." % partner
	elif not technique.is_empty():
		last_damage = _outgoing(fighter,int(technique.damage)+damage_bonus,turn,active_before,maxi(0,target_hp-(1 if is_morgan_duel() or outcome=="scripted_loss" else 0)))
		target_hp -= last_damage
		note = "%s deals %d damage." % [technique.name, last_damage]
		if allow_blade and not active_before:
			gauge = mini(LIMIT, gauge + int(technique.charge))
	elif move == "strike":
		var power := Techniques.basic_damage(fighter,active_before)+damage_bonus
		if fighter == "arthur":
			power = 34 if turn % 2 == 0 else 26
		# The canon interrupt isn't an enemy the player can kill. Preserve
		# the attack and its damage without allowing a contradictory victory.
		last_damage = _outgoing(fighter,power,turn,active_before,maxi(0,target_hp-(1 if outcome=="scripted_loss" or is_morgan_duel() else 0)))
		target_hp -= last_damage
		note = ("Clarent’s golden wave deals %d damage." if fighter == "arthur" and turn % 2 == 0 else "Strike deals %d damage.") % last_damage
		if allow_blade and not active_before:
			gauge = mini(LIMIT, gauge + 25)
	else:
		note = "You brace against the next attack."
	if target_hp > 0:
		var ward := Techniques.is_calysta(fighter) and active_turns > 0
		var ratio := 0.375 if guarding or ward else 1.0
		if fighter==Techniques.EXCALIBUR:ratio=minf(ratio,.65)
		if not technique.is_empty():
			ratio = minf(ratio, float(technique.counter))
		var force_multiplier := 1.5 if is_morgan_duel() and turn % 2 == 0 else 1.0
		if is_first_clash():force_multiplier=[.92,1.75,.58][posmod(turn-1,3)]
		var incoming:=_incoming(float(enemy_attack)*force_multiplier,ratio,turn)
		if fighter==Techniques.MORDRED:
			if helmet_intact and Mordred.heavy(incoming):
				incoming=0;helmet_intact=false;helmet_just_broke=true
				note+=" Fafnir’s Armor shattered!"
			else:incoming=maxi(1,ceili(float(incoming)*Mordred.PLAYER_DEFENSE))
		last_counter = _take_hit(fighter,incoming,turn,guarding or (not technique.is_empty() and float(technique.counter)<1.0))
		note += (" %s: %d HP." % [first_clash_attack(turn),last_counter]) if is_first_clash() else (" %s counters: %d HP." % [enemy, last_counter])
		if allow_blade and guarding and not active_before:
			gauge = mini(LIMIT, gauge + 35)
	if not activated and active_before:
		active_turns -= 1
	# Authored fixed-outcome encounters end promptly and unambiguously.
	if outcome == "scripted_loss" and (turn >= turn_limit or hp <= 0):
		result = "story_defeat"
		hp = 0
		note += " The story interruption ends the fight."
	elif is_morgan_duel():
		if hp <= 0:
			result = "retry"
			note += " Retry the holdout and guard the particle spikes."
		elif turn >= turn_limit:
			result = "survived"
			note += " Vyrden finds an opening."
	elif outcome == "survive" and (turn >= turn_limit or target_hp <= 0 or hp <= 0):
		result = "survived"
		note += " The encounter moves into its story resolution."
	elif outcome == "win":
		if target_hp <= 0:
			result = "victory"
			note += " Victory!"
		elif hp <= 0:
			result = "retry"
			note += " Retry this encounter to continue."
	Techniques.tick(cooldowns, move)
	message = _append_passives(note)
	return message

## Lerna: two separately controlled allies, one enemy turn after the pair.
## Normal strikes cannot sever every neck at once. The finishing move
## requires both living fighters, a full Bond gauge and exposed necks.
func is_hydra() -> bool:
	return bool(spec.get("hydra_duet",false))

func current_known_moves() -> Array:
	return hydra_ally_moves if is_duet() and hydra_actor==hydra_ally_actor else known_moves

func current_cooldowns() -> Dictionary:
	return hydra_ally_cooldowns if is_duet() and hydra_actor==hydra_ally_actor else cooldowns

func current_gauge() -> int:
	return hydra_ally_gauge if is_duet() and hydra_actor==hydra_ally_actor else gauge

func current_blade_turns() -> int:
	return hydra_ally_blade_turns if is_duet() and hydra_actor==hydra_ally_actor else active_turns

func can_bond_finish() -> bool:
	return is_hydra() and not finished() and hydra_actor==Techniques.DRAGON and hp>0 and hydra_ally_hp>0 and hydra_bond>=LIMIT and target_hp<=ceili(max_target_hp*.35)

func hydra_telegraph() -> String:
	return "Emerald inferno • both allies" if hydra_round%3==0 else ("Crushing bite • Clover" if hydra_round%2==1 else "Crushing bite • Calysta")

func _act_hydra(move: String) -> String:
	if finished():return ""
	if move=="bond":
		if not can_bond_finish():return ""
		abilities.begin_action()
		hydra_last_actor="both";last_damage=target_hp;target_hp=0
		hydra_bond=0;gauge=0;hydra_ally_gauge=0
		last_counter=0;hydra_last_counter=0;hydra_last_ally_counter=0
		turn+=2;result="victory"
		message="Clover and Calysta cross their blades at the neck bases! The Hydra cannot regenerate."
		return message
	if move not in ["strike","guard","guard_ally","activate"] and not can_use(move):return ""
	if move=="activate" and not can_activate():return ""
	abilities.begin_action()
	var is_cali:=hydra_actor==hydra_ally_actor
	var actor:=hydra_actor
	var partner_actor:=Techniques.DRAGON if is_cali else hydra_ally_actor
	var powered:=current_blade_turns()>0
	var entry:=Techniques.definition(move)
	var actor_level:=hydra_ally_level if is_cali else level
	var bonus:=actor_level-1
	var damage:=0
	var charge:=0
	var note:=Techniques.display_name(actor)+": "
	last_damage=0;last_counter=0
	hydra_last_counter=0;hydra_last_ally_counter=0;hydra_last_regenerated=0
	hydra_last_actor=actor
	if move=="activate":
		if is_cali:hydra_ally_blade_turns=2;hydra_ally_gauge=0
		else:active_turns=2;gauge=0
		note+="weapon power renewed."
	elif move=="guard_ally":
		hydra_guard[actor]={"ally":partner_actor,"ratio":0.40}
		note+="protects "+Techniques.display_name(partner_actor)+"."
	elif move=="guard":
		hydra_guard[actor]={"ally":"","ratio":0.35}
		charge=35
		note+="braces."
	else:
		damage=(int(entry.damage) if not entry.is_empty() else Techniques.basic_damage(actor,powered))+bonus
		charge=int(entry.charge) if not entry.is_empty() else 25
		if not entry.is_empty() and float(entry.counter)<1.0:
			hydra_guard[actor]={"ally":"","ratio":float(entry.counter)}
		last_damage=_outgoing(actor,damage,hydra_round,powered,maxi(0,target_hp-1))
		target_hp-=last_damage;hydra_attacks+=1
		hydra_bond=mini(LIMIT,hydra_bond+18)
		note+=("%s breaks %d of the Hydra's defense." % [entry.name if not entry.is_empty() else "Strike",last_damage])
		if target_hp<=1:note+=" The necks keep regenerating — finish together!"
	if not powered and move!="activate":
		if is_cali:hydra_ally_gauge=mini(LIMIT,hydra_ally_gauge+charge)
		else:gauge=mini(LIMIT,gauge+charge)
	if powered and move!="activate":
		if is_cali:hydra_ally_blade_turns-=1
		else:active_turns-=1
	Techniques.tick(current_cooldowns(),move)
	turn+=1
	if not is_cali:
		hydra_actor=hydra_ally_actor
		message=_append_passives(note)
		return message
	# Enemy turn after BOTH fighters have acted. A coordinated pair of
	# attacks prevents the regeneration tick; choosing defense has a cost.
	if hydra_attacks<2 and target_hp<max_target_hp:
		hydra_last_regenerated=mini(8,max_target_hp-target_hp)
		target_hp+=hydra_last_regenerated
		note+=" The Hydra regenerates %d defense." % hydra_last_regenerated
	var targets:Array=[Techniques.DRAGON,hydra_ally_actor] if hydra_round%3==0 else ([Techniques.DRAGON] if hydra_round%2==1 else [hydra_ally_actor])
	for raw_target in targets:
		var target:=str(raw_target)
		var protector:=hydra_ally_actor if target==Techniques.DRAGON else Techniques.DRAGON
		var guard_row:Dictionary=hydra_guard.get(target,{})
		var protect_row:Dictionary=hydra_guard.get(protector,{})
		var receiver:String=target
		var ratio:=float(guard_row.get("ratio",1.0)) if str(guard_row.get("ally","")).is_empty() else 1.0
		if target==hydra_ally_actor and hydra_ally_blade_turns>0:ratio=minf(ratio,.55)
		if str(protect_row.get("ally",""))==target:
			receiver=protector
			ratio=float(protect_row.get("ratio",.4))
			hydra_bond=mini(LIMIT,hydra_bond+10)
			note+=" "+Techniques.display_name(protector)+" intercepts!"
		var incoming:=_incoming(float(enemy_attack)*(1.4 if hydra_round%3==0 else 1.0),ratio,hydra_round)
		incoming=_take_hit(receiver,incoming,hydra_round,receiver==target and str(guard_row.get("ally","")).is_empty() and guard_row.has("ratio"),receiver!=target)
		if receiver==Techniques.DRAGON:hydra_last_counter+=incoming
		else:hydra_last_ally_counter+=incoming
	last_counter=hydra_last_counter+hydra_last_ally_counter
	note+=" Hydra counters: %d / %d HP." % [hydra_last_counter,hydra_last_ally_counter]
	hydra_round+=1;hydra_actor=Techniques.DRAGON
	hydra_attacks=0;hydra_guard.clear()
	if hp<=0 or hydra_ally_hp<=0:
		result="retry";note+=" Both are needed for the finishing strike. Retry."
	message=_append_passives(note)
	return message

# Chapter 23: two allies hold off a foe they refuse/cannot kill.
func is_finale_duet()->bool:
	return str(spec.get("id",""))=="ch23_mordred_duet" and fighter==Techniques.DRAGON and outcome=="survive"
func is_duet()->bool:return is_hydra() or is_finale_duet()
func is_morgan_finale()->bool:
	return str(spec.get("id",""))=="ch24_morgan_finale" and fighter==Techniques.STAFFLESS and outcome=="survive"
func is_mordred_finale()->bool:
	return str(spec.get("id",""))=="ch25_mordred_finale" and fighter==Techniques.CORRUPTED and outcome=="survive"
func is_finale_holdout()->bool:return is_morgan_finale() or is_mordred_finale()
func finale_enemy_action()->Dictionary:
	if is_morgan_finale():
		if finale_reflected:return {"id":"reflected","name":"Morgan trapped in her own needles","scope":"none","power":0.0,"status":"","fx":"needles"}
		match turn+1:
			1:return Morgan.SPELLS[0]
			2:return Morgan.SPELLS[2]
			3:return Morgan.SPELLS[5]
			_:return Morgan.SPELLS[3]
	return Mordred.spell(hydra_round if is_finale_duet() else turn+1)
func finale_telegraph()->String:
	if is_morgan_finale():
		if finale_reflected:return "Morgan is trapped • use Magic’s True Nature"
		if turn>=3:return "Needle Prison • use Spell Reflection"
		return str(finale_enemy_action().name)+" • "+("guard resists poison" if turn==2 else "guard to withstand")
	var attack:=finale_enemy_action()
	if is_finale_duet():
		return str(attack.name)+" • "+("Both allies" if attack.scope in ["all","adjacent"] else ("Opening!" if attack.scope=="none" else ("Clover" if hydra_round%2==1 else "Calysta")))
	return str(attack.name)+" • "+("Opening!" if attack.scope=="none" else "Brace for the impact")

func can_duet_cover()->bool:
	return is_duet() and not finished() and (not is_finale_duet() or finale_enemy_action().scope=="single")
func _act_finale_duet(move:String)->String:
	if finished() or move=="bond":return ""
	if move=="activate" and not can_activate():return ""
	if move=="guard_ally" and not can_duet_cover():return ""
	if move not in ["strike","guard","guard_ally","activate"] and not can_use(move):return ""
	abilities.begin_action()
	var is_cali:=hydra_actor==hydra_ally_actor
	var actor:=hydra_actor
	var actor_name:="Calysta" if is_cali else "Clover"
	var powered:=is_cali or active_turns>0
	var entry:=Techniques.definition(move)
	var note:=actor_name+": "
	last_damage=0;last_counter=0;hydra_last_counter=0;hydra_last_ally_counter=0
	enemy_helmet_broke=false;finale_last_spell.clear()
	hydra_last_actor=actor
	var charge:=0
	if move=="activate":
		active_turns=2;gauge=0;note+="draws Gram."
	elif move=="guard_ally":
		hydra_guard[actor]={"ally":Techniques.DRAGON if is_cali else hydra_ally_actor,"ratio":.35}
		note+="protects their ally."
	elif move=="guard":
		hydra_guard[actor]={"ally":"","ratio":.35};charge=35;note+="braces."
	else:
		var amount:=(int(entry.damage) if not entry.is_empty() else Techniques.basic_damage(actor,powered))+(hydra_ally_level-1 if is_cali else damage_bonus)
		charge=int(entry.charge) if not entry.is_empty() else 25
		if not entry.is_empty() and float(entry.counter)<1.0:hydra_guard[actor]={"ally":"","ratio":float(entry.counter)}
		if target_hp>1:amount=abilities.attack(actor,amount,_actor_ctx(actor,hydra_round,powered))
		if enemy_helmet and Mordred.heavy(amount):
			enemy_helmet=false;enemy_helmet_broke=true
			note+="Fafnir’s Armor absorbs the blow! The helmet cracks."
		else:
			last_damage=mini(maxi(0,target_hp-1),abilities.defend(Passive.ENEMY,maxi(1,roundi(float(amount)*Mordred.DEFENSE)),_enemy_ctx(hydra_round))) if target_hp>1 else 0
			target_hp-=last_damage;note+="%d damage." % last_damage
	if not is_cali and move!="activate":
		if active_turns>0:active_turns-=1
		else:gauge=mini(LIMIT,gauge+charge)
	Techniques.tick(current_cooldowns(),move)
	turn+=1
	if not is_cali:
		hydra_actor=hydra_ally_actor;message=_append_passives(note);return message
	var attack:=finale_enemy_action()
	finale_last_spell=attack.duplicate()
	var targets:Array=[]
	if attack.scope in ["all","adjacent"]:targets=[Techniques.DRAGON,hydra_ally_actor]
	elif attack.scope=="single":targets=[Techniques.DRAGON if hydra_round%2==1 else hydra_ally_actor]
	var main_target:String=Techniques.DRAGON if hydra_round%2==1 else hydra_ally_actor
	for target in targets:
		var protector:String=hydra_ally_actor if target==Techniques.DRAGON else Techniques.DRAGON
		var row:Dictionary=hydra_guard.get(target,{})
		var other:Dictionary=hydra_guard.get(protector,{})
		var receiver:String=target
		var ratio:=float(row.get("ratio",1.0)) if str(row.get("ally","")).is_empty() else 1.0
		if attack.scope=="single" and str(other.get("ally",""))==target:receiver=protector;ratio=float(other.ratio)
		if receiver==hydra_ally_actor:ratio=minf(ratio,.65)
		var scale:=.20 if attack.scope=="adjacent" and target!=main_target else 1.0
		var incoming:=_incoming(float(enemy_attack)*float(attack.power),ratio,hydra_round,scale)
		incoming=_take_hit(receiver,incoming,hydra_round,receiver==target and str(row.get("ally","")).is_empty() and row.has("ratio"),receiver!=target)
		if receiver==Techniques.DRAGON:hydra_last_counter+=incoming
		else:hydra_last_ally_counter+=incoming
	last_counter=hydra_last_counter+hydra_last_ally_counter
	note+=" Mordred: %s. %d / %d HP lost." % [attack.name,hydra_last_counter,hydra_last_ally_counter]
	var completed:=hydra_round>=turn_limit
	hydra_round+=1;hydra_actor=Techniques.DRAGON;hydra_guard.clear()
	if hp<=0 or hydra_ally_hp<=0:result="retry";note+=" Both must keep fighting. Retry."
	elif completed:
		if enemy_helmet:
			enemy_helmet=false;enemy_helmet_broke=true;note+=" Calysta finds a weakness in the helmet."
		result="survived";note+=" The fight continues in the story."
	message=_append_passives(note);return message

# Chapters 24 and 25: an authored finishing move / holdout. Ordinary attacks
# cannot skip the confrontation, nor can a KO be treated as a canon victory.
func _act_finale_solo(move:String)->String:
	if finished() or move=="activate" or (move not in ["strike","guard"] and not can_use(move)):return ""
	abilities.begin_action()
	var attack:=finale_enemy_action()
	turn+=1
	last_damage=0;last_counter=0;finale_poison_hit=0
	finale_last_spell.clear()
	var entry:=Techniques.definition(move)
	var note:=""
	if is_morgan_finale() and finale_reflected and move=="magics_true_nature":
		last_damage=target_hp;target_hp=0;result="survived"
		message="Magic’s True Nature! The white fireball consumes Morgan’s remaining magic."
		Techniques.tick(cooldowns,move)
		return message
	var amount:=0 if move=="guard" else (int(entry.damage) if not entry.is_empty() else Techniques.basic_damage(fighter,false))+damage_bonus
	if target_hp>1:amount=abilities.attack(fighter,amount,_actor_ctx(fighter,turn))
	if is_morgan_finale() and int(finale_status.get(Morgan.MIST,0))>=turn:amount=roundi(float(amount)*Morgan.MIST_MULTIPLIER)
	if is_mordred_finale():amount=roundi(float(amount)*Mordred.DEFENSE)
	last_damage=mini(maxi(0,target_hp-1),abilities.defend(Passive.ENEMY,amount,_enemy_ctx(turn))) if target_hp>1 else 0
	target_hp-=last_damage
	note="Guard." if move=="guard" else "%d damage." % last_damage
	var ratio:=.375 if move=="guard" else float(entry.get("counter",1.0))
	var fresh_poison:=false
	if attack.scope!="none":
		finale_last_spell=attack.duplicate()
		if is_morgan_finale() and attack.status==Morgan.NEEDLES and move=="staffless_reflection":
			finale_reflected=true;note+=" Vyrden reflects the black needles. Magic’s True Nature is ready!"
		else:
			var power:=float(attack.power)
			# Holding off Mordred is still dangerous, but his heaviest blast is
			# the authored cinematic, not a premature normal defeat screen.
			if is_mordred_finale():power=minf(power,1.55)
			if is_morgan_finale() and int(finale_status.get(Morgan.NEEDLES,0))>=turn:power*=Morgan.NEEDLE_MULTIPLIER
			last_counter=_take_hit(fighter,_incoming(float(enemy_attack)*power,ratio,turn),turn,move=="guard" or float(entry.get("counter",1.0))<1.0)
			note+=" %s: −%d HP." % [attack.name,last_counter]
			var status:=str(attack.get("status",""))
			if is_morgan_finale() and not status.is_empty() and ratio>.38 and hp>0:
				finale_status[status]=turn+(Morgan.POISON_DURATION if status==Morgan.POISON else Morgan.STATUS_DURATION)
				fresh_poison=status==Morgan.POISON
				note+=" "+Morgan.status_name(status)+"."
	if is_morgan_finale() and not fresh_poison and int(finale_status.get(Morgan.POISON,0))>=turn and hp>0:
		finale_poison_hit=mini(hp,maxi(1,roundi(float(max_hp)*Morgan.POISON_FRACTION)))
		hp-=finale_poison_hit;note+=" Poison −%d HP." % finale_poison_hit
	for status in finale_status.keys():
		if int(finale_status[status])<=turn:finale_status.erase(status)
	if hp<=0:result="retry";note+=" Retry the encounter."
	elif is_mordred_finale() and turn>=turn_limit:result="survived";note+=" The confrontation moves into its story conclusion."
	Techniques.tick(cooldowns,move);message=_append_passives(note);return message
