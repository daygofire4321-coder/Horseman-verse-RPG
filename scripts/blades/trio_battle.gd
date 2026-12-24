extends RefCounted
## Three distinct fighters; all state is encounter-local. Only the caller can
## award outing XP after resolution. Pair and trio Bond gauges NEVER enter saves.
const T := preload("res://scripts/blades/techniques.gd")
const A := preload("res://scripts/blades/adventures.gd")
const Morgan := preload("res://scripts/blades/morgan_boss.gd")
const Mordred := preload("res://scripts/blades/mordred_boss.gd")
const Passive := preload("res://scripts/blades/passive_abilities.gd")
const MODES := {"story":Vector2(.82,.68),"normal":Vector2(1,1),"hard":Vector2(1.12,1.18),"nightmare":Vector2(1.25,1.38)}
const TEAM := [T.DRAGON,T.JACKET,T.VYRDEN]
# Three combat slots are preserved. The original trio remains the default;
# Champ replaces one ally only in optional Tremor battles and practice.
const LINEUPS := {"trio":TEAM,"champ_calysta":[T.DRAGON,T.JACKET,T.CHAMP],"champ_vyrden":[T.DRAGON,T.CHAMP,T.VYRDEN]}
const LINEUP_LABELS := {"trio":"Clover • Calysta • Vyrden","champ_calysta":"Clover • Calysta • Champ","champ_vyrden":"Clover • Champ • Vyrden"}
static func selected_lineup(data:Dictionary)->String:
	var id:=str(data.get("tremor_lineup","trio"))
	return id if LINEUPS.has(id) and (id=="trio" or T.actor_unlocked(data,T.CHAMP)) else "trio"

static func allowed_lineup(data:Dictionary,id:String)->bool:
	return LINEUPS.has(id) and (id=="trio" or T.actor_unlocked(data,T.CHAMP))

const PAIRS := {
	"clover_calysta":{"members":[T.DRAGON,T.JACKET],"name":"Courage & Ferocity","damage":112,"art":"bond_clover_calysta"},
	"clover_vyrden":{"members":[T.DRAGON,"vyrden"],"name":"Midnight Convergence","damage":98,"art":"bond_clover_vyrden"},
	"calysta_vyrden":{"members":[T.JACKET,"vyrden"],"name":"Wings of Radiance","damage":83,"art":"bond_calysta_vyrden"},
	"trio":{"members":TEAM,"name":"Threefold Dawn","damage":181,"art":"bond_blades_trio"},
	"clover_champ":{"members":[T.DRAGON,T.CHAMP],"name":"Six Paws, One Shadow","damage":118,"art":"bond_clover_champ"}
}
const LABELS := {T.DRAGON:"Clover",T.JACKET:"Calysta",T.VYRDEN:"Vyrden",T.CHAMP:"Champ"}
const PARTNERS := {T.DRAGON:"Gram",T.JACKET:"Excalibur",T.VYRDEN:"White Butterflies",T.CHAMP:"Companion"}
var party:Array=TEAM.duplicate()
var lineup:="trio"
var members: Dictionary = {}
var ready: Array = []
var bonds := {"clover_calysta":0,"clover_vyrden":0,"calysta_vyrden":0,"trio":0}
var trio_used := false
var enemy := ""
var enemy_texture := ""
var label := ""
var enemy_hp := 1
var enemy_max := 1
var enemy_attack := 1
var round_number := 1
var planned_target := T.DRAGON
var guarding: Dictionary = {}
var cover: Dictionary = {}
var ward := false
var slow := false
var exposed := false
var message := ""
var result := ""
var last_actor := ""
var last_action := ""
var last_members: Array = []
var last_enemy_hits: Dictionary = {}
var last_damage := 0
var configured := false
var invasion := false
var morgan := false
var mordred := false
var helmet_intact := false
var helmet_just_broke := false
var spell_status:Dictionary={}
var last_enemy_spell:Dictionary={}
var last_status_hits:Dictionary={}
var last_poison_hits:Dictionary={}
var spec: Dictionary = {}
var abilities := Passive.new()

