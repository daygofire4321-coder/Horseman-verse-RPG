extends RefCounted
## Three distinct fighters; all state is encounter-local. Only the caller can
## award outing XP after resolution. Pair and trio Bond gauges NEVER enter saves.
const T := preload("res://scripts/blades/techniques.gd")
const A := preload("res://scripts/blades/adventures.gd")
const Morgan := preload("res://scripts/blades/morgan_boss.gd")
const Mordred := preload("res://scripts/blades/mordred_boss.gd")
const Passive := preload("res://scripts/blades/passive_abilities.gd")
const Binder := preload("res://scripts/blades/tremor_binder.gd")
const RelicVault := preload("res://scripts/blades/relic_vault.gd")
const VaultRules := preload("res://scripts/blades/vault_combat.gd")
const BINDER := "tremor_binder"
const FIRST_BOUND := "first_bound"
const FIRST_BOUND_HP := 190
const FIRST_BOUND_ATTACK := 19
static func first_bound_record(formation:String,replay:=false)->Dictionary:
	return {"boss_profile":FIRST_BOUND,"label":"The First Bound"+(" • Replay" if replay else ""),"enemy":"The First Bound","enemy_sprite":FIRST_BOUND,"enemy_hp":FIRST_BOUND_HP,"enemy_attack":FIRST_BOUND_ATTACK,"location":"binder_shrine_chamber","lineup":formation}
const MODES := {"story":Vector2(.82,.68),"normal":Vector2(1,1),"hard":Vector2(1.12,1.18),"nightmare":Vector2(1.25,1.38)}
const TEAM := [T.DRAGON,T.JACKET,T.VYRDEN]
# Three combat slots are preserved. The original trio remains the default;
# Champ replaces one ally only in optional Tremor battles and practice.
const LINEUPS := {"trio":TEAM,"champ_calysta":[T.DRAGON,T.JACKET,T.CHAMP],"champ_vyrden":[T.DRAGON,T.CHAMP,T.VYRDEN],
	"binder_clover":[BINDER,T.JACKET,T.VYRDEN],"binder_calysta":[T.DRAGON,BINDER,T.VYRDEN],"binder_vyrden":[T.DRAGON,T.JACKET,BINDER]}
const LINEUP_LABELS := {"trio":"Clover • Calysta • Vyrden","champ_calysta":"Clover • Calysta • Champ","champ_vyrden":"Clover • Champ • Vyrden",
	"binder_clover":"Binder • Calysta • Vyrden","binder_calysta":"Clover • Binder • Vyrden","binder_vyrden":"Clover • Calysta • Binder"}
static func selected_lineup(data:Dictionary)->String:
	var id:=str(data.get("tremor_lineup","trio"))
	return id if allowed_lineup(data,id) else "trio"

static func allowed_lineup(data:Dictionary,id:String)->bool:
	if not LINEUPS.has(id):return false
	if id=="trio":return true
	if id.begins_with("binder_"):return Binder.recruited(data)
	return T.actor_unlocked(data,T.CHAMP)

const CAMELOT_BONDS := ["arthur_mordred","morgan_mordred","morgan_berserker","arthur_merlin","merlin_vyrden"]
static func camelot_bond_record(id:String)->Dictionary:
	if id not in CAMELOT_BONDS:return {}
	return {"camelot_bond":id,"label":str(PAIRS[id].name)+" • Bond trial","enemy":"Tarasque (Practice Echo)","enemy_sprite":"tremor_tarasque","enemy_action_sprite":"tremor_tarasque_charge","enemy_hp":620,"enemy_attack":28,"location":"ch17_quiet_ruins"}

const PAIRS := {
	"arthur_mordred":{"members":[T.ARTHUR,T.KNIGHT_MORDRED],"name":"A King's Legacy","damage":152,"art":"bond_arthur_mordred"},
	"morgan_mordred":{"members":[T.MORGAN,T.KNIGHT_MORDRED],"name":"Blood of the Court","damage":158,"art":"bond_morgan_mordred"},
	"morgan_berserker":{"members":[T.MORGAN,T.MORDRED],"name":"Mother's Ruin","damage":164,"art":"bond_morgan_berserker"},
	"arthur_merlin":{"members":[T.ARTHUR,T.MERLIN],"name":"The Once and Future King","damage":150,"art":"bond_arthur_merlin"},
	"merlin_vyrden":{"members":[T.MERLIN,T.VYRDEN],"name":"A Thousand White Wings","damage":152,"art":"bond_merlin_vyrden"},
	"clover_calysta":{"members":[T.DRAGON,T.JACKET],"name":"Courage & Ferocity","damage":112,"art":"bond_clover_calysta"},
	"clover_vyrden":{"members":[T.DRAGON,"vyrden"],"name":"Midnight Convergence","damage":98,"art":"bond_clover_vyrden"},
	"calysta_vyrden":{"members":[T.JACKET,"vyrden"],"name":"Wings of Radiance","damage":83,"art":"bond_calysta_vyrden"},
	"trio":{"members":TEAM,"name":"Threefold Dawn","damage":181,"art":"bond_blades_trio"},
	"clover_champ":{"members":[T.DRAGON,T.CHAMP],"name":"Six Paws, One Shadow","damage":118,"art":"bond_clover_champ"}
}
const LABELS := {"clover":"Clover","calysta":"Calysta",T.DRAGON:"Clover",T.JACKET:"Calysta",T.VYRDEN:"Vyrden",T.CHAMP:"Champ",BINDER:"Tremor Binder",T.ARTHUR:"Arthur",T.MERLIN:"Merlin",T.MORGAN:"Morgan",T.KNIGHT_MORDRED:"Mordred",T.MORDRED:"Mordred (Berserker)"}
const PARTNERS := {"clover":"Gram","calysta":"Excalibur",T.DRAGON:"Gram",T.JACKET:"Excalibur",T.VYRDEN:"White Butterflies",T.CHAMP:"Companion",BINDER:"Bound Creature",T.ARTHUR:"Clarent",T.MERLIN:"Fae Magic",T.MORGAN:"Dark Magic",T.KNIGHT_MORDRED:"Swordsmanship",T.MORDRED:"Clarent"}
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
var camelot_bond := ""
var ally_helmet_intact := false
var ally_helmet_just_broke := false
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
# One Binder/creature slot with a single turn and a shared HP pool.
const BINDER_ACTIONS := {
 "binder_observe":{"id":"binder_observe","name":"Field Observation","kind":"observe","damage":0,"cooldown":0,"cue":"guard","description":"Study the enemy to improve binding odds. One meaningful observation per encounter."},
 "binder_command":{"id":"binder_command","name":"Steady Command","kind":"command","damage":0,"cooldown":2,"cue":"guard","description":"Guide the creature: ward the party this round and add 4 damage to its next damaging move."},
 "binder_tag":{"id":"binder_tag","name":"Apply Binding Tag","kind":"bind","damage":0,"cooldown":0,"cue":"guard","description":"Attempt to bind a weakened eligible creature. Two attempts per outing."},
 "binder_seal":{"id":"binder_seal","name":"Complete the Seal","kind":"seal","damage":0,"cooldown":0,"cue":"guard","description":"Seal the weakened First Bound after observing its rhythm."}
}
var binder_species_key:=""
var binder_moves:Dictionary={}
var binder_data:Dictionary={}
var binder_difficulty:="normal"
var binder_practice:=false
var binder_observed:=false
var binder_commanded:=false
var binder_slowed:=false
var binding_attempts:=0
var binding_pending:=""
var binding_confirmed:=""
var first_bound:=false
var first_bound_phase:=1
var first_bound_seal_ready:=false
var first_bound_sealed:=false
var first_bound_round_phase:=1
var first_bound_ward_spent:=false
var first_bound_reinforced:=false
var first_bound_hit_note:=""
# Vault component HP, transient status and counter budgets are never saved.
var vault_profile:=""
var vault_phase:=1
var vault_round_phase:=1
var vault_components:Dictionary={}
var vault_target:="core"
var last_vault_target:=""
var last_vault_component_broke:=""
var vault_hit_note:=""
var vault_heal_budget:=0
var vault_healing_done:=0
var vault_counter_spent:=false
var vault_rooted:Dictionary={}
var vault_charmed:Dictionary={}
var vault_deceived:Dictionary={}
var vault_inspected:=false



