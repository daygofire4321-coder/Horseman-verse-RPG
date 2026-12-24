extends SceneTree
## Actual Binder model regression: recruitment gating, one shared turn/HP,
## deterministic catch rolls, cancellation, fresh encounters and shrine seal.
const B:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
const Binder:=preload("res://scripts/blades/tremor_binder.gd")
const CAT:="tremor_binder"
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func fixture(recruit:=true,full_journal:=false,level:=4)->Dictionary:
	var data:=S.initial()
	data.checkpoint="chapter18_complete"
	data.flags={"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true}
	data.adventures={"tremors":maxi(3,4*(level-4)),"seed":7319}
	var records:=Binder.required_species() if full_journal else Binder.required_species().slice(0,8)
	for key in records:J.observe(data,A.order(data,"tremors"),key)
	if recruit:check(Binder.recruit(data),"Earned Binder recruitment accepted")
	return data
func event_for(key:String)->Dictionary:
	for row in A.catalog("tremors"):
		if row.creature_sprite==key:return row.battle.duplicate(true)
	return {}
func model(data:Dictionary,record:Dictionary,lineup:="binder_clover",mode:="normal",practice:=false)->B:
	var b:=B.new()
	var spec:=record.duplicate(true);spec.lineup=lineup
	check(b.configure(spec,data,mode,practice),"Configure "+lineup+" "+mode+" "+str(record.get("enemy","?")))
	return b
func attack(b:B)->String:
	var who:=b.actor()
	if who==CAT:
		var best:="binder_command"
		var damage:=0
		for id in b.members[who].moves:
			var move:=b.move_definition(id)
			if b.unavailable(id).is_empty() and int(move.get("damage",0))>damage:best=id;damage=int(move.damage)
		if not b.unavailable(best).is_empty():best="guard"
		return best
	var state:Dictionary=b.members[who]
	var id:="strike"
	var damage:=T.basic_damage(who,int(state.active)>0)
	for move in state.moves:
		var spec:=T.definition(move)
		if b.unavailable(move).is_empty() and int(spec.damage)>damage:id=move;damage=int(spec.damage)
	return id
func advance_to_binder(b:B)->void:
	for i in 3:
		if b.finished() or b.actor()==CAT:break
		b.act(attack(b))
func binding_progress(b:B)->void:
	for i in 40:
		if b.finished():break
		if b.actor()==CAT:
			if b.binding_chance()>0:return
			var action:="binder_observe" if not b.binder_observed else "binder_command"
			if not b.unavailable(action).is_empty():action="guard"
			if b.act(action).is_empty():break
		else:
			if b.act(attack(b)).is_empty():break
func seal_setup(data:Dictionary)->Dictionary:
	check(Binder.shrine_available(data),"Complete original journal opens shrine")
	for i in 3:check(Binder.clue(data,i),"Record shrine clue %d" % i)
	return data
func boss_strategy(b:B)->Array:
	var phases:Dictionary={}
	for i in 160:
		if b.finished():break
		phases[b.first_bound_phase]=true
		var who:=b.actor()
		if who.is_empty():break
		if who==CAT:
			if b.first_bound_seal_ready:b.act("binder_seal");continue
			if not b.binder_observed:b.act("binder_observe");continue
		var spell:=b.next_spell()
		var state:Dictionary=b.members[who]
		var health:=float(state.hp)/float(state.max_hp)
		var action:=attack(b)
		var bonded:=false
		for id in b.bonds:
			if b.can_bond(id):
				b.act("bond:"+id);bonded=true;break
		if bonded:continue
		if spell.scope=="none" and b.can_activate():action="activate"
		elif who==CAT and spell.scope=="all" and b.unavailable("binder_command").is_empty():action="binder_command"
		elif spell.scope=="single" and b.can_cover(b.planned_target) and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<.45 and health>.52:
			action="cover:"+b.planned_target
		elif spell.scope=="single" and who==b.planned_target and (health<.50 or spell.id in ["rune_break","last_resolve"]):action="guard"
		elif spell.scope=="all" and health<.35:action="guard"
		if b.act(action).is_empty():break
	return phases.keys()
func careless_strategy(b:B)->void:
	# Attack-spam policy: ordinary strikes, creature damage, no team
	# protection/timed activation/Bonds, but still observes and seals if able.
	for i in 150:
		if b.finished():break
		var who:=b.actor()
		if who==CAT:
			if b.first_bound_seal_ready:b.act("binder_seal")
			elif not b.binder_observed:b.act("binder_observe")
			else:b.act(attack(b))
		else:b.act("strike")
func creature_moves(data:Dictionary)->void:
	var unlocked:=seal_setup(data.duplicate(true))
	check(Binder.record_first_bound(unlocked) and Binder.seal_reward(unlocked),"Post-quest creature fixture")
	var count:=0
	for key in Binder.ELIGIBLE:
		var creature:=Binder.species(key)
		if creature.is_empty():continue
		var prepared:=unlocked.duplicate(true)
		check(Binder.replace(prepared,key),"Choose actual species "+key)
		for move in creature.moves:
			var b:=model(prepared,event_for("tremor_cockatrice"))
			var hp:=b.enemy_hp
			check(not b.act(move.id).is_empty(),"Usable companion move "+str(move.id))
			check(b.last_actor==CAT and b.last_action==move.id and CAT not in b.ready and b.ready.size()==2,"Companion move uses exactly one turn")
			check((b.enemy_hp<hp) if int(move.damage)>0 else b.enemy_hp==hp,"Only damaging beast moves inflict HP damage")
			if move.kind=="guard":check(b.guarding.has(CAT),"Creature stance guards shared slot")
			elif move.kind=="ward":check(b.ward,"Creature ward protects party")
			elif move.kind=="weaken":check(b.slow,"Weakening beast attack reduces enemy strike")
			elif move.kind=="slow":check(b.binder_slowed,"Control beast disrupts follow-up")
			check(b.act(move.id).is_empty(),"Cannot spend multiple beast moves per shared turn")
			count+=1
	print("BINDER CREATURE MOVES: ",count," distinct actual ability routes")
func phase_checks(data:Dictionary)->void:
	var prepared:=seal_setup(data.duplicate(true))
	check(Binder.replace(prepared,"tremor_amphisbaena"),"Phase fixture companion")
	var shrine:=B.first_bound_record("binder_clover")
	var warded:=model(prepared,shrine);var unwarded:=model(prepared,shrine)
	# Controlled phase states test the exact mechanics independently of
	# policy. The complete 24-path fights below exercise natural transitions.
	warded.first_bound_ward_spent=false;unwarded.first_bound_ward_spent=true
	warded.act("amphisbaena_bite");unwarded.act("amphisbaena_bite")
	check(warded.last_damage<unwarded.last_damage and warded.first_bound_ward_spent,"Rune Ward actually mitigates the first blow")
	var braced:=model(prepared,shrine);var careless:=model(prepared,shrine)
	for sim in [braced,careless]:
		sim.first_bound_phase=2;sim.first_bound_round_phase=2;sim.round_number=1
		check(sim.next_spell().id=="rune_break","Phase two discloses Guard counter")
	for i in 3:braced.act("guard");careless.act(attack(careless))
	check(braced.exposed and not braced.first_bound_reinforced,"Guarding Rune Break exposes the sigil")
	check(careless.first_bound_reinforced and not careless.exposed,"Ignoring Rune Break reinforces next strike")
	var safe:=model(prepared,shrine);var unsafe:=model(prepared,shrine)
	for sim in [safe,unsafe]:
		sim.first_bound_phase=3;sim.first_bound_round_phase=3;sim.round_number=1
		sim.binder_observed=true;sim.planned_target=CAT
		check(sim.next_spell().id=="last_resolve","Final phase discloses Binder mark")
	for i in 3:safe.act("guard");unsafe.act(attack(unsafe))
	check(safe.binder_observed and not unsafe.binder_observed,"Guard preserves Binder observation; ignoring loses focus")
func _initialize()->void:call_deferred("run")
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var old:=fixture(false)
	for lineup in ["binder_clover","binder_calysta","binder_vyrden"]:
		check(not B.allowed_lineup(old,lineup),"Unrecruited lineup locked "+lineup)
		old.tremor_lineup=lineup
		check(B.selected_lineup(old)=="trio","Invalid saved Binder lineup falls back")
	var data:=fixture()
	check(Binder.companion(data)=="","Recruiting does not fabricate a creature")
	var record:=event_for("tremor_cockatrice")
	check(not record.is_empty() and Binder.eligible(data,"tremor_cockatrice"),"Real combat eligible creature")
	var b:=model(data,record)
	check(b.party.size()==3 and b.members.size()==3 and b.members[CAT].level==A.level(data,"tremors"),"Binder occupies exactly one shared levelled slot")
	var before:=b.enemy_hp;var ready_before:=b.ready.duplicate();var tags:=b.binding_attempts
	check(b.act("strike").is_empty() and b.act("activate").is_empty() and b.act("binder_tag").is_empty(),"No personal attack, transformation, or healthy target binding")
	check(b.enemy_hp==before and b.ready==ready_before and b.binding_attempts==tags,"Invalid actions cost nothing")
	check(not b.act("binder_observe").is_empty() and b.binder_observed and b.last_damage==0 and CAT not in b.ready,"Observation consumes exactly one shared turn")
	check(b.act("binder_command").is_empty(),"Cannot command a second turn")
	# Find a stable outing seed that succeeds at the first eligible health.
	var pending:B
	for seed_value in range(1,60):
		var prepared:=data.duplicate(true);prepared.adventures.seed=seed_value
		var candidate:=model(prepared,record)
		binding_progress(candidate)
		if candidate.finished() or candidate.actor()!=CAT or candidate.binding_chance()==0:continue
		var chance:=candidate.binding_chance()
		var retry:=model(prepared,record)
		binding_progress(retry)
		check(retry.binding_chance()==chance and retry.enemy_hp==candidate.enemy_hp,"Same outing reruns identically")
		var choice_before:=Binder.companion(prepared)
		var remaining:=candidate.ready.duplicate()
		candidate.act("binder_tag");retry.act("binder_tag")
		check(candidate.binding_pending==retry.binding_pending and candidate.binding_attempts==1,"Deterministic retry; exactly one tag spent")
		check(Binder.companion(prepared)==choice_before,"No save mutation before confirmation")
		if candidate.binding_pending.is_empty():continue
		check(candidate.actor().is_empty() and candidate.act("guard").is_empty() and candidate.act("binder_tag").is_empty(),"Pending choice pauses every action")
		var cancel:=candidate.resolve_binding(false)
		check(not cancel.is_empty() and candidate.binding_pending.is_empty() and candidate.binding_attempts==1 and CAT not in candidate.ready,"Decline resumes without refunding the turn/tag")
		check(Binder.companion(prepared)==choice_before,"Decline retains the old companion")
		check(Binder.replace(prepared,retry.binding_pending),"Atomic state accepts selected species")
		check(not retry.resolve_binding(true).is_empty() and retry.success() and retry.binding_confirmed=="tremor_cockatrice","Successful confirmation resolves encounter")
		check(not retry.resolve_binding(true).length() and Binder.companion(prepared)=="tremor_cockatrice","Cannot resolve or grant twice")
		data=prepared;pending=retry;break
	check(pending!=null,"A legal tag can capture at weakened health")
	check(Binder.companion(data)=="tremor_cockatrice","First bound creature persists")
	# New encounter uses that creature's unique moves and no separate action.
	var beast:=model(data,event_for("tremor_amphisbaena"))
	check(beast.binder_species_key=="tremor_cockatrice" and "cockatrice_peck" in beast.members[CAT].moves,"Unique beast moves populated")
	var initial:=beast.enemy_hp
	beast.act("cockatrice_peck")
	check(beast.enemy_hp<initial and beast.last_damage>0 and CAT not in beast.ready,"Only beast attack consumes Binder turn")
	check(beast.act("cockatrice_gaze").is_empty(),"No second companion attack on the same turn")
	# An already-bound creature is never released until a newly accepted
	# species is explicitly committed. Invalid/failed attempts spend nothing
	# except their own tag and actual Binder turn.
	var replacement_record:=event_for("tremor_amphisbaena")
	var replaced:=false
	var exhausted:=false
	for seed_value in range(1,100):
		var prepared:=data.duplicate(true);prepared.adventures.seed=seed_value
		var candidate:=model(prepared,replacement_record)
		binding_progress(candidate)
		if candidate.finished() or candidate.actor()!=CAT or candidate.binding_chance()==0:continue
		candidate.act("binder_tag")
		if not candidate.binding_pending.is_empty() and not replaced:
			check(Binder.companion(prepared)=="tremor_cockatrice","Old companion remains before replacement")
			check(Binder.replace(prepared,candidate.binding_pending),"Accept a different species")
			check(not candidate.resolve_binding(true).is_empty() and Binder.companion(prepared)=="tremor_amphisbaena","Replace only one companion")
			var saved:Dictionary=JSON.parse_string(JSON.stringify(prepared))
			check(Binder.valid_state(saved) and Binder.companion(saved)=="tremor_amphisbaena","Replacement survives JSON reload")
			replaced=true
		elif candidate.binding_pending.is_empty() and not exhausted:
			check(candidate.binding_attempts==1 and Binder.companion(prepared)=="tremor_cockatrice","Failed tag uses one chance without releasing old creature")
			while candidate.actor()!=CAT and not candidate.finished():
				candidate.act("guard")
			if candidate.finished() or candidate.binding_chance()==0:continue
			candidate.act("binder_tag")
			if not candidate.binding_pending.is_empty():candidate.resolve_binding(false)
			check(candidate.binding_attempts==0 and candidate.binding_chance()==0,"Both attempts exhausted")
			check(Binder.companion(prepared)=="tremor_cockatrice","Second failed or declined tag retains old creature")
			while candidate.actor()!=CAT and not candidate.finished():candidate.act("guard")
			if not candidate.finished():check(candidate.act("binder_tag").is_empty() and candidate.binding_attempts==0,"Third tag never allowed")
			exhausted=true
		elif not candidate.binding_pending.is_empty():candidate.resolve_binding(false)
		if replaced and exhausted:break
	check(replaced and exhausted,"Exercised real replacement and tag exhaustion")
	var no_capture:=model(data,event_for("tremor_amphisbaena"),"binder_clover","normal",true)
	check(no_capture.binding_chance()==0 and not no_capture.binding_reason().is_empty(),"No practice binding")
	var gate:=B.new()
	var shrine:=B.first_bound_record("binder_vyrden")
	check(not gate.configure(shrine,data,"normal"),"Shrine cannot bypass research and clues")
	phase_checks(fixture(true,true,4))
	creature_moves(fixture(true,true,4))
	var trial_count:=0
	for level in [4,10]:
		for mode in B.MODES:
			for lineup in ["binder_clover","binder_calysta","binder_vyrden"]:
				var prepared:=seal_setup(fixture(true,true,level))
				check(Binder.replace(prepared,"tremor_amphisbaena"),"Valid pre-seal companion")
				var test:=model(prepared,shrine,lineup,mode)
				var phases:=boss_strategy(test);trial_count+=1
				check(test.success() and test.first_bound_sealed and test.enemy_hp>0,"Winnable shrine seal "+lineup+" "+mode+" Lv"+str(level)+" remaining "+str(test.enemy_hp))
				check(phases.size()==3 and test.binding_attempts==2,"All three phases reached; no ordinary tag spent")
				if mode in ["nightmare","normal"]:
					var remaining_hp:=0
					for who in test.party:remaining_hp+=int(test.members[who].hp)
					print("First Bound ",mode," ",lineup," Lv",level,": ",test.round_number," rounds; ",remaining_hp," party HP remaining")
				check(Binder.record_first_bound(prepared) and Binder.seal_reward(prepared),"Complete unique seal reward")
				check(not Binder.record_first_bound(prepared) and not Binder.seal_reward(prepared),"One-time reward cannot repeat")
	for lineup in ["binder_clover","binder_calysta","binder_vyrden"]:
		var data_bad:=seal_setup(fixture(true,true,4))
		# A stronger high-severity beast makes this a harsher test of attack spam.
		check(Binder.replace(data_bad,"tremor_redcap"),"Offensive beast fixture")
		var careless:=model(data_bad,shrine,lineup,"nightmare")
		careless_strategy(careless)
		check(careless.finished() and not careless.success(),"Nightmare punishes strike spam "+lineup)
		print("First Bound Nightmare careless ",lineup,": ",careless.round_number," rounds enemy HP ",careless.enemy_hp)
	print("BINDER COMBAT: ",trial_count," shrine difficulty/lineup/level paths, failures ",failures)
	quit(0 if failures==0 else 1)
