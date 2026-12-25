extends SceneTree
const V:=preload("res://scripts/blades/relic_vault.gd")
const C:=preload("res://scripts/blades/clover_mystery.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const P:=preload("res://scripts/blades/passive_abilities.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const REWARD:="doppelgangers_mirror"
var failures:=0

func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	run()

func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)

func runtime_test()->void:
	var p:=P.new()
	p.configure([T.DRAGON,T.JACKET],{"vault_profile":"investigation_doppelganger"})
	var info:=V.item(REWARD)
	check(info.reward_only and info.slot=="ward" and info.effect=="resist_deception","Unique ward descriptor")
	check(not p.resist_deception(T.DRAGON),"Unworn mirror cannot prevent deception")
	p.equip(T.DRAGON,[info])
	p.profiles[T.DRAGON]=[] # isolate the reward from innate damage reduction
	check(p.defend(T.DRAGON,27,P.context(100,100,1))==27,"No direct damage immunity")
	check(p.resist_deception(T.DRAGON,2) and not p.resist_deception(T.DRAGON,3),"True Reflection protects once per battle")
	check(not p.resist_deception(T.JACKET,3),"Other party member unprotected")
	p.equip(T.DRAGON,[info])
	check(not p.resist_deception(T.DRAGON,3),"Re-equipping mid-combat cannot refill True Reflection")
	p.configure([T.DRAGON,T.JACKET],{"vault_profile":"investigation_doppelganger"})
	check(not p.resist_deception(T.DRAGON,1),"Configure clears equipment")
	p.equip(T.DRAGON,[info])
	p.suppress_gear(T.DRAGON,2)
	check(not p.resist_deception(T.DRAGON,2) and p.resist_deception(T.DRAGON,3),"Suppression does not consume effect")
	p.configure([T.DRAGON],{"vault_profile":"investigation_clover_duel"})
	p.equip(T.DRAGON,[info])
	check(p.resist_deception(T.DRAGON,1),"New battle resets True Reflection")
	var fake:=info.duplicate();fake.id="fake_mirror"
	p.configure([T.DRAGON],{});p.equip(T.DRAGON,[fake])
	check(not p.resist_deception(T.DRAGON),"Unsupported gear cannot grant mirror effect")
	check(P.enemy_slots({"vault_profile":"investigation_doppelganger"}).size()==2 and P.enemy_slots({"vault_profile":"investigation_clover_duel"}).size()==2,"Both boss profiles populated")

func run()->void:
	runtime_test()
	var d:=S.initial()
	d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true}
	d.adventures={"seed":12,"tremors":20,"tremor_cursor":20};d.day=24
	check(REWARD not in V.owned_items(d) and not V.equip(d,T.DRAGON,"ward",REWARD) and not V.buy(d,REWARD),"Uncompleted case reward unavailable")
	check(C.accept(d) and C.confront(d),"Accept and confront")
	check(C.accuse(d,1-int(C.state(d).real_side)) and C.is_correct(d),"Correct accusation")
	check(C.record_victory(d) and REWARD not in V.owned_items(d),"Win alone does not pay reward")
	check(C.finish(d) and not C.finish(d),"Resolution grants reward once")
	check(V.owned_items(d)==[REWARD] and not V.shop_unlocked(d) and V.gear_available(d),"Mirror owned before merchant")
	check(V.equip(d,T.DRAGON,"ward",REWARD) and V.valid_state(d),"Mirror equip")
	check(S.write(d) and V.equipped(S.read(),T.DRAGON).size()==1,"Save and reload early mirror")
	check(V.equip(d,T.JACKET,"ward",REWARD) and V.equipped(d,T.DRAGON).is_empty(),"Unique mirror transfers")
	var b:=d.duplicate(true)
	b[V.KEY].equipped[T.DRAGON]={"ward":REWARD}
	check(not V.valid_state(b),"Duplicate mirror invalid")
	b=d.duplicate(true);b.erase(C.KEY)
	check(not V.valid_state(b),"Mirror not earned invalid")
	check(V.accept(d) and V.equipped(d,T.JACKET).size()==1 and V.valid_state(d),"Merchant acceptance preserves mirror")
	check(V.state(d).owned.is_empty() and not V.buy(d,REWARD),"Not stock or wallet purchase")
	var bad:=d.duplicate(true);bad[C.KEY].completed="true"
	check(not C.valid_state(bad) and not V.valid_state(bad) and REWARD not in V.owned_items(bad),"Malformed case cannot grant mirror")
	print("CLOVER MYSTERY REWARD: True Reflection, equip, triggering; failures ",failures)
	quit(0 if failures==0 else 1)