func configure(record: Dictionary, data: Dictionary, difficulty := "normal", practice := false) -> bool:
	configured = false
	if str(record.get("enemy","")).is_empty(): return false
	var raw_hp := int(record.get("enemy_hp",0))
	var raw_attack := int(record.get("enemy_attack",0))
	if raw_hp < 1 or raw_attack < 1 or raw_hp > 2000 or raw_attack > 200: return false
	var requested_profile:=str(record.get("vault_profile",""))
	# This narrative-only duel is never a selectable or saved party lineup.
	camelot_bond=str(record.get("camelot_bond",""))
	if not camelot_bond.is_empty():
		if not practice or not T.camelot_unlocked(data) or camelot_bond not in CAMELOT_BONDS or not requested_profile.is_empty():return false
		var canonical:=record.duplicate(true);canonical.erase("lineup")
		if canonical!=camelot_bond_record(camelot_bond):return false
		lineup="trio"
		party=PAIRS[camelot_bond].members.duplicate()
	elif requested_profile=="secret_vyrden_duel":
		if T.completed_chapter(data)<9:return false
		lineup="trio"
		party=["clover","calysta"]
	elif requested_profile=="investigation_clover_duel":
		if not T.actor_unlocked(data,T.JACKET) or not T.actor_unlocked(data,T.VYRDEN):return false
		lineup="trio"
		party=[T.JACKET,T.VYRDEN]
	elif requested_profile=="investigation_doppelganger":
		if not T.actor_unlocked(data,T.DRAGON) or not T.actor_unlocked(data,T.JACKET) or not T.actor_unlocked(data,T.VYRDEN):return false
		lineup="trio"
		party=TEAM.duplicate()
	else:
		lineup=str(record.get("lineup",selected_lineup(data)))
		if not allowed_lineup(data,lineup):return false
		party=LINEUPS[lineup].duplicate()
	binder_species_key=""
	binder_moves.clear()
	binder_data=data.duplicate(true)
	binder_difficulty=difficulty
	binder_practice=practice
	binder_observed=false;binder_commanded=false;binder_slowed=false
	binding_attempts=2 if BINDER in party else 0
	binding_pending="";binding_confirmed=""
	first_bound=str(record.get("boss_profile",""))==FIRST_BOUND
	vault_profile=str(record.get("vault_profile",""))
	if not vault_profile.is_empty() and vault_profile not in VaultRules.PROFILES:return false
	vault_phase=1;vault_round_phase=1;vault_components.clear();vault_target="core"
	last_vault_target="";last_vault_component_broke="";vault_hit_note=""
	vault_heal_budget=0;vault_healing_done=0;vault_counter_spent=false
	vault_rooted.clear();vault_charmed.clear();vault_deceived.clear()
	vault_inspected=bool(record.get("inspected",false)) and not bool(record.get("surprise",false))
	first_bound_phase=1;first_bound_round_phase=1;first_bound_seal_ready=false;first_bound_sealed=false
	first_bound_ward_spent=false;first_bound_reinforced=false;first_bound_hit_note=""
	if first_bound:
		if BINDER not in party or not Binder.recruited(data):return false
		var quest:=Binder.state(data)
		if practice:
			if not bool(quest.get("seal",false)):return false
		elif not Binder.shrine_available(data) or int(quest.get("shrine_clues",0))!=3 or bool(quest.get("first_bound_sealed",false)):return false
	if BINDER in party:
		binder_species_key=Binder.companion(data)
		if not binder_species_key.is_empty():
			var species_info:=Binder.species(binder_species_key)
			if species_info.is_empty():return false
			for move in species_info.get("moves",[]):
				if move is Dictionary and not str(move.get("id","")).is_empty() and not BINDER_ACTIONS.has(move.id):
					binder_moves[move.id]=move.duplicate(true)
	spec = record.duplicate(true)
	spec["lineup"]=lineup
	invasion=bool(record.get("invasion",false))
	morgan=str(record.get("boss_profile",""))==Morgan.ID
	mordred=str(record.get("boss_profile",""))==Mordred.ID
	helmet_intact=mordred;helmet_just_broke=false
	if (morgan or mordred or first_bound) and invasion:return false
	if not vault_profile.is_empty() and (morgan or mordred or first_bound or invasion):return false
	spell_status.clear();last_enemy_spell.clear();last_status_hits.clear();last_poison_hits.clear()
	label = str(record.get("label","Explore Tremors"))
	enemy = str(record.enemy)
	enemy_texture = str(record.get("enemy_sprite",""))
	var scale: Vector2 = MODES.get(difficulty, MODES.normal)
	members.clear()
	for who in party:
		var level := A.level(data,"tremors") if who==BINDER else A.level(data,who)
		var max_hp := (112 if who==T.DRAGON else (106 if who==T.JACKET else (102 if who==T.CHAMP else (110 if who==BINDER else 94)))) + (level-1)*4
		var learned := T.known(data,who,18)
		if not camelot_bond.is_empty():
			level=A.MAX_LEVEL
			if T.is_finale(who):
				max_hp=T.finale_base_hp(who)+(level-1)*4
				learned=T.starters(who)
			else:
				max_hp=94+(level-1)*4
				learned=T.starters(who)
				for entry in T.PATHS.get(who,[]):learned.append(entry.id)
		if vault_profile=="secret_vyrden_duel":
			level=3
			max_hp=108 if who=="clover" else 102
			learned=["street_counter","dragon_breath","black_flame_wave"] if who=="clover" else ["turning_kick","calis_guidance","radiant_break"]
		if who==BINDER:
			learned=["binder_observe","binder_command"]+binder_moves.keys()+(["binder_seal"] if first_bound else ["binder_tag"])
		members[who]={"level":level,"max_hp":max_hp,"hp":max_hp,"gauge":0,"active":2 if vault_profile=="secret_vyrden_duel" else 0,"cooldowns":{},"moves":learned}
	enemy_max = maxi(1,roundi((float(raw_hp)*2.45+80.0+float(A.level(data,T.DRAGON)-4)*16.0)*scale.x))
	if vault_profile=="secret_vyrden_duel":enemy_max=roundi(float(raw_hp)*scale.x)
	if vault_profile=="investigation_clover_duel":
		# Two allies; HP represents a controlled sparring threshold, not lethal damage.
		enemy_max=maxi(1,roundi(enemy_max*.73))
	if practice and not morgan and not mordred and not first_bound and vault_profile.is_empty(): enemy_max = maxi(enemy_max,950)
	if not camelot_bond.is_empty():enemy_max=roundi(float(raw_hp)*scale.x)
	enemy_hp = enemy_max
	if vault_profile==VaultRules.BOSS:
		vault_components=VaultRules.components(enemy_max)
		vault_heal_budget=ceili(float(enemy_max)*.12)
	elif vault_profile=="folklore_baobhan_sith":
		vault_heal_budget=ceili(float(enemy_max)*.08)
	enemy_attack = maxi(1,roundi((float(raw_attack)*1.18+8.0)*scale.y))
	# Endgame investigations need a real defensive plan on Nightmare;
	# lower difficulties and ordinary Vault encounters keep existing scaling.
	if difficulty=="nightmare" and vault_profile in ["investigation_mirror_thief","investigation_lantern_keeper","investigation_drowned_bell"]:
		enemy_attack=roundi(enemy_attack*(1.18 if vault_profile=="investigation_drowned_bell" else 1.14))
	if practice and not morgan and not mordred and not first_bound and vault_profile.is_empty(): enemy_attack = maxi(12,mini(enemy_attack,24))
	if not camelot_bond.is_empty():enemy_attack=roundi(float(raw_attack)*scale.y)
	ally_helmet_intact=T.MORDRED in party;ally_helmet_just_broke=false
	ready=party.duplicate()
	bonds.clear()
	for id in PAIRS:
		var present:=true
		for who in PAIRS[id].members:
			if who not in party:present=false
		if present:bonds[id]=0
	trio_used=false; ward=false; slow=false; exposed=false; guarding.clear();cover.clear()
	round_number=1;planned_target=str(party[0]);message="Choose your actions. The enemy's next target is shown."
	result="";last_actor="";last_action="";last_members.clear();last_enemy_hits.clear();last_damage=0
	abilities.configure(party,spec,difficulty)
	# Trio Battle is only used for optional encounters and practice; the
	# canonical story models never load equipment or their spent flags.
	if vault_profile!="secret_vyrden_duel" and camelot_bond.is_empty():
		for who in party:abilities.equip(who,RelicVault.equipped(data,who))
	configured=true
	return true

