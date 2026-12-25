extends SceneTree
const V:=preload("res://scripts/blades/relic_vault.gd")
const Inv:=preload("res://scripts/blades/special_investigations.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const S:=preload("res://scripts/blades/blades_save.gd")
const P:=preload("res://scripts/blades/passive_abilities.gd")
var failures:=0

func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	run()

func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)

func run()->void:
	var d:=S.initial()
	d.checkpoint="chapter18_complete";d.flags={"ch18_trio_unlocked":true}
	d.adventures={"seed":12,"tremors":3,"tremor_cursor":3};d.day=8
	check(V.valid_state(d) and not V.gear_available(d) and V.owned_items(d).is_empty(),"No rewards on legacy save")
	var id:String=Inv.IDS[0]
	var reward:String=Inv.record(id).reward_id
	var info:=V.item(reward)
	check(info.reward_only and info.price==0,"Case reward descriptor")
	var prior:=d.duplicate(true)
	check(not V.equip(d,T.DRAGON,info.slot,reward) and not V.buy(d,reward) and d==prior,"Uncompleted reward inaccessible")
	check(Inv.accept(d,id),"Accept first case")
	for i in range(3):check(Inv.examine(d,id,i),"Case clue")
	check(Inv.choose(d,id,0) and Inv.record_victory(d,id),"Complete encounter")
	check(reward not in V.owned_items(d),"Reward not granted before resolution")
	check(Inv.finish(d,id) and not Inv.finish(d,id),"One-time case reward")
	check(V.owned_items(d)==[reward] and V.gear_available(d) and not V.shop_unlocked(d) and V.balance(d)==0,"Reward available separate from unvisited vault")
	check(V.equip(d,T.DRAGON,info.slot,reward) and V.valid_state(d) and V.state(d).owned.is_empty(),"Equip before merchant invitation")
	check(S.write(d) and V.equipped(S.read(),T.DRAGON)[0].id==reward,"Early equip survives save/reload")
	check(V.equip(d,T.JACKET,info.slot,reward) and V.equipped(d,T.DRAGON).is_empty() and V.equipped(d,T.JACKET)[0].id==reward,"Unique reward moves between party members")
	var bad:=d.duplicate(true);bad[V.KEY].equipped[T.DRAGON]={info.slot:reward}
	check(not V.valid_state(bad),"Duplicate assignment rejected")
	bad=d.duplicate(true);bad[V.KEY].owned.append(reward)
	check(not V.valid_state(bad),"Reward cannot appear in merchant purchase ledger")
	bad=d.duplicate(true);bad.erase(Inv.KEY)
	check(not V.valid_state(bad) and not V.gear_available(bad),"Unearned reward assignment rejected")
	bad=d.duplicate(true);bad[V.KEY].equipped[T.DRAGON]={"ward":"silvered_reflection"}
	check(not V.valid_state(bad),"Different unearned quest reward rejected")
	bad=d.duplicate(true);bad[V.KEY].equipped[T.DRAGON]={"ward":"copper_ward"}
	check(not V.valid_state(bad),"Merchant gear unavailable before merchant completion")
	check(not V.accept(d),"Invitation still requires fourth Tremor")
	d.adventures.tremors=7;d.adventures.tremor_cursor=7
	check(V.accept(d) and V.equipped(d,T.JACKET)[0].id==reward and V.valid_state(d),"Invitation preserves early rewards")
	check(V.visit(d),"Visit")
	for key in V.CLUES:check(V.examine(d,key),"Merchant clue")
	for encounter in V.ENCOUNTERS:
		if encounter in V.MIMICS:check(V.inspect_mimic(d,encounter,true),"Inspect mimic")
		check(V.record_victory(d,encounter),"Merchant encounter")
	check(V.finish(d) and V.shop_items(d).size()==20,"Stock remains exactly 20")
	prior=d.duplicate(true)
	check(not V.buy(d,reward) and d==prior,"Reward cannot be purchased even after vault opens")
	check(V.buy(d,"copper_ward") and V.owned_items(d).size()==2,"Regular stock and quest gear coexist")
	for other in Inv.IDS.slice(1):
		check(Inv.accept(d,other),"Accept case "+other)
		for clue in range(3):check(Inv.examine(d,other,clue),"Collect clue")
		check(Inv.choose(d,other,1) and Inv.record_victory(d,other) and Inv.finish(d,other),"Finish risky route "+other)
	check(V.owned_items(d).size()==6 and V.state(d).owned==["copper_ward"],"All five unique earned rewards plus purchased ward")
	for row in V.SPECIAL_ITEMS:
		if row[0] not in V.owned_items(d):continue # separate Clover mystery tested independently
		var item:=V.item(row[0])
		check(not V.buy(d,row[0]) and V.equip(d,T.VYRDEN,item.slot,row[0]),"Equip but never buy "+row[0])
		var passive:=P.new()
		passive.configure([T.VYRDEN],{});passive.equip(T.VYRDEN,[item])
		check(passive.gear_profiles[T.VYRDEN].size()==1,"Effect recognized "+row[0])
		passive.profiles[T.VYRDEN]=[] # isolate the chosen accessory from innate traits
		var ctx:=P.context(50,100,1,false,false,false)
		match str(item.effect):
			"atk_first":
				check(passive.attack(T.VYRDEN,20,ctx)==23 and passive.attack(T.VYRDEN,20,ctx)==20,"Ticket fires once")
			"def_cover":
				check(passive.defend(T.VYRDEN,20,ctx)==20,"Crest does not soften uncovered damage")
				ctx.covering=true
				check(passive.defend(T.VYRDEN,20,ctx)==18,"Crest reduces intercepted strike")
			"def_heavy":
				check(passive.defend(T.VYRDEN,29,ctx)==29 and passive.defend(T.VYRDEN,30,ctx)==27,"Reflection heavy threshold")
			"guard_heal":
				check(passive.cover_healing(T.VYRDEN,50,100,1)==55 and passive.cover_healing(T.VYRDEN,55,100,2)==55,"Lantern heals once")
			"atk_period":
				check(passive.attack(T.VYRDEN,20,ctx)==20,"Bell quiet outside third round")
				ctx.turn=3
				check(passive.attack(T.VYRDEN,20,ctx)==23,"Bell third round bonus")
		check(V.valid_state(d),"Legal state after replacing gear")
	check(S.write(d) and V.owned_items(S.read())==V.owned_items(d),"All reward ownership and equipped slots persist")
	print("INVESTIGATION REWARDS: 5 earned accessories, early equipment, transfer, save, 20 merchant stock; failures ",failures)
	quit(0 if failures==0 else 1)