func configure(record: Dictionary, data: Dictionary, difficulty := "normal", practice := false) -> bool:
	configured = false
	if str(record.get("enemy","")).is_empty(): return false
	var raw_hp := int(record.get("enemy_hp",0))
	var raw_attack := int(record.get("enemy_attack",0))
	if raw_hp < 1 or raw_attack < 1 or raw_hp > 2000 or raw_attack > 200: return false
	lineup=str(record.get("lineup",selected_lineup(data)))
	if not allowed_lineup(data,lineup):return false
	party=LINEUPS[lineup].duplicate()
	spec = record.duplicate(true)
	spec["lineup"]=lineup
	invasion=bool(record.get("invasion",false))
	morgan=str(record.get("boss_profile",""))==Morgan.ID
	mordred=str(record.get("boss_profile",""))==Mordred.ID
	helmet_intact=mordred;helmet_just_broke=false
	if (morgan or mordred) and invasion:return false
	spell_status.clear();last_enemy_spell.clear();last_status_hits.clear();last_poison_hits.clear()
	label = str(record.get("label","Explore Tremors"))
	enemy = str(record.enemy)
	enemy_texture = str(record.get("enemy_sprite",""))
	var scale: Vector2 = MODES.get(difficulty, MODES.normal)
	members.clear()
	for who in party:
		var level := A.level(data,who)
		var max_hp := (112 if who==T.DRAGON else (106 if who==T.JACKET else (102 if who==T.CHAMP else 94))) + (level-1)*4
		var learned := T.known(data,who,18)
		members[who]={"level":level,"max_hp":max_hp,"hp":max_hp,"gauge":0,"active":0,"cooldowns":{},"moves":learned}
	enemy_max = maxi(1,roundi((float(raw_hp)*2.45+80.0+float(A.level(data,T.DRAGON)-4)*16.0)*scale.x))
	if practice and not morgan and not mordred: enemy_max = maxi(enemy_max,950)
	enemy_hp = enemy_max
	enemy_attack = maxi(1,roundi((float(raw_attack)*1.18+8.0)*scale.y))
	if practice and not morgan and not mordred: enemy_attack = maxi(12,mini(enemy_attack,24))
	ready=party.duplicate()
	bonds.clear()
	for id in PAIRS:
		var present:=true
		for who in PAIRS[id].members:
			if who not in party:present=false
		if present:bonds[id]=0
	trio_used=false; ward=false; slow=false; exposed=false; guarding.clear();cover.clear()
	round_number=1;planned_target=T.DRAGON;message="Choose your actions. The enemy's next target is shown."
	result="";last_actor="";last_action="";last_members.clear();last_enemy_hits.clear();last_damage=0
	abilities.configure(party,spec,difficulty)
	configured=true
	return true

func finished() -> bool: return not configured or not result.is_empty()
func success() -> bool: return result=="victory"
func actor() -> String: return str(ready[0]) if not ready.is_empty() else ""
func alive(who: String) -> bool: return members.has(who) and int(members[who].hp)>0
func can_activate() -> bool:
	return not finished() and not actor().is_empty() and actor()!=T.CHAMP and int(members[actor()].gauge)==100 and int(members[actor()].active)==0
func unavailable(id: String) -> String:
	if finished() or actor().is_empty(): return "Unavailable"
	var state: Dictionary = members[actor()]
	return T.unavailable(actor(),id,state.moves,state.cooldowns,int(state.active)>0)
func can_bond(id: String) -> bool:
	if finished() or not PAIRS.has(id) or int(bonds.get(id,0))<100 or (id=="trio" and trio_used): return false
	var pair: Array = PAIRS[id].members
	if actor() not in pair:return false
	for who in pair:
		if not alive(who) or who not in ready:return false
	return true
func next_spell()->Dictionary:
	return Morgan.spell(round_number) if morgan else (Mordred.spell(round_number) if mordred else {})
func wide_round()->bool:
	return Morgan.all_targets(round_number) if morgan else (next_spell().scope=="all" if mordred else round_number%3==0)
func remaining_status(who:String,id:String)->int:
	return maxi(0,int(spell_status.get(who,{}).get(id,0))-round_number+1) if morgan and alive(who) else 0
func active_statuses(who:String)->String:
	var labels:=PackedStringArray()
	for id in [Morgan.MIST,Morgan.NEEDLES,Morgan.POISON]:
		var n:=remaining_status(who,id)
		if n>0:labels.append("%s %d" % [Morgan.status_name(id),n])
	return " / ".join(labels)