func finished() -> bool: return not configured or not result.is_empty()
func success() -> bool: return result=="victory"
func actor() -> String: return str(ready[0]) if not ready.is_empty() and binding_pending.is_empty() else ""
func alive(who: String) -> bool: return members.has(who) and int(members[who].hp)>0
func can_activate() -> bool:
	return not finished() and not actor().is_empty() and not T.is_finale(actor()) and actor() not in [T.CHAMP,BINDER] and int(members[actor()].gauge)==100 and int(members[actor()].active)==0
func unavailable(id: String) -> String:
	if finished() or actor().is_empty(): return "Unavailable"
	var state: Dictionary = members[actor()]
	if actor()==BINDER:
		if id=="strike":return "The Binder deals no direct damage."
		if id=="activate":return "The Binder has no Blade Mode."
		if id not in state.moves:return "Unavailable"
		if int(state.cooldowns.get(id,0))>0:return "Cooldown %d" % int(state.cooldowns[id])
		if id=="binder_tag":return binding_reason()
		if id=="binder_observe" and binder_observed:return "Already observed"
		if id=="binder_seal" and not first_bound_seal_ready:return "Weaken and observe the First Bound"
		return ""
	return T.unavailable(actor(),id,state.moves,state.cooldowns,int(state.active)>0)
