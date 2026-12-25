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
	return d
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
		elif spell.scope=="single" and who==b.planned_target and (hp<.48 or spell.id in ["lantern_snare","knight_lunge","train_charge","bell_drag"]):move="guard"
		elif spell.scope=="all" and hp<.38:move="guard"
		if b.act(move).is_empty():break
const Inv:=preload("res://scripts/blades/special_investigations.gd")
const Rules:=preload("res://scripts/blades/vault_combat.gd")
func rec(id:String,prepared:bool)->Dictionary:
	var record:=Inv.record(id.trim_prefix("investigation_"))
	record.merge({"id":id,"vault_profile":id,"inspected":prepared},true)
	return record
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var count:=0
	for id in Rules.INVESTIGATIONS:
		for prepared in [true,false]:
			for mode in B.MODES:
				for lineup in B.LINEUPS:
					var d:=fixture(int(Inv.record(id.trim_prefix("investigation_")).level),true)
					var r:=rec(id,prepared)
					var b:=model(d,r,lineup,mode)
					check(b.binding_chance()==0,"Investigation bosses are not capturable")
					strategy(b)
					count+=1
					check(b.success(),str([id,mode,lineup,prepared,b.enemy_hp,b.round_number]))
	for id in Rules.INVESTIGATIONS:
		for lineup in ["binder_clover","binder_calysta","binder_vyrden"]:
			for prepared in [true,false]:
				var d:=fixture(int(Inv.record(id.trim_prefix("investigation_")).level),false)
				var r:=rec(id,prepared)
				var b:=model(d,r,lineup,"nightmare")
				strategy(b)
				count+=1
				check(b.success(),str(["empty companion",id,lineup,prepared,b.enemy_hp]))
	# Direct mechanisms: guarded knight counter is bounded, stance reduces hit,
	# mirror/Drowned Bell switch only at end-round, lantern root guard prevents it.
	var d:=fixture()
	var knight:=model(d,rec("investigation_forgotten_knight",false))
	var open:=model(d,rec("investigation_forgotten_knight",true))
	open.round_number=3
	knight.act("strike");open.act("strike")
	check(knight.last_damage<open.last_damage and knight.vault_counter_spent,"Oathguard softens and counters")
	knight.act("strike");check(not knight.last_enemy_hits.has(T.JACKET),"Only one counter per round")
	var lantern:=model(d,rec("investigation_lantern_keeper",false))
	var guarded:=model(d,rec("investigation_lantern_keeper",true))
	for i in 3:lantern.act("strike");guarded.act("guard")
	check(lantern.vault_rooted.has(T.DRAGON) and not guarded.vault_rooted.has(T.DRAGON),"Wandering Light roots only unguarded")
	var mirror:=model(d,rec("investigation_mirror_thief",true))
	mirror._damage(ceili(float(mirror.enemy_max)*.51))
	check(mirror.vault_phase==2 and mirror.vault_round_phase==1,"Half HP phase telegraphed only next round")
	var careless_losses:=0
	for id in Rules.INVESTIGATIONS:
		var trial:=model(fixture(int(Inv.record(id.trim_prefix("investigation_")).level),true),rec(id,false),"trio","nightmare")
		for i in 240:
			if trial.finished():break
			if trial.act("strike").is_empty():break
		if not trial.success():careless_losses+=1

	check(careless_losses>=1,"At least one Nightmare boss requires more than repeated strikes")
	print("Nightmare careless losses: ",careless_losses,"/5")
	print("SPECIAL INVESTIGATIONS COMBAT ",count," paths, failures ",failures)
	quit(0 if failures==0 else 1)
func _initialize()->void:call_deferred("run")
