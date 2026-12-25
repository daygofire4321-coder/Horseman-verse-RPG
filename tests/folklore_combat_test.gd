extends SceneTree
const B:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const F:=preload("res://scripts/blades/folklore_cases.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;push_error(label)
func fixture(level:int)->Dictionary:
	var d:=S.initial();d.checkpoint="chapter18_complete";d.flags={"chapter18_complete":true,"ch18_trio_unlocked":true}
	d.adventures={"tremors":maxi(4,4*(level-4)),"seed":7219}
	return d
func record(id:String)->Dictionary:
	var r:=F.record(id);r.merge(F.BOSSES[id],true)
	r.enemy=r.creature;r.enemy_sprite=r.location;r.vault_profile="folklore_"+id;r.lineup="trio"
	return r
func model(d:Dictionary,id:String,mode:="normal")->B:
	var b:=B.new()
	check(b.configure(record(id),d,mode),"Configure "+id+" "+mode)
	return b
func strategy(b:B)->void:
	for i in 240:
		if b.finished():break
		var who:=b.actor()
		if who.is_empty():break
		var sp:=b.next_spell();var s:Dictionary=b.members[who]
		var hp:=float(s.hp)/float(s.max_hp)
		var bonded:=false
		for id in b.bonds:
			if b.can_bond(id):b.act("bond:"+id);bonded=true;break
		if bonded:continue
		var move:="strike";var power:=T.basic_damage(who,int(s.active)>0)
		for id in s.moves:
			var m:=b.move_definition(id)
			if b.unavailable(id).is_empty() and int(m.damage)>power:move=id;power=int(m.damage)
		if b.can_activate() and (sp.scope=="none" or (sp.scope=="single" and b.planned_target!=who)):move="activate"
		elif sp.scope=="single" and who==b.planned_target and (hp<.48 or sp.id in ["fae_charm","fae_drain"]):move="guard"
		elif sp.scope=="all" and hp<.38:move="guard"
		if b.act(move).is_empty():break
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var count:=0
	for id in F.BOSSES:
		for lv in [5,6,7,8]:
			for difficulty in B.MODES:
				var b:=model(fixture(lv),id,difficulty)
				strategy(b);count+=1
				check(b.success(),"Winnable "+str([id,lv,difficulty,b.enemy_hp,b.round_number]))
				check(b.vault_healing_done<=b.vault_heal_budget and b.binding_chance()==0,"Bounded heal / no capture")
	var d:=fixture(6)
	var charm:=model(d,"baobhan_sith");var guard:=model(d,"baobhan_sith");var brooch:=model(d,"baobhan_sith")
	brooch.abilities.equip(T.DRAGON,[V.item("silver_dance_brooch")])
	for i in 3:charm.act("strike");guard.act("guard");brooch.act("strike")
	check(charm.vault_deceived.has(T.DRAGON) and not guard.vault_deceived.has(T.DRAGON) and not brooch.vault_deceived.has(T.DRAGON),"Only unprotected target enchanted")
	check(charm._outgoing(100,[T.DRAGON])==85 and brooch._outgoing(100,[T.DRAGON])==100,"Enchantment effect and brooch")
	check(int(brooch.members[T.DRAGON].hp)<int(brooch.members[T.DRAGON].max_hp),"Brooch doesn't prevent direct damage")
	var drain:=model(d,"baobhan_sith");drain.round_number=2;drain._damage(100);drain._cast_vault()
	check(drain.vault_healing_done>0 and drain.vault_healing_done<=drain.vault_heal_budget,"Drain heals from finite reserve")
	var dam:=model(d,"afanc");var hp:=dam.enemy_hp;dam._damage(100);var cushioned:=hp-dam.enemy_hp
	dam.round_number=3;hp=dam.enemy_hp;dam._damage(100)
	check(cushioned<hp-dam.enemy_hp,"Dam construction cushions, tail sweep exposed")
	print("FOLKLORE COMBAT ",count," configurations, ",failures," failures")
	quit(0 if failures==0 else 1)
func _initialize()->void:run.call_deferred()