func can_bond(id: String) -> bool:
	if finished() or not PAIRS.has(id) or int(bonds.get(id,0))<100 or (id=="trio" and trio_used): return false
	var pair: Array = PAIRS[id].members
	if actor() not in pair:return false
	for who in pair:
		if not alive(who) or who not in ready:return false
	return true
func next_spell()->Dictionary:
	if first_bound:return _first_bound_spell()
	if not vault_profile.is_empty():return VaultRules.next(vault_profile,round_number,vault_round_phase,vault_inspected)
	return Morgan.spell(round_number) if morgan else (Mordred.spell(round_number) if mordred else {})
func wide_round()->bool:
	return Morgan.all_targets(round_number) if morgan else (next_spell().scope=="all" if mordred or first_bound or not vault_profile.is_empty() else round_number%3==0)
func remaining_status(who:String,id:String)->int:
	return maxi(0,int(spell_status.get(who,{}).get(id,0))-round_number+1) if morgan and alive(who) else 0
func active_statuses(who:String)->String:
	var labels:=PackedStringArray()
	for id in [Morgan.MIST,Morgan.NEEDLES,Morgan.POISON]:
		var n:=remaining_status(who,id)
		if n>0:labels.append("%s %d" % [Morgan.status_name(id),n])
	if alive(who) and int(vault_rooted.get(who,0))>=round_number:labels.append("Rooted")
	if alive(who) and int(vault_charmed.get(who,0))>=round_number:labels.append("Charm stolen")
	if alive(who) and int(vault_deceived.get(who,0))>=round_number:labels.append("Enchanted" if vault_profile=="folklore_baobhan_sith" else "Deceived")
	return " / ".join(labels)
func party_status_text()->String:
	var labels:=PackedStringArray()
	for who in party:
		var effects:=active_statuses(who)
		if not effects.is_empty():labels.append("%s: %s" % [LABELS[who],effects])
	return "  •  ".join(labels)
func telegraph() -> String:
	if morgan or mordred or first_bound or not vault_profile.is_empty():
		var next:=next_spell()
		var hint:="%s • %s" % [next.name,"All allies" if next.scope=="all" else ("Charging" if next.scope=="none" else str(LABELS.get(planned_target,"Ally")))]
		if first_bound:
			if first_bound_round_phase==1:hint+=" • Rune Ward: first hit softened"
			elif next.id=="rune_break":hint+=" • Guard the mark to expose sigils"
			elif next.id=="last_resolve":hint+=" • Protect Binder or lose observation"
			if first_bound_reinforced:hint+=" • Reinforced sigil: next hit softened"
		if not vault_profile.is_empty() and not str(next.get("hint","")).is_empty():hint+=" • "+str(next.hint)
		return hint
	if not camelot_bond.is_empty() and round_number%4==0 and not wide_round():return "Heavy stampede • "+str(LABELS.get(planned_target,"Ally"))
	var target:="Wide strike • all allies" if round_number%3==0 else "Target: "+str(LABELS.get(planned_target,"Ally"))
	if invasion:
		if round_number%3==2:return "Shell braced • "+target
		if round_number%3==0:return "Exposed belly • "+target
	return target
func can_cover(who: String) -> bool:
	return not finished() and not actor().is_empty() and who!=actor() and alive(who) and who==planned_target and not wide_round() and int(vault_rooted.get(actor(),0))<round_number and not ((mordred or first_bound or not vault_profile.is_empty()) and next_spell().scope=="none") and not cover.has(who)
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
	if who in [T.CHAMP,BINDER] or T.is_finale(who):return
	var state: Dictionary=members[who]
	if int(state.active)==0:state.gauge=mini(100,int(state.gauge)+amount)
func _spend(who: String, id: String, activated := false) -> void:
	var state: Dictionary=members[who]
	if not activated and int(state.active)>0:state.active=int(state.active)-1
	T.tick(state.cooldowns,id)
	if who==BINDER:
		var move:=move_definition(id)
		var cd:=int(move.get("cooldown",0))
		if cd>0:state.cooldowns[id]=cd
	ready.erase(who)
func _outgoing(amount:int,attackers:Array)->int:
	if attackers.is_empty() or (not morgan and vault_profile.is_empty()):return amount
	var factor:=0.0
	for who in attackers:
		var modifier:=Morgan.MIST_MULTIPLIER if remaining_status(who,Morgan.MIST)>0 else 1.0
		if int(vault_charmed.get(who,0))>=round_number:modifier*=.85
		if int(vault_deceived.get(who,0))>=round_number:modifier*=.85
		factor+=modifier
	return maxi(1,roundi(float(amount)*factor/float(attackers.size()))) if amount>0 else 0
func _clear_enemy_feedback()->void:
	helmet_just_broke=false;ally_helmet_just_broke=false;first_bound_hit_note=""
	last_vault_target="";last_vault_component_broke="";vault_hit_note=""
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
	if not vault_profile.is_empty():return _vault_damage(amount)
	if first_bound and amount>0:
		if first_bound_reinforced:
			amount=maxi(1,roundi(float(amount)*.65))
			first_bound_reinforced=false
			first_bound_hit_note=" The reinforced sigil absorbs part of the blow."
		elif first_bound_round_phase==1 and not first_bound_ward_spent:
			amount=maxi(1,roundi(float(amount)*.75))
			first_bound_ward_spent=true
			first_bound_hit_note=" The Rune Ward softens the first strike of this round."
	amount=abilities.defend(Passive.ENEMY,amount,Passive.context(enemy_hp,enemy_max,round_number))
	# The First Bound must be sealed, not slain. No damage or Bond can bypass this floor.
	var damage:=mini(maxi(0,enemy_hp-1) if first_bound else enemy_hp,maxi(0,amount))
	enemy_hp-=damage
	last_damage+=damage
	if first_bound:_update_first_bound()
	elif enemy_hp==0:result="victory"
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
	message="%s! %d damage." % [info.name,amount]+first_bound_hit_note+vault_hit_note
	if helmet_just_broke:message+=" Fafnir’s Armor absorbed the blow! Helmet shattered."
	if id=="calysta_vyrden":message+=" Allies recover a little HP."
	elif id=="clover_vyrden":message+=" Next enemy attack weakened."
	elif id=="trio":message+=" The trio is warded for the next volley."
	elif id=="clover_champ" and exposed:message+=" Exposed: next damaging hit +15%."
	_vault_post_hit()
	_end_round()
	var feedback:=abilities.feedback()
	if not feedback.is_empty():message+="  •  "+feedback
	return message
