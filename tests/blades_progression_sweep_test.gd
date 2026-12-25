extends SceneTree
## Endgame-wide progression audit. Always use real combat actions, earned
## training, purchased gear, and the same difficulty scaling as the game.
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const O:=preload("res://scripts/blades/blades_opening.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
const Binder:=preload("res://scripts/blades/tremor_binder.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const Morgan:=preload("res://scripts/blades/morgan_boss.gd")
const Mordred:=preload("res://scripts/blades/mordred_boss.gd")
var failures:=0
var runs:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func fixture(level:int, trained:bool, geared:bool)->Dictionary:
	var d:=S.initial()
	d.checkpoint="chapter26_complete"
	d.flags={"chapter26_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true}
	var missions:=maxi(4*(level-4),3)
	d.adventures={"tremors":missions,"seed":12345}
	for key in Binder.required_species().slice(0,8):J.observe(d,A.order(d,"tremors"),key)
	check(Binder.recruit(d) and Binder.replace(d,"tremor_amphisbaena"),"Optional party legitimately recruited")
	if trained:
		for day in range(1,25):
			d.day=day
			for who in T.PATHS:
				if T.can_train(d,who):T.train(d,who)
		check(T.valid_training(d),"Training ledger valid")
	if geared:
		# Vault first clears at Lv5; this fixture earns a budget over many
		# outings and then uses the normal one-copy shop/equip transactions.
		d.adventures.tremors=4
		check(V.accept(d) and V.visit(d),"Merchant reached")
		for clue in V.CLUES:check(V.examine(d,clue),"Clue collected")
		for id in V.ENCOUNTERS:
			if id in V.MIMICS:check(V.inspect_mimic(d,id,true),"Mimic inspected")
			check(V.record_victory(d,id),"Vault cleared")
		check(V.finish(d),"Merchant rewards paid")
		for i in range(5,41):
			d.adventures.tremors=i
			d.day=maxi(int(d.day),i)
			check(V.award_outing(d),"Mark reward credited exactly once")
		var loadout:Dictionary={
			T.DRAGON:["oak_leaf_ward","sun_medallion"],
			T.JACKET:["lion_clasp","hearth_bead"],
			T.VYRDEN:["moonstone_guard","silver_hourglass"],
			T.CHAMP:["last_ember","azure_whetstone"],
			T.BINDER:["copper_ward","crescent_fang"]}
		for who in loadout:
			for id in loadout[who]:
				check(V.buy(d,id) and V.equip(d,who,V.item(id).slot,id),"Earned gear purchased and equipped: "+id)
		check(V.valid_state(d),"Equipped progression state valid")
	return d

func fraction(b:B)->float:
	var total:=0;var capacity:=0
	for who in b.party:
		total+=int(b.members[who].hp);capacity+=int(b.members[who].max_hp)
	return float(total)/maxi(1,capacity)

func best_attack(b:B,protect:float)->String:
	var who:=b.actor()
	var state:Dictionary=b.members[who]
	var power:=int(state.active)>0
	var best:="binder_command" if who==T.BINDER else "strike"
	var score:float=0.0 if who==T.BINDER else T.basic_damage(who,power)-protect
	for id in state.moves:
		if not b.unavailable(id).is_empty():continue
		var move:=b.move_definition(id)
		var damage:=float(move.get("damage",0))
		if damage<=0:continue
		var value:=damage-protect*float(move.get("counter",1.0))
		if not power:value+=float(move.get("charge",0))*.06
		if value>score:score=value;best=id
	return best if who!=T.BINDER or b.unavailable(best).is_empty() else "guard"

func play(b:B,policy:int,careless:=false)->void:
	for i in 180:
		if b.finished():break
		var who:=b.actor()
		if who.is_empty():break
		var state:Dictionary=b.members[who]
		var hp:=float(state.hp)/int(state.max_hp)
		var spell:=b.next_spell()
		var scope:=str(spell.get("scope","all" if b.wide_round() else "single"))
		if b.first_bound and who==T.BINDER:
			if b.first_bound_seal_ready:b.act("binder_seal");continue
			if not b.binder_observed:b.act("binder_observe");continue
		if b.vault_profile==V.ENCOUNTERS.back():
			for component in ["blade","amulet","helm","core"]:
				if b.vault_targets().has(component):b.select_vault_target(component);break
		if careless:
			if b.act(best_attack(b,0.0) if who==T.BINDER else "strike").is_empty():break
			continue
		# Each policy can choose a different health threshold or attack/defense
		# tradeoff. No gauge, HP, damage, or cooldown mutation by the solver.
		var risk:=scope=="all" or (scope in ["single","adjacent"] and b.planned_target==who)
		var protect:float=float(b.enemy_attack)*([.40,.75,1.1,.18][policy] if risk else 0.0)
		var used:=false
		for id in ["trio","calysta_vyrden","clover_vyrden","clover_calysta","clover_champ"]:
			if b.can_bond(id):
				b.act("bond:"+id);used=true;break
		if used:continue
		var action:=best_attack(b,protect)
		if scope=="single" and b.can_cover(b.planned_target) and hp>.50 and (float(b.members[b.planned_target].hp)/b.members[b.planned_target].max_hp<[.40,.53,.62,.25][policy] or (b.first_bound and spell.get("id")=="last_resolve")):action="cover:"+b.planned_target
		elif risk and (hp<[.29,.43,.56,.17][policy] or (b.first_bound and spell.get("id") in ["rune_break","last_resolve"])) and (who==T.BINDER or float(b.move_definition(action).get("counter",1.0))>.38):action="guard"
		elif b.can_activate() and (scope=="none" or not risk or hp>.65):action="activate"
		elif who==T.BINDER and scope=="all" and b.unavailable("binder_command").is_empty() and hp<.60:action="binder_command"
		if b.act(action).is_empty():break

func evaluate(record:Dictionary,data:Dictionary,mode:String,lineup:String,careless:=false)->Dictionary:
	var best:={"win":false,"hp":0.0,"rounds":999}
	var spec:=record.duplicate(true);spec.lineup=lineup
	for policy in (1 if careless else 4):
		var b:=B.new()
		check(b.configure(spec,data,mode), "Valid fight "+str(record.enemy)+" "+lineup)
		play(b,policy,careless)
		if b.success():
			var hp:=fraction(b)
			if not best.win or hp>best.hp or (is_equal_approx(hp,best.hp) and b.round_number<best.rounds):best={"win":true,"hp":hp,"rounds":b.round_number}
		# The actual encounter invariants must hold even on unsuccessful runs.
		for who in b.party:check(int(b.members[who].hp)>=0 and int(b.members[who].hp)<=int(b.members[who].max_hp),"Bounded health")
		check(b.enemy_hp>=0 and b.enemy_hp<=b.enemy_max,"Bounded enemy HP")
		if best.win and best.hp>=.45:break
	runs+=1
	return best

func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var records:Array=[]
	for e in A.catalog("tremors"):
		if e.has("battle"):records.append({"spec":e.battle,"recommended":int(e.recommended_level),"id":e.id})
	records.append({"spec":O.TARASQUE,"recommended":8,"id":"tarasque"})
	records.append({"spec":Morgan.record(),"recommended":8,"id":"morgan"})
	records.append({"spec":Mordred.record(),"recommended":8,"id":"mordred"})
	var prepared:=fixture(8,true,true)
	var trained:=fixture(8,true,false)
	var bare:=fixture(8,false,false)
	var base:Dictionary={}
	for lv in range(5,9):base[lv]=fixture(lv,false,false)
	var wins:Dictionary={};var hp_sums:Dictionary={};var rounds:Dictionary={}
	var spam_losses:=0
	var prepared_before:=JSON.stringify(prepared)
	for mode in B.MODES:
		for row in records:
			for lineup in B.LINEUPS:
				for profile in ["recommended","max_bare","max_trained","max_geared"]:
					var data:Dictionary=base[maxi(5,row.recommended)] if profile=="recommended" else (bare if profile=="max_bare" else (trained if profile=="max_trained" else prepared))
					var result:=evaluate(row.spec,data,mode,lineup)
					var key:String=mode+" "+profile
					if result.win:
						wins[key]=int(wins.get(key,0))+1
						hp_sums[key]=float(hp_sums.get(key,0.0))+result.hp
						rounds[key]=int(rounds.get(key,0))+result.rounds
					else:
						print("POLICY NO WIN ",key," ",row.id," ",lineup)
						if profile in ["max_trained","max_geared"]:check(false,"Prepared maximum-level party has tactical win "+mode+" "+row.id+" "+lineup)
				if mode=="nightmare":
					var reckless:=evaluate(row.spec,prepared,mode,lineup,true)
					if not reckless.win:spam_losses+=1
		print("Completed mode ",mode," configurations ",runs)
	# Compare progression at equal levels to isolate gear/training effects.
	for mode in B.MODES:
		for profile in ["recommended","max_bare","max_trained","max_geared"]:
			var key:String=mode+" "+profile
			var n:=maxi(1,int(wins.get(key,0)))
			print("SWEEP ",key," wins ",wins.get(key,0),"/",records.size()*B.LINEUPS.size()," mean HP ",roundi(100.0*float(hp_sums.get(key,0))/n),"% mean rounds ",snappedf(float(rounds.get(key,0))/n,.1))
		# Separate quest boss audit, with real discovery/quest state and the same
	# purchased gear. Repeat Vault fights use the intended archive specs.
	var shrine:=prepared.duplicate(true)
	for key in Binder.required_species():J.observe(shrine,A.order(shrine,"tremors"),key)
	for i in 3:check(Binder.clue(shrine,i),"First Bound clue")
	var quest_paths:=0
	for mode in B.MODES:
		for lineup in B.LINEUPS:
			for id in V.ENCOUNTERS:
				var record:=V.encounter(prepared,id,true)
				var result:=evaluate(record,prepared,mode,lineup)
				check(result.win,"Prepared Vault replay "+id+" "+mode+" "+lineup)
				quest_paths+=1
			if lineup.begins_with("binder_"):
				var result:=evaluate(B.first_bound_record(lineup),shrine,mode,lineup)
				check(result.win,"Prepared First Bound "+mode+" "+lineup)
				quest_paths+=1
	print("Prepared quest encounters: ",quest_paths)
	check(JSON.stringify(prepared)==prepared_before,"Simulated fights do not mutate training or equipment save")
	print("Prepared Nightmare spam losses ",spam_losses,"/",records.size()*B.LINEUPS.size())
	check(spam_losses>=records.size()*B.LINEUPS.size()/4,"Prepared Nightmare cannot be trivialized by strike spam")
	check(T.valid_training(prepared) and V.valid_state(prepared),"Audit training and equipment fixture remains valid")
	print("BLADES PROGRESSION SWEEP: ",runs," fight configurations; failures ",failures)
	quit(int(failures>0))
