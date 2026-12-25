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
		elif spell.scope=="single" and who==b.planned_target and (hp<.48 or spell.id in ["doppel_feint","doppel_lunge","duel_claw"]):move="guard"
		elif spell.scope=="all" and hp<.38:move="guard"
		if b.act(move).is_empty():break
const DOPPEL:="investigation_doppelganger"
const DUEL:="investigation_clover_duel"
func rec(id:String,prepared:=true)->Dictionary:
	return {"id":id,"vault_profile":id,"enemy_sprite":id,"enemy":"Clover (sparring)" if id==DUEL else "Doppelgänger","enemy_hp":80 if id==DUEL else 155,"enemy_attack":8 if id==DUEL else 12,"inspected":prepared}
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var count:=0
	for level in [5,6,7,8]:
		for id in [DUEL,DOPPEL]:
			for prepared in [true,false]:
				for mode in B.MODES:
					var d:=fixture(level,true)
					var b:=model(d,rec(id,prepared),"binder_clover",mode)
					check(b.party==[T.JACKET,T.VYRDEN] if id==DUEL else b.party==B.TEAM,"Narrative party fixed")
					check(not B.allowed_lineup(d,"clover_duel") and not B.allowed_lineup(d,"investigation_clover_duel"),"Duo is not a saved selectable lineup")
					check(b.binding_chance()==0 and not b.members.has(CAT),"No binding")
					strategy(b);count+=1
					check(b.success(),str([level,id,prepared,mode,b.enemy_hp,b.round_number]))
	var d:=fixture(6,true)
	var unguarded:=model(d,rec(DOPPEL,false))
	var guarded:=model(d,rec(DOPPEL,false))
	var mirror:=model(d,rec(DOPPEL,false))
	mirror.abilities.equip(T.DRAGON,[V.item("doppelgangers_mirror")])
	for i in 3:
		unguarded.act("strike");guarded.act("guard");mirror.act("strike")
	check(unguarded.vault_deceived.has(T.DRAGON) and not guarded.vault_deceived.has(T.DRAGON),"Only unbraced marked player deceived")
	check(not mirror.vault_deceived.has(T.DRAGON),"Mirror prevents effect")
	check(unguarded._outgoing(100,[T.DRAGON])==85,"Deception reduces next round outgoing by 15%")
	check(guarded._outgoing(100,[T.DRAGON])==100,"Brace prevents debuff")
	check(int(mirror.members[T.DRAGON].hp)<int(mirror.members[T.DRAGON].max_hp),"Mirror doesn't prevent direct damage")
	var first:=model(d,rec(DOPPEL,false));first.round_number=2
	var hp:=first.enemy_hp
	first._damage(100);var guarded_hit:=hp-first.enemy_hp
	hp=first.enemy_hp;first._damage(100)
	check(guarded_hit<hp-first.enemy_hp,"Stolen stance first hit only")
	var second:=model(d,rec(DOPPEL,true));second._damage(ceili(second.enemy_max*.51))
	check(second.vault_phase==2 and second.vault_round_phase==1 and second.next_spell().id=="doppel_feint","Phase changes only at round boundary")
	second.vault_round_phase=2
	check(second.next_spell().id=="doppel_lunge","Unmasked fury active")
	var duel:=model(d,rec(DUEL,false));check(duel.bonds.keys()==["calysta_vyrden"],"Only real pair in duo")
	check(duel.configure(rec(DUEL,true),d,"normal") and duel.party==[T.JACKET,T.VYRDEN] and duel.round_number==1,"Retry resets state")
	print("CLOVER MYSTERY COMBAT ",count," paths, failures ",failures)
	quit(0 if failures==0 else 1)
func _initialize()->void:call_deferred("run")