func act(action: String) -> String:
	if action.begins_with("bond:"):return _bond(action.substr(5))
	if finished() or actor().is_empty():return ""
	var who:=actor()
	var state:Dictionary=members[who]
	if who==BINDER and action not in ["guard"] and not action.begins_with("cover:"):
		return _binder_act(action)
	if action=="activate" and not can_activate():return ""
	if action.begins_with("cover:") and not can_cover(action.substr(6)):return ""
	if action not in ["strike","guard","activate"] and not action.begins_with("cover:") and not unavailable(action).is_empty():return ""
	abilities.begin_action()
	last_actor=who;last_action=action;last_members=[who];last_damage=0;_clear_enemy_feedback()
	var activated:=action=="activate"
	var power:=int(state.active)>0
	if power and T.is_calysta(who):guarding[who]=.5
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
		if damage>0 and binder_commanded and binder_species_key.is_empty() and not vault_profile.is_empty():
			damage+=4;binder_commanded=false
		damage=abilities.attack(who,damage,Passive.context(int(state.hp),int(state.max_hp),round_number,power))
		var inflicted:=_damage(_outgoing(damage,[who]))
		if inflicted>0:_gain_bond(who,21)
		message="%s deals %d damage." % [LABELS[who] if action=="strike" else str(technique.name),inflicted]+first_bound_hit_note+vault_hit_note
		if helmet_just_broke:message+=" Fafnir’s Armor absorbed the blow! Helmet shattered."
	_vault_post_hit()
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
	if int(state.active)>0 and T.is_calysta(actual):multiplier=minf(multiplier,.50)
	if ward:multiplier*=.65
	if slow:multiplier*=.76
	if binder_slowed and (first_bound or morgan or mordred or not vault_profile.is_empty() or round_number%3==0):multiplier*=.85
	if remaining_status(actual,Morgan.NEEDLES)>0:multiplier*=Morgan.NEEDLE_MULTIPLIER
	var damage:=maxi(1,ceili(float(base)*multiplier))
	damage=abilities.defend(actual,damage,Passive.context(int(state.hp),int(state.max_hp),round_number,int(state.active)>0,guarding.has(actual),actual!=who))
	if actual==T.MORDRED:
		if ally_helmet_intact and Mordred.heavy(damage):
			ally_helmet_intact=false;ally_helmet_just_broke=true;damage=0
			message+=" Fafnir’s Armor absorbed the heavy hit!"
		else:damage=maxi(1,ceili(float(damage)*Mordred.PLAYER_DEFENSE))
	var hit:=mini(int(state.hp),damage)
	state.hp=abilities.recover(actual,int(state.hp)-hit,int(state.max_hp),round_number)
	if actual!=who:state.hp=abilities.cover_healing(actual,int(state.hp),int(state.max_hp),round_number)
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
	if finished() or not binding_pending.is_empty() or not ready.is_empty():return
	if first_bound:_cast_first_bound()
	elif not vault_profile.is_empty():_cast_vault()
	elif morgan:
		_cast_morgan()
		_tick_poison()
	elif mordred:_cast_mordred()
	elif round_number%3==0:
		var amount:=_enemy_power(maxi(1,roundi(enemy_attack*.68)))
		for who in party:_enemy_hit(who,amount)
	else:
		_enemy_hit(planned_target,_enemy_power(roundi(enemy_attack*1.75) if not camelot_bond.is_empty() and round_number%4==0 else enemy_attack))
		# A lighter follow-up makes long fights meaningful without one-shotting.
		var target_index:=party.find(planned_target)
		for i in range(1,party.size()):
			var who:String=party[(target_index+i)%party.size()]
			if alive(who):
				if not binder_slowed:_enemy_hit(who,_enemy_power(maxi(1,roundi(enemy_attack*.33))))
				break
	guarding.clear();cover.clear();ward=false;slow=false;binder_slowed=false
	round_number+=1
	if first_bound:
		first_bound_round_phase=first_bound_phase
		first_bound_ward_spent=false
	if not vault_profile.is_empty():
		vault_round_phase=vault_phase
		vault_counter_spent=false
		for who in vault_rooted.keys():
			if int(vault_rooted[who])<round_number:vault_rooted.erase(who)
		for who in vault_charmed.keys():
			if int(vault_charmed[who])<round_number:vault_charmed.erase(who)
		for who in vault_deceived.keys():
			if int(vault_deceived[who])<round_number:vault_deceived.erase(who)
	_expire_morgan_status()
	for who in party:
		if alive(who):ready.append(who)
	if ready.is_empty() or (first_bound and not alive(BINDER)):result="defeat";return
	var elapsed_targeted_rounds:=round_number-1-int(float(round_number-1)/3.0)
	var offset:=elapsed_targeted_rounds%party.size()
	for i in party.size():
		var candidate:String=party[(offset+i)%party.size()]
		if alive(candidate):planned_target=candidate;break
	if first_bound and next_spell().id=="last_resolve" and alive(BINDER):planned_target=BINDER

# --- Binder combat: the creature shares its trainer's slot and actions. ---
func move_definition(id:String)->Dictionary:
	if BINDER_ACTIONS.has(id):
		var result:Dictionary=BINDER_ACTIONS[id].duplicate(true)
		if not vault_profile.is_empty():
			if id=="binder_observe":result.description="Study the Vault foe once per battle and expose its next damaging hit (+15%)."
			elif id=="binder_command" and binder_species_key.is_empty():result.description="Ward the party this round; guide the next ordinary allied damaging move (+4 damage). No personal attack or Bond bonus."
		return result
	if binder_moves.has(id):return binder_moves[id]
	return T.definition(id)