func party_status_text()->String:
	var labels:=PackedStringArray()
	for who in party:
		var effects:=active_statuses(who)
		if not effects.is_empty():labels.append("%s: %s" % [LABELS[who],effects])
	return "  •  ".join(labels)
func telegraph() -> String:
	if morgan or mordred:
		var next:=next_spell()
		return "%s • %s" % [next.name,"All allies" if next.scope=="all" else ("Charging" if next.scope=="none" else str(LABELS.get(planned_target,"Ally")))]
	var target:="Wide strike • all allies" if round_number%3==0 else "Target: "+str(LABELS.get(planned_target,"Ally"))
	if invasion:
		if round_number%3==2:return "Shell braced • "+target
		if round_number%3==0:return "Exposed belly • "+target
	return target
func can_cover(who: String) -> bool:
	return not finished() and not actor().is_empty() and who!=actor() and alive(who) and who==planned_target and not wide_round() and not (mordred and next_spell().scope=="none") and not cover.has(who)
func _gain_bond(who: String, amount: int) -> void:
	for key in bonds:
		if key!="trio" and who in PAIRS[key].members:
			bonds[key]=mini(100,int(bonds[key])+amount)
	if bonds.has("trio") and not trio_used:bonds.trio=mini(100,int(bonds.trio)+9)
func _guard_bond(guarder: String, protected: String) -> void:
	for key in bonds:
		if key!="trio" and guarder in PAIRS[key].members and protected in PAIRS[key].members:
			bonds[key]=mini(100,int(bonds[key])+10)
			break
	if bonds.has("trio") and not trio_used:bonds.trio=mini(100,int(bonds.trio)+10)
func _charge(who: String, amount: int) -> void:
	if who==T.CHAMP:return
	var state: Dictionary=members[who]
	if int(state.active)==0:state.gauge=mini(100,int(state.gauge)+amount)
func _spend(who: String, id: String, activated := false) -> void:
	var state: Dictionary=members[who]
	if not activated and int(state.active)>0:state.active=int(state.active)-1
	T.tick(state.cooldowns,id)
	ready.erase(who)
func _outgoing(amount:int,attackers:Array)->int:
	if not morgan or attackers.is_empty():return amount
	var factor:=0.0
	for who in attackers:
		factor+=Morgan.MIST_MULTIPLIER if remaining_status(who,Morgan.MIST)>0 else 1.0
	return maxi(1,roundi(float(amount)*factor/float(attackers.size()))) if amount>0 else 0
func _clear_enemy_feedback()->void:
	helmet_just_broke=false
	last_enemy_hits.clear();last_enemy_spell.clear();last_status_hits.clear();last_poison_hits.clear()
func _damage(amount: int) -> int:
	if mordred and amount>0:
		if helmet_intact and Mordred.heavy(amount):
			helmet_intact=false;helmet_just_broke=true
			return 0
		amount=maxi(1,roundi(float(amount)*Mordred.DEFENSE))
	if exposed and amount>0:
		amount=roundi(float(amount)*1.15)
		exposed=false
	if invasion and amount>0:
		if round_number%3==2:amount=maxi(1,roundi(float(amount)*.70))
		elif round_number%3==0:amount=roundi(float(amount)*1.35)
	amount=abilities.defend(Passive.ENEMY,amount,Passive.context(enemy_hp,enemy_max,round_number))
	var damage:=mini(enemy_hp,maxi(0,amount))
	enemy_hp-=damage
	last_damage+=damage
	if enemy_hp==0:result="victory"
	return damage
func _heal(percent: float) -> void:
	for who in party:
		if alive(who):
			var state:Dictionary=members[who]
			state.hp=mini(int(state.max_hp),int(state.hp)+ceili(float(state.max_hp)*percent))
