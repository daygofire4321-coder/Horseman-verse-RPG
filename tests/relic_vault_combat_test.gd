extends SceneTree
## Actual optional combat model regressions. No save file or unrelated
## campaign is changed; every quest state mutation targets a fixture copy.
const B:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
const Binder:=preload("res://scripts/blades/tremor_binder.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const P:=preload("res://scripts/blades/passive_abilities.gd")
const CAT:="tremor_binder"
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func fixture(level:=5,companion:=true)->Dictionary:
	var d:=S.initial()
	d.checkpoint="chapter18_complete"
	d.flags={"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true}
	d.adventures={"tremors":maxi(4,4*(level-4)),"seed":7219}
	for key in Binder.required_species().slice(0,8):J.observe(d,A.order(d,"tremors"),key)
	check(Binder.recruit(d),"Recruit optional Binder")
	if companion:check(Binder.replace(d,"tremor_amphisbaena"),"Bind legitimate pre-seal beast")
	check(V.accept(d) and V.visit(d),"Accept and enter Vault")
	for clue in V.CLUES:check(V.examine(d,clue),"Inspect Vault clue")
	return d
func record_for(d:Dictionary,id:String,inspected:=true)->Dictionary:
	for key in V.ENCOUNTERS:
		if key==id:
			if key in V.MIMICS:check(V.inspect_mimic(d,key,inspected),"Mimic choice")
			return V.encounter(d,id)
		if key in V.MIMICS:check(V.inspect_mimic(d,key,true),"Earlier mimic")
		check(V.record_victory(d,key),"Earlier victory fixture")
	return {}
func model(d:Dictionary,r:Dictionary,lineup:="trio",mode:="normal",practice:=false)->B:
	var b:=B.new();var s:=r.duplicate(true);s.lineup=lineup
	check(b.configure(s,d,mode,practice),"Configure "+str(r.get("id"))+" "+lineup+" "+mode)
	return b
func best_action(b:B)->String:
	var who:=b.actor()
	if who==CAT:
		var best:="binder_command";var power:=0
		for id in b.members[who].moves:
			var move:=b.move_definition(id)
			if b.unavailable(id).is_empty() and int(move.get("damage",0))>power:best=id;power=int(move.damage)
		return best if b.unavailable(best).is_empty() else "guard"
	var s:Dictionary=b.members[who]
	var best:="strike";var power:=T.basic_damage(who,int(s.active)>0)
	for id in s.moves:
		var move:=T.definition(id)
		if b.unavailable(id).is_empty() and int(move.damage)>power:best=id;power=int(move.damage)
	return best
func strategy(b:B)->void:
	for i in 240:
		if b.finished():break
		var who:=b.actor()
		if who.is_empty():break
		if b.vault_profile=="gilded_poltergeist":
			for target in ["blade","amulet","helm","core"]:
				if b.vault_targets().has(target):b.select_vault_target(target);break
		var spell:=b.next_spell()
		var s:Dictionary=b.members[who]
		var hp:=float(s.hp)/float(s.max_hp)
		var bond_used:=false
		for id in b.bonds:
			if b.can_bond(id):
				b.act("bond:"+id);bond_used=true;break
		if bond_used:continue
		var move:=best_action(b)
		if b.can_activate() and (spell.scope=="none" or (spell.scope=="single" and b.planned_target!=who)):move="activate"
		elif who==CAT and spell.scope=="all" and b.unavailable("binder_command").is_empty():move="binder_command"
		elif spell.scope=="single" and b.can_cover(b.planned_target) and hp>.48 and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<.42:move="cover:"+b.planned_target
		elif spell.scope=="single" and who==b.planned_target and (hp<.48 or spell.id in ["stolen_charm","mimic_grip","armored_strike"]):move="guard"
		elif spell.scope=="all" and hp<.38:move="guard"
		if b.act(move).is_empty():break
# Alternate lineups do not share Threefold Dawn. These deterministic
# tactics avoid overkill, protect low-HP allies, and exploit charge windows.
# Parameters are policy thresholds, never fixture HP/damage/gauge changes.
func vault_nightmare_strategy(b:B)->void:
	var p:Array
	match b.lineup:
		"champ_calysta":p=[true,false,.40,.74,false,.30,.66,.48,.47,1]
		"binder_clover":
			p=[true,true,.60,.43,false,.40,.56,.79,.62,2] if not b.binder_species_key.is_empty() else [true,false,.13,.57,false,.63,.73,.43,.27,2]
		"binder_calysta":
			p=[false,false,.63,.46,true,.68,.31,.89,.59,0] if not b.binder_species_key.is_empty() else [false,true,.40,.70,true,.38,.78,.16,.56,0]
		"binder_vyrden":p=[false,true,.16,.63,false,.74,.73,.43,.06,1] if not b.binder_species_key.is_empty() else [true,false,.556,.497,false,.255,.392,.838,.673,2]
		_:strategy(b);return
	for i in 240:
		if b.finished():break
		var who:=b.actor()
		var spell:=b.next_spell()
		var state:Dictionary=b.members[who]
		var hp:=float(state.hp)/float(state.max_hp)
		var order:Array=["blade","helm","amulet","core"] if p[0] else ["blade","amulet","helm","core"]
		for target in order:
			if b.vault_targets().has(target):b.select_vault_target(target);break
		var ids:=b.bonds.keys()
		if p[1]:ids.reverse()
		var bonded:=false
		for id in ids:
			if not b.can_bond(id):continue
			if spell.scope=="single" and b.planned_target in B.PAIRS[id].members and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<float(p[2]):continue
			var damage:=int(B.PAIRS[id].damage)
			if b.vault_target!="core" and int(b.vault_components[b.vault_target].hp)<damage*float(p[3]):
				var target:=""
				for name in order:
					if name=="core" or not b.vault_targets().has(name):continue
					if target=="" or int(b.vault_components[name].hp)>int(b.vault_components[target].hp):target=name
				if target!="" and int(b.vault_components[target].hp)>=damage*float(p[3]):b.select_vault_target(target)
				elif not b._vault_alive("helm") and b.enemy_hp>damage:b.select_vault_target("core")
			b.act("bond:"+id);bonded=true;break
		if bonded:continue
		var move:=best_action(b)
		if who==CAT and b.lineup=="binder_vyrden" and b.binder_species_key.is_empty() and not b.binder_observed and not b.unavailable("binder_command").is_empty():move="binder_observe"
		if who==CAT and b.unavailable("binder_command").is_empty() and (spell.scope=="all" or (not b._vault_alive("blade") and p[4])):move="binder_command"
		if spell.scope=="single":
			if b.can_cover(b.planned_target) and hp>float(p[5]) and float(b.members[b.planned_target].hp)/float(b.members[b.planned_target].max_hp)<float(p[6]):move="cover:"+b.planned_target
			elif who==b.planned_target and hp<float(p[7]):move="guard"
		elif spell.scope=="all" and hp<float(p[8]):move="guard"
		if b.can_activate() and (spell.scope=="none" or (p[9]==1 and spell.scope=="single" and who!=b.planned_target) or (p[9]==2 and move!="guard" and not move.begins_with("cover:"))):move="activate"
		if b.act(move).is_empty():break

func careless(b:B)->void:
	for i in 240:
		if b.finished():break
		for target in ["blade","amulet","helm","core"]:
			if b.vault_targets().has(target):b.select_vault_target(target);break
		var action:=best_action(b) if b.actor()==CAT else "strike"
		if b.act(action).is_empty():break
func support_checks()->void:
	var d:=fixture(5,false)
	var r:=record_for(d,"gnome_scouts")
	var b:=model(d,r,"binder_clover")
	var baseline:=model(d,r,"binder_clover")
	b.act("binder_observe");baseline.act("guard")
	check(b.exposed and b.last_damage==0 and b.enemy_hp==b.enemy_max,"Vault observation opens one hit without dealing damage")
	b.act("strike");baseline.act("strike")
	check(b.last_damage>baseline.last_damage and not b.exposed,"Observation amplification consumed by actual allied hit")
	b.act("strike");baseline.act("strike")
	# Next round starts with the Binder again. Command may ward the team,
	# but must never inflict personal damage or amplify a Bond.
	b.act("binder_command");baseline.act("guard")
	check(b.binder_commanded and b.ward and b.last_damage==0,"No-companion command grants finite allied empowerment")
	b.act("strike");baseline.act("strike")
	check(b.last_damage==baseline.last_damage+4 and not b.binder_commanded,"Command adds exactly four to next ordinary allied move")
	check(b.members[CAT].gauge==0,"Support never creates personal weapon gauge")
func party_hp(b:B)->int:
	var hp:=0
	for who in b.party:hp+=int(b.members[who].hp)
	return hp
func components()->void:
	var d:=fixture();var r:=record_for(d,"gilded_poltergeist")
	var b:=model(d,r)
	check(b.vault_targets()==["core","helm","blade","amulet"] and b.vault_components.size()==3,"Four distinct targets")
	var ready:=b.ready.duplicate();var hp:=b.enemy_hp
	check(b.select_vault_target("blade") and b.ready==ready and b.enemy_hp==hp,"Target selection costs no turn or damage")
	check(not b.select_vault_target("nonexistent"),"Reject invalid target")
	var blade_hp:=int(b.vault_components.blade.hp)
	b.act("strike")
	check(b.enemy_hp==hp and int(b.vault_components.blade.hp)<blade_hp and b.last_damage>0 and b.last_vault_target=="blade","Strike affects selected Blade, not core")
	var c:=model(d,r)
	c.act("strike")
	check(c.last_enemy_hits.has(T.DRAGON) and c.vault_counter_spent,"Blade counters actual core attacker")
	c.act("strike")
	check(not c.last_enemy_hits.has(T.JACKET),"Blade counter once per round")
	# Deliberate extreme damage models an overkill: no component spill or
	# premature victory regardless of how large a Bond hit would be.
	var extreme:=model(d,r)
	extreme._damage(999999)
	check(extreme.enemy_hp==1 and not extreme.finished(),"Intact relics protect final core HP")
	extreme.select_vault_target("helm")
	var before:=extreme.enemy_hp
	extreme._damage(999999)
	check(extreme.enemy_hp==before and not extreme.vault_targets().has("helm") and extreme.last_vault_component_broke=="helm" and extreme.vault_target=="core","Destroyed Helm stops being targetable; overkill stays isolated")
	extreme.select_vault_target("blade");extreme._damage(999999)
	check(extreme.vault_phase==2 and not extreme._vault_alive("blade"),"Two broken relics trigger phase two")
	extreme.select_vault_target("amulet");extreme._damage(999999)
	check(extreme.vault_phase==3 and extreme.vault_targets()==["core"] and not extreme.finished(),"All relics destroyed open phase three")
	extreme._damage(1)
	check(extreme.success(),"Only exposed core defeat ends encounter")
	var heal:=model(d,r)
	heal._damage(100)
	for i in 30:heal._vault_heal_core()
	check(heal.vault_healing_done<=heal.vault_heal_budget and heal.vault_heal_budget==ceili(float(heal.enemy_max)*.12),"Amulet cannot exceed its finite healing reserve")
	heal.select_vault_target("amulet");heal._damage(999999)
	var spent:=heal.vault_healing_done
	heal._damage(100);heal._vault_heal_core()
	check(heal.vault_healing_done==spent and not heal._vault_alive("amulet"),"Destroyed amulet never heals")
	var binder:=model(d,r,"binder_clover")
	check(binder.binding_chance()==0 and binder.act("binder_tag").is_empty() and binder.binding_attempts==2,"Vault boss cannot be captured")
func mimic_and_gnomes()->void:
	var seen:=fixture();var blind:=fixture()
	var observed:=model(seen,record_for(seen,"mimic_first",true))
	var ambushed:=model(blind,record_for(blind,"mimic_first",false))
	check(float(observed.next_spell().power)<float(ambushed.next_spell().power),"Inspection weakens surprise bite")
	for b in [observed,ambushed]:
		for i in 3:b.act("strike")
	check(int(observed.members[T.DRAGON].hp)>int(ambushed.members[T.DRAGON].hp),"Inspected mimic causes less actual damage")
	var guarded:=model(seen,record_for(fixture(),"mimic_first",true))
	var unguarded:=model(blind,record_for(fixture(),"mimic_first",false))
	for b in [guarded,unguarded]:
		b.round_number=2;b.planned_target=T.DRAGON
	for i in 3:guarded.act("guard");unguarded.act("strike")
	check(not guarded.vault_rooted.has(T.DRAGON) and unguarded.vault_rooted.has(T.DRAGON),"Guard prevents Adhesive Grip")
	check("Rooted" in unguarded.active_statuses(T.DRAGON) and not unguarded.can_cover(unguarded.planned_target),"Rooted actor cannot cover")
	var thief:=model(fixture(),record_for(fixture(),"gnome_scouts"))
	thief.round_number=2;thief.planned_target=T.DRAGON
	for i in 3:thief.act("strike")
	check("Charm stolen" in thief.active_statuses(T.DRAGON) and thief.abilities.gear_suppressed.has(T.DRAGON),"Stolen Charm suppresses equipment locally")
	var warded:=model(fixture(),record_for(fixture(),"gnome_wardens"))
	var open:=model(fixture(),record_for(fixture(),"gnome_wardens"));open.round_number=2
	warded.act("strike");open.act("strike")
	check(warded.last_damage<open.last_damage,"Armored gnome ward changes actual damage")
	var enchanted:=model(fixture(),record_for(fixture(),"gnome_vanguard"))
	var misfire:=model(fixture(),record_for(fixture(),"gnome_vanguard"));misfire.round_number=2
	enchanted.act("strike");misfire.act("strike")
	check(enchanted.last_damage<misfire.last_damage and misfire.next_spell().scope=="none","Enchanted gnome misfire exposes it")
func gear()->void:
	var data:=fixture(8)
	for id in V.ENCOUNTERS:
		if id in V.MIMICS:check(V.inspect_mimic(data,id,true),"Inspect gear fixture mimic")
		check(V.record_victory(data,id),"Clear gear fixture")
	check(V.finish(data),"Unlock actual gear shop")
	var unarmed:=data.duplicate(true)
	check(V.buy(data,"hearth_bead") and V.equip(data,T.DRAGON,"relic","hearth_bead"),"Equip real cover relic")
	check(V.buy(data,"copper_ward") and V.equip(data,T.DRAGON,"ward","copper_ward"),"Equip real ward")
	var replay:=V.encounter(data,"gnome_scouts",true)
	var base:=model(unarmed,replay,"trio","normal",true)
	var equipped:=model(data,replay,"trio","normal",true)
	var snapshot:=JSON.stringify(data)
	check(base.abilities.slots(T.DRAGON)==equipped.abilities.slots(T.DRAGON),"Equipment never replaces innate slots")
	check(equipped.abilities.gear_profiles[T.DRAGON].size()==2,"Both validated accessory rows copied")
	for b in [base,equipped]:
		b.planned_target=T.JACKET
		b.act("cover:"+T.JACKET);b.act("guard");b.act("guard")
	check(int(equipped.members[T.DRAGON].hp)>int(base.members[T.DRAGON].hp),"Actual cover uses ward and heals wearer")
	check(equipped.abilities.spent.has(T.DRAGON+":gear_hearth_bead"),"Cover heal one-time trigger recorded")
	check(JSON.stringify(data)==snapshot,"Practice cannot modify equipped state or save")
func expanded_gear()->void:
	var p:=preload("res://scripts/blades/passive_abilities.gd")
	var who:=T.DRAGON
	# Disable intrinsic differences so each optional equipment effect can be
	# verified exactly at its eligibility boundary.
	var a:=p.new()
	a.configure([who],{},"nightmare")
	a.profiles[who]=[]
	var war:Dictionary={
		"lion_clasp":[p.context(80,100,1,false,false,true),p.context(80,100,1),2],
		"pearl_cord":[p.context(80,100,1,true),p.context(80,100,1),1],
		"oak_leaf_ward":[p.context(75,100,1),p.context(74,100,1),2],
		"moonstone_guard":[p.context(50,100,4),p.context(50,100,3),3]
	}
	for id in war:
		a.equip(who,[V.item(id)])
		check(a.defend(who,20,war[id][0])==20-int(war[id][2]) and a.defend(who,20,war[id][1])==20,"Ward condition "+id)
		check(a.defend(who,1,war[id][0])==1 and a.defend(who,0,war[id][0])==0,"Ward damage floor "+id)
	var attacks:Dictionary={
		"sun_medallion":[p.context(75,100,1),p.context(74,100,1),2],
		"azure_whetstone":[p.context(80,100,1),p.context(80,100,1,true),1],
		"silver_hourglass":[p.context(80,100,4),p.context(80,100,3),3]
	}
	for id in attacks:
		a.equip(who,[V.item(id)])
		check(a.attack(who,20,attacks[id][0])==20+int(attacks[id][2]) and a.attack(who,20,attacks[id][1])==20,"Relic condition "+id)
		var bond:Dictionary=attacks[id][0].duplicate(true);bond.bond=true
		check(a.attack(who,20,bond)==20 and a.attack(who,0,attacks[id][0])==0,"No Bond or zero hit modifier "+id)
	a.equip(who,[V.item("crescent_fang")])
	check(a.bonus_healing(who,10,1)==12 and a.bonus_healing(who,0,1)==0,"Crescent Fang bounded real heal bonus")
	a.suppress_gear(who,1)
	check(a.bonus_healing(who,10,1)==10 and a.bonus_healing(who,10,2)==12,"New gear suppressed by charm thief, resumes thereafter")
func _initialize()->void:call_deferred("run")
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	components();mimic_and_gnomes();gear();expanded_gear();support_checks()
	var count:=0
	for mode in B.MODES:
		for lineup in B.LINEUPS:
			for id in V.ENCOUNTERS:
				# Invitation is at four outings (Lv5). The boss is further
				# into the endgame, but no level or required party member gate.
				var d:=fixture(5, true)
				var r:=record_for(d,id,true)
				var b:=model(d,r,lineup,mode)
				if id=="gilded_poltergeist" and mode=="nightmare":vault_nightmare_strategy(b)
				else:strategy(b)
				count+=1
				check(b.success(),"Winnable "+mode+" "+lineup+" "+id+" enemy remaining "+str(b.enemy_hp))
				if id=="gilded_poltergeist" and mode in ["normal","nightmare"]:
					print("Vault boss ",mode," ",lineup," rounds ",b.round_number," party HP ",party_hp(b)," core ",b.enemy_hp)
	for mode in B.MODES:
		for lineup in ["binder_clover","binder_calysta","binder_vyrden"]:
			var d:=fixture(7 if mode=="nightmare" and lineup=="binder_vyrden" else 5,false)
			var b:=model(d,record_for(d,"gilded_poltergeist"),lineup,mode)
			if mode=="nightmare":vault_nightmare_strategy(b)
			else:strategy(b)
			count+=1
			check(b.success(),"No companion required "+mode+" "+lineup+" enemy remaining "+str(b.enemy_hp))
			if mode=="nightmare":print("Vault empty Binder ",lineup," Lv",A.level(d,"tremors")," rounds ",b.round_number," party HP ",party_hp(b))
	for lineup in ["trio","champ_calysta","binder_vyrden"]:
		var d:=fixture()
		var b:=model(d,record_for(d,"gilded_poltergeist"),lineup,"nightmare")
		careless(b)
		check(b.finished() and not b.success(),"Nightmare attack-spam loses even targeting relics "+lineup)
		print("Vault careless ",lineup," rounds ",b.round_number," core ",b.enemy_hp)
	print("RELIC VAULT COMBAT: ",count," difficulty/lineup encounter paths, failures ",failures)
	quit(0 if failures==0 else 1)