func binding_reason()->String:
	if not configured or finished() or BINDER not in party or not alive(BINDER):return "Binder unavailable"
	if not binding_pending.is_empty():return "Confirm or cancel the pending binding"
	if binder_practice:return "Binding is only available on real Tremor outings"
	if first_bound or morgan or mordred or invasion or not vault_profile.is_empty():return "This encounter cannot be captured with a tag"
	if binding_attempts<=0:return "No binding tags remaining"
	var key:=str(spec.get("enemy_sprite",""))
	if not Binder.eligible(binder_data,key):return "This creature cannot be bound yet"
	if key==binder_species_key:return "Already your companion"
	if binding_chance()<=0:return "Weaken or observe the creature first"
	return ""

func binding_chance()->int:
	if not configured or finished() or BINDER not in party or not alive(BINDER) or binder_practice or first_bound or morgan or mordred or invasion or not vault_profile.is_empty() or binding_attempts<=0:return 0
	var key:=str(spec.get("enemy_sprite",""))
	if key==binder_species_key or not Binder.eligible(binder_data,key):return 0
	return clampi(int(Binder.chance(binder_data,key,enemy_hp,enemy_max,binder_observed or exposed,binder_difficulty)),0,100)

func _binding_roll(attempt:int)->int:
	# The same outing cursor, species and attempt always give the same roll,
	# even if someone abandons and reloads an unresolved outing.
	var state:Dictionary=binder_data.get("adventures",{})
	var seed:=int(state.get("seed",A.LEGACY_SEED))
	var key:=str(spec.get("enemy_sprite",""))
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed+A.cursor(binder_data)*1000003+int(hash(key))*31+attempt*104729
	return rng.randi_range(1,100)

func resolve_binding(confirmed:bool)->String:
	if binding_pending.is_empty() or finished():return ""
	var key:=binding_pending
	binding_pending=""
	if confirmed:
		# State ownership belongs to the caller, who must persist replacement
		# before confirming here. No old companion is changed by this model.
		binding_confirmed=key
		result="victory"
		message="%s accepted your binding tag." % str(Binder.species(key).get("name",enemy))
	else:
		message="The tag is released. Your companion remains unchanged."
		_end_round()
		var feedback:=abilities.feedback()
		if not feedback.is_empty():message+="  •  "+feedback
	return message

func _binder_act(action:String)->String:
	if actor()!=BINDER or not unavailable(action).is_empty():return ""
	abilities.begin_action()
	last_actor=BINDER;last_action=action;last_members=[BINDER];last_damage=0;_clear_enemy_feedback()
	var state:Dictionary=members[BINDER]
	if action=="binder_observe":
		binder_observed=true
		_update_first_bound()
		message="Field Observation: the Binder studies %s." % enemy
		if not vault_profile.is_empty():
			exposed=true
			message+=" A weakness is revealed: next damaging hit +15%."
	elif action=="binder_command":
		binder_commanded=true
		ward=true
		message="Steady Command steadies the party. The next allied damaging move is empowered." if not vault_profile.is_empty() and binder_species_key.is_empty() else "Steady Command steadies the party. The next creature attack is empowered."
	elif action=="binder_tag":
		var chance:=binding_chance()
		var attempt:=3-binding_attempts
		binding_attempts-=1
		var roll:=_binding_roll(attempt)
		if roll<=chance:
			binding_pending=str(spec.get("enemy_sprite",""))
			message="%s accepted the tag! Confirm replacing your companion, or release it." % enemy
		else:
			message="The binding tag failed (%d%% chance). %d attempts remain." % [chance,binding_attempts]
	elif action=="binder_seal":
		first_bound_sealed=true
		result="victory"
		message="The Binder completes the final seal. The First Bound is calmed."
	else:
		var move:=move_definition(action)
		var companion_name:=str(Binder.species(binder_species_key).get("name","Companion"))
		var kind:=str(move.get("kind","damage"))
		var power:=clampi(int(move.get("power",0)),0,20)
		var damage:=maxi(0,int(move.get("damage",0)))
		message="%s uses %s." % [companion_name,str(move.get("name",action))]
		if damage>0:
			damage+=maxi(0,int(state.level)-1)
			if binder_commanded:damage+=4;binder_commanded=false
			damage=abilities.attack(BINDER,damage,Passive.context(int(state.hp),int(state.max_hp),round_number))
			var inflicted:=_damage(_outgoing(damage,[BINDER]))
			message+=" %d damage." % inflicted+first_bound_hit_note+vault_hit_note
		match kind:
			"guard":
				guarding[BINDER]=.28
				message+=" The creature braces the shared slot."
			"weaken":
				slow=true
				message+=" Enemy damage is reduced this round."
			"slow":
				binder_slowed=true
				message+=" The creature disrupts the enemy's follow-up."
			"ward":
				ward=true
				message+=" The party is warded."
			"heal":
				var weakest:=""
				var ratio:=1.0
				for who in party:
					if alive(who):
						var candidate:Dictionary=members[who]
						var hp_ratio:=float(candidate.hp)/float(candidate.max_hp)
						if hp_ratio<ratio:ratio=hp_ratio;weakest=who
				if not weakest.is_empty():
					var patient:Dictionary=members[weakest]
					var restored:=mini(int(patient.max_hp)-int(patient.hp),abilities.bonus_healing(BINDER,4+power*2,round_number))
					patient.hp=int(patient.hp)+restored
					message+=" %s recovers %d HP." % [LABELS[weakest],restored]
	_vault_post_hit()
	_spend(BINDER,action)
	_end_round()
	var feedback:=abilities.feedback()
	if not feedback.is_empty():message+="  •  "+feedback
	return message

func _update_first_bound()->void:
	if not first_bound:return
	var ratio:=float(enemy_hp)/maxf(1.,float(enemy_max))
	first_bound_phase=3 if ratio<=.34 else (2 if ratio<=.67 else 1)
	first_bound_seal_ready=ratio<=.12 and binder_observed and alive(BINDER)