func _bond(id: String) -> String:
	if not can_bond(id):return ""
	abilities.begin_action()
	var info:Dictionary=PAIRS[id]
	last_actor=actor();last_action="bond";last_members=info.members.duplicate()
	last_damage=0;_clear_enemy_feedback()
	var bonus:=0
	for who in info.members:
		bonus+=int(members[who].level)-1
		_spend(who,"")
	bonds[id]=0
	if id=="trio":
		trio_used=true
		for key in bonds:bonds[key]=0
		ward=true
	elif id=="calysta_vyrden":_heal(.10)
	elif id=="clover_vyrden":slow=true
	var amount:=_damage(_outgoing(int(info.damage)+bonus*3,info.members))
	if id=="clover_champ" and enemy_hp>0 and amount>0:exposed=true
	message="%s! %d damage." % [info.name,amount]
	if helmet_just_broke:message+=" Fafnir’s Armor absorbed the blow! Helmet shattered."
	if id=="calysta_vyrden":message+=" Allies recover a little HP."
	elif id=="clover_vyrden":message+=" Next enemy attack weakened."
	elif id=="trio":message+=" The trio is warded for the next volley."
	elif id=="clover_champ" and exposed:message+=" Exposed: next damaging hit +15%."
	_end_round()
	var feedback:=abilities.feedback()
	if not feedback.is_empty():message+="  •  "+feedback
	return message
func act(action: String) -> String:
	if action.begins_with("bond:"):return _bond(action.substr(5))
	if finished() or actor().is_empty():return ""
	var who:=actor()
	var state:Dictionary=members[who]
	if action=="activate" and not can_activate():return ""
	if action.begins_with("cover:") and not can_cover(action.substr(6)):return ""
	if action not in ["strike","guard","activate"] and not action.begins_with("cover:") and not unavailable(action).is_empty():return ""
	abilities.begin_action()
	last_actor=who;last_action=action;last_members=[who];last_damage=0;_clear_enemy_feedback()
	var activated:=action=="activate"
	var power:=int(state.active)>0
	if power and who==T.JACKET:guarding[who]=.5
	var level_bonus:=int(state.level)-1
	if activated:
		state.gauge=0;state.active=2
		message="%s activates %s for two turns." % [LABELS[who],PARTNERS[who]]
	elif action=="guard":
		guarding[who]=.38
		message="%s braces." % LABELS[who]
	elif action.begins_with("cover:"):
		var protected:=action.substr(6)
		cover[protected]=who;guarding[who]=.38
		message="%s protects %s." % [LABELS[who],LABELS[protected]]
	else:
		var technique:=T.definition(action)
		var damage:=0
		if action=="strike":
			damage=T.basic_damage(who,power)+level_bonus
			_charge(who,25)
		else:
			damage=int(technique.damage)+level_bonus
			_charge(who,int(technique.charge))
			if float(technique.counter)<1.0:guarding[who]=minf(float(guarding.get(who,1.0)),float(technique.counter))
		damage=abilities.attack(who,damage,Passive.context(int(state.hp),int(state.max_hp),round_number,power))
		var inflicted:=_damage(_outgoing(damage,[who]))
		if inflicted>0:_gain_bond(who,21)
		message="%s deals %d damage." % [LABELS[who] if action=="strike" else str(technique.name),inflicted]
		if helmet_just_broke:message+=" Fafnir’s Armor absorbed the blow! Helmet shattered."
	_spend(who,action,activated)
	_end_round()
	var feedback:=abilities.feedback()
	if not feedback.is_empty():message+="  •  "+feedback
	return message
func _enemy_power(base:int)->int:
	return abilities.attack(Passive.ENEMY,base,Passive.context(enemy_hp,enemy_max,round_number))
func _enemy_hit(who: String, base: int, status_id:String="",allow_cover:bool=true) -> void:
	if not alive(who):return
	var actual:=who
	var guardian:=str(cover.get(who,"")) if allow_cover else ""
	if not guardian.is_empty() and alive(guardian):
		actual=guardian
		_guard_bond(guardian,who)
		message+=" %s took the hit for %s." % [LABELS[guardian],LABELS[who]]
	var state:Dictionary=members[actual]
	var multiplier:=float(guarding.get(actual,1.0))
	if invasion and round_number%3==2:multiplier*=.76
	if int(state.active)>0 and actual==T.JACKET:multiplier=minf(multiplier,.50)
	if ward:multiplier*=.65
	if slow:multiplier*=.76
	if remaining_status(actual,Morgan.NEEDLES)>0:multiplier*=Morgan.NEEDLE_MULTIPLIER
	var damage:=maxi(1,ceili(float(base)*multiplier))
	damage=abilities.defend(actual,damage,Passive.context(int(state.hp),int(state.max_hp),round_number,int(state.active)>0,guarding.has(actual),actual!=who))
	var hit:=mini(int(state.hp),damage)
	state.hp=abilities.recover(actual,int(state.hp)-hit,int(state.max_hp),round_number)
	last_enemy_hits[actual]=int(last_enemy_hits.get(actual,0))+hit
	if guarding.has(actual):_charge(actual,35)
	message+=" %s −%d HP." % [LABELS[actual],hit]
	if morgan and not status_id.is_empty() and alive(actual):
		# Brace/defensive techniques or a trio ward prevent new status;
		# damage still respects existing guard and vulnerability rules.
		if float(guarding.get(actual,1.0))<=.38 or ward:
			message+=" %s resists." % LABELS[actual]
		else:
			var row:Dictionary=spell_status.get(actual,{})
			row[status_id]=round_number+(Morgan.POISON_DURATION if status_id==Morgan.POISON else Morgan.STATUS_DURATION)
			spell_status[actual]=row
			last_status_hits[actual]=status_id
			message+=" %s %s." % [LABELS[actual],Morgan.status_name(status_id)]