func _first_bound_spell()->Dictionary:
	var phase:=first_bound_round_phase
	var beat:=posmod(round_number-1,3)
	if phase==1:
		if beat==0:return {"id":"seal_crush","name":"Seal Crush","scope":"single","power":1.05,"fx":"seal_crush"}
		if beat==1:return {"id":"sigil_wave","name":"Sigil Wave","scope":"all","power":.65,"fx":"sigil_wave"}
		return {"id":"seal_charge","name":"Gathering Sigils","scope":"none","power":0.0,"fx":"seal_charge"}
	if phase==2:
		if beat==0:return {"id":"rune_break","name":"Rune Break","scope":"single","power":1.15,"fx":"rune_break"}
		if beat==1:return {"id":"binding_storm","name":"Binding Storm","scope":"all","power":.70,"fx":"binding_storm"}
		return {"id":"seal_charge","name":"Unstable Seal","scope":"none","power":0.0,"fx":"seal_charge"}
	if beat==0:return {"id":"last_resolve","name":"Last Resolve","scope":"single","power":1.40,"fx":"last_resolve"}
	if beat==1:return {"id":"binding_storm","name":"Binding Storm","scope":"all","power":.75,"fx":"binding_storm"}
	return {"id":"seal_charge","name":"Seal Opening","scope":"none","power":0.0,"fx":"seal_charge"}

func _cast_first_bound()->void:
	var attack:=next_spell()
	last_enemy_spell=attack.duplicate()
	message+=" The First Bound uses %s!" % attack.name
	if attack.scope=="none":return
	var base:=_enemy_power(maxi(1,roundi(float(enemy_attack)*float(attack.power))))
	if attack.scope=="all":
		for who in party:_enemy_hit(who,base)
	else:
		var receiver:=str(cover.get(planned_target,planned_target))
		if not alive(receiver):receiver=planned_target
		var protected:=float(guarding.get(receiver,1.0))<=.50
		last_enemy_spell["primary"]=receiver
		_enemy_hit(planned_target,base)
		if attack.id=="rune_break":
			if protected:
				exposed=true
				message+=" Guard breaks the sigil: the next strike is amplified."
			else:
				first_bound_reinforced=true
				message+=" Unanswered Rune Break reinforces the next sigil."
		elif attack.id=="last_resolve" and not protected:
			binder_observed=false
			_update_first_bound()
			message+=" The Binder loses focus; observe again before sealing."

# --- Relic Merchant's Vault: targetable equipment and distinctive enemy rules. ---
func vault_targets()->Array[String]:
	var targets:Array[String]=[]
	if vault_profile.is_empty() or finished():return targets
	targets.append("core")
	if vault_profile==VaultRules.BOSS:
		for id in VaultRules.COMPONENTS:
			if _vault_alive(id):targets.append(id)
	return targets

func select_vault_target(id:String)->bool:
	if actor().is_empty() or not vault_targets().has(id):return false
	vault_target=id
	return true

func _vault_alive(id:String)->bool:
	return int(vault_components.get(id,{}).get("hp",0))>0

func vault_effects()->String:
	if vault_profile==VaultRules.BOSS:
		var notes:Array[String]=[]
		notes.append("Helm: core protected" if _vault_alive("helm") else "Helm broken")
		notes.append("Blade: attacks/counter" if _vault_alive("blade") else "Blade broken")
		notes.append("Amulet: %d healing left" % maxi(0,vault_heal_budget-vault_healing_done) if _vault_alive("amulet") else "Amulet broken")
		if vault_phase==3:notes.append("Core exposed")
		return " • ".join(notes)
	if vault_profile in VaultRules.MIMICS:return ("Inspected • ambush weakened" if vault_inspected else "Uninspected • surprise bite") if round_number==1 else "Grip roots; false treasure counters"
	if vault_profile in VaultRules.INVESTIGATIONS+VaultRules.MYSTERY+VaultRules.FOLKLORE:return str(next_spell().get("hint",""))
	if vault_profile=="gnome_wardens":return "Ward reduces damage; strike on open rounds"
	if vault_profile=="gnome_vanguard":return "Odd-round ward • even-round misfire"
	if vault_profile=="gnome_scouts":return "Guard against stolen charm"
	return ""

func _vault_update_phase()->void:
	if vault_profile!=VaultRules.BOSS:
		vault_phase=2 if float(enemy_hp)/float(enemy_max)<=.5 else 1
		return
	var intact:=0
	for id in VaultRules.COMPONENTS:
		if _vault_alive(id):intact+=1
	vault_phase=maxi(vault_phase,3 if intact==0 else (2 if intact<=1 or float(enemy_hp)/float(enemy_max)<=.60 else 1))

func _vault_damage(amount:int)->int:
	if amount<=0:return 0
	if vault_profile=="secret_vyrden_duel" and next_spell().id=="vyrden_ward":
		amount=maxi(1,roundi(float(amount)*.65))
	var target:=vault_target if vault_targets().has(vault_target) else "core"
	last_vault_target=target
	if vault_profile==VaultRules.BOSS and target!="core":
		var component:Dictionary=vault_components[target]
		var hit:=mini(int(component.hp),maxi(0,amount))
		component.hp=int(component.hp)-hit
		last_damage+=hit
		vault_hit_note=" %s takes the blow." % str(component.name)
		if int(component.hp)==0:
			last_vault_component_broke=target
			vault_target="core"
			vault_hit_note=" %s shatters; its effect is permanently disabled." % str(component.name)
		_vault_update_phase()
		return hit
	if vault_profile in VaultRules.INVESTIGATIONS+VaultRules.MYSTERY+VaultRules.FOLKLORE:
		var spell_id:=str(next_spell().id)
		if spell_id=="afanc_dam":
			amount=maxi(1,roundi(float(amount)*.72))
			vault_hit_note=" The dam cushions the impact."
		elif spell_id in ["knight_oath","mirror_reflect"]:
			amount=maxi(1,roundi(float(amount)*(.82 if vault_inspected else .68)))
			vault_hit_note=" Guarded stance softens the hit."
		elif spell_id=="doppel_guard" and not vault_counter_spent:
			vault_counter_spent=true
			amount=maxi(1,roundi(float(amount)*(.82 if vault_inspected else .62)))
			vault_hit_note=" The stolen stance deflects the first blow; now open."
		elif spell_id=="duel_wing":
			amount=maxi(1,roundi(float(amount)*.78))
			vault_hit_note=" Clover’s wing guard softens the hit."
		elif spell_id in ["train_brake","knight_open","mirror_shatter","lantern_dim","doppel_open","fae_open","afanc_lash"]:
			amount=maxi(1,roundi(float(amount)*1.18))
			vault_hit_note=" Exposed defenses amplify the hit."
	elif vault_profile=="gnome_wardens" and next_spell().id=="gnome_ward":
		amount=maxi(1,roundi(float(amount)*.65))
		vault_hit_note=" The armored ward softens the hit."
	elif vault_profile=="gnome_vanguard":
		amount=maxi(1,roundi(float(amount)*(.72 if round_number%2==1 else 1.20)))
		vault_hit_note=" The enchantment deflects the blow." if round_number%2==1 else " The misfire leaves a clear opening."
	elif vault_profile in VaultRules.MIMICS and vault_inspected and round_number==1:
		amount=maxi(1,roundi(float(amount)*1.12))
		vault_hit_note=" The revealed mimic is vulnerable."
	if vault_profile==VaultRules.BOSS:
		if _vault_alive("helm"):
			amount=maxi(1,roundi(float(amount)*.70))
			vault_hit_note=" The Helm protects the core."
		elif vault_phase==3:
			amount=maxi(1,roundi(float(amount)*1.20))
			vault_hit_note=" The exposed core takes extra damage."
	amount=abilities.defend(Passive.ENEMY,amount,Passive.context(enemy_hp,enemy_max,round_number))
	# A core reduced to one HP is not a victory until every relic is broken.
	# Overkill never spills into a different component or refills its HP.
	var floor_hp:=1 if vault_profile==VaultRules.BOSS and vault_phase<3 else 0
	var hit:=mini(maxi(0,enemy_hp-floor_hp),maxi(0,amount))
	enemy_hp-=hit
	last_damage+=hit
	_vault_update_phase()
	if enemy_hp==0:result="victory"
	elif enemy_hp==1 and floor_hp==1:vault_hit_note+=" Disable the remaining relics to finish the core."
	return hit

func _vault_post_hit()->void:
	if vault_profile.is_empty() or finished() or last_damage<=0 or vault_counter_spent or not alive(last_actor):return
	var blade_counter:=vault_profile==VaultRules.BOSS and last_vault_target=="core" and _vault_alive("blade")
	var mimic_counter:bool=vault_profile in VaultRules.MIMICS and next_spell().id=="mimic_lure"
	var investigation_counter:bool=vault_profile in VaultRules.INVESTIGATIONS and str(next_spell().id) in ["knight_oath","mirror_reflect"]
	if not blade_counter and not mimic_counter and not investigation_counter:return
	vault_counter_spent=true
	message+=" The guarded stance counters the attacker." if investigation_counter else (" Restless Blade counters the attacker." if blade_counter else " The false treasure snaps shut on the attacker.")
	# A reaction is attributed to the actual attacking actor, not a
	# telegraphed target, and cannot consume an unrelated ally's cover.
	_enemy_hit(last_actor,maxi(1,roundi(float(enemy_attack)*(.22 if investigation_counter and vault_inspected else (.32 if investigation_counter else (.26 if blade_counter else .38))))),"",false)

func _vault_heal_core()->void:
	if vault_profile!=VaultRules.BOSS or not _vault_alive("amulet") or vault_healing_done>=vault_heal_budget or enemy_hp>=enemy_max:return
	var restored:=mini(enemy_max-enemy_hp,mini(vault_heal_budget-vault_healing_done,maxi(1,roundi(float(enemy_max)*.03))))
	enemy_hp+=restored;vault_healing_done+=restored
	message+=" The Amulet restores %d core HP (%d reserve remains)." % [restored,vault_heal_budget-vault_healing_done]
	# Phases never regress when the bounded heal crosses a threshold.

func _cast_vault()->void:
	var attack:=next_spell()
	last_enemy_spell=attack.duplicate()
	message+=" %s uses %s!" % [enemy,attack.name]
	if attack.scope!="none":
		var multiplier:=float(attack.power)
		if vault_profile==VaultRules.BOSS and _vault_alive("blade"):multiplier*=1.20
		var base:=_enemy_power(maxi(1,roundi(float(enemy_attack)*multiplier)))
		if attack.scope=="all":
			for who in party:_enemy_hit(who,base)
		else:
			var receiver:=str(cover.get(planned_target,planned_target))
			if not alive(receiver):receiver=planned_target
			var braced:=float(guarding.get(receiver,1.0))<=.50
			last_enemy_spell["primary"]=receiver
			_enemy_hit(planned_target,base)
			if alive(receiver) and not braced:
				if attack.id in ["doppel_feint","fae_charm"]:
					if abilities.resist_deception(receiver,round_number):
						message+=" %s %s." % [LABELS[receiver],"resists the enchantment" if attack.id=="fae_charm" else "sees through the false attack"]
					else:
						vault_deceived[receiver]=round_number+1
						message+=" %s is %s; next-round damage reduced by 15%%." % [LABELS[receiver],"enchanted" if attack.id=="fae_charm" else "deceived"]
				elif attack.id=="fae_drain":
					var gain:=mini(enemy_max-enemy_hp,mini(maxi(0,vault_heal_budget-vault_healing_done),roundi(float(last_enemy_hits.get(receiver,0))*.45)))
					if gain>0:
						enemy_hp+=gain;vault_healing_done+=gain
						message+=" The fairy drains %d HP." % gain
				elif attack.id=="stolen_charm":
					vault_charmed[receiver]=round_number+1
					abilities.suppress_gear(receiver,round_number+1)
					message+=" %s loses their charm for one round; equipment is not lost." % LABELS[receiver]
				elif attack.id in ["mimic_grip","lantern_snare"]:
					vault_rooted[receiver]=round_number+1
					message+=" %s is rooted and cannot cover next round." % LABELS[receiver]
			elif braced and attack.id in ["stolen_charm","mimic_grip","lantern_snare","doppel_feint","fae_charm","fae_drain"]:message+=" The brace prevents the status."
	_vault_heal_core()