func _cast_morgan()->void:
	var spell:=next_spell()
	last_enemy_spell=spell.duplicate()
	message+=" Morgan casts %s!" % spell.name
	var amount:=_enemy_power(maxi(1,roundi(float(enemy_attack)*float(spell.power))))
	if spell.scope=="all":
		for who in party:_enemy_hit(who,amount,str(spell.status))
	else:_enemy_hit(planned_target,amount,str(spell.status))
# Poison ticks once after each subsequent full round, never on application.
# It does not count as a direct hit or generate charge, cover or bond rewards.
func _tick_poison()->void:
	for who in party:
		if remaining_status(who,Morgan.POISON)<=0 or last_status_hits.get(who,"")==Morgan.POISON:continue
		var state:Dictionary=members[who]
		var damage:=mini(int(state.hp),maxi(1,roundi(float(state.max_hp)*Morgan.POISON_FRACTION)))
		state.hp=int(state.hp)-damage
		last_poison_hits[who]=damage
		message+=" %s poison −%d HP." % [LABELS[who],damage]
func _expire_morgan_status()->void:
	if not morgan:return
	for who in spell_status.keys():
		var row:Dictionary=spell_status[who]
		for id in row.keys():
			if int(row[id])<round_number or not alive(who):row.erase(id)
		if row.is_empty():spell_status.erase(who)
func _cast_mordred()->void:
	var attack:=next_spell()
	last_enemy_spell=attack.duplicate()
	message+=" Mordred uses %s!" % attack.name
	if attack.scope=="none":return
	var amount:=_enemy_power(maxi(1,roundi(float(enemy_attack)*float(attack.power))))
	if attack.scope=="all":
		for who in party:_enemy_hit(who,amount)
	else:
		var index:=party.find(planned_target)
		last_enemy_spell["primary"]=str(cover.get(planned_target,planned_target))
		_enemy_hit(planned_target,amount)
		if attack.scope=="adjacent":
			for offset in [-1,1]:
				var neighbor:int=index+offset
				if neighbor>=0 and neighbor<party.size():
					_enemy_hit(party[neighbor],maxi(1,roundi(float(amount)*.20)),"",false)
func _end_round() -> void:
	if finished() or not ready.is_empty():return
	if morgan:
		_cast_morgan()
		_tick_poison()
	elif mordred:_cast_mordred()
	elif round_number%3==0:
		var amount:=_enemy_power(maxi(1,roundi(enemy_attack*.68)))
		for who in party:_enemy_hit(who,amount)
	else:
		_enemy_hit(planned_target,_enemy_power(enemy_attack))
		# A lighter follow-up makes long fights meaningful without one-shotting.
		var target_index:=party.find(planned_target)
		for i in range(1,party.size()):
			var who:String=party[(target_index+i)%party.size()]
			if alive(who):
				_enemy_hit(who,_enemy_power(maxi(1,roundi(enemy_attack*.33))))
				break
	guarding.clear();cover.clear();ward=false;slow=false
	round_number+=1
	_expire_morgan_status()
	for who in party:
		if alive(who):ready.append(who)
	if ready.is_empty():result="defeat";return
	var elapsed_targeted_rounds:=round_number-1-int(float(round_number-1)/3.0)
	var offset:=elapsed_targeted_rounds%party.size()
	for i in party.size():
		var candidate:String=party[(offset+i)%party.size()]
		if alive(candidate):planned_target=candidate;break
