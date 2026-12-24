extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const S:=preload("res://scripts/blades/trio_stage.gd")
const CAT:=T.CHAMP
const BOND:="clover_champ"
var game:Control
var view:SubViewport
var opener:Control
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id)
	check(b!=null and not b.disabled,"Button "+id)
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func all_fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Control fits "+str(view.size)+" "+str(b.name)+" "+str(b.get_global_rect()))
func fixture()->Dictionary:
	var data:=Save.initial()
	data.checkpoint="chapter18_complete"
	data.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true}
	return data
func battle(data:Dictionary,lineup:String="champ_calysta",difficulty:String="normal")->B:
	var b:=B.new()
	check(b.configure({"enemy":"Echo","enemy_sprite":"ch06_shadow_swordsman","enemy_hp":280,"enemy_attack":9,"lineup":lineup},data,difficulty,true),"Configures "+lineup)
	return b
# On Nightmare, the stronger passive-equipped creatures reward spending
# turns on attacks and protecting each other instead of activating as soon
# as a gauge fills. Every action below uses the normal public battle API.
func nightmare_strategy(b:B):
	for i in 110:
		if b.finished():break
		var acted:=false
		for id in b.bonds:
			if b.can_bond(id):b.act("bond:"+id);acted=true;break
		if acted:continue
		var who:=b.actor()
		var state:Dictionary=b.members[who]
		var hp_ratio:=float(state.hp)/float(state.max_hp)
		var target:=b.planned_target
		var best:="strike"
		var power:=T.basic_damage(who,int(state.active)>0)
		for id in state.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:best=id;power=int(d.damage)
		if b.wide_round():
			if hp_ratio<.7652:best="guard"
		elif b.can_cover(target) and hp_ratio>.3855 and float(b.members[target].hp)/float(b.members[target].max_hp)<.7619:
			best="cover:"+target
		elif who==target and hp_ratio<.2029:best="guard"
		if best=="guard" and who==CAT and b.unavailable("champ_fade").is_empty():best="champ_fade"
		b.act(best)
func strategy(b:B):
	if b.abilities.difficulty=="nightmare":
		nightmare_strategy(b)
		return
	for i in 110:
		if b.finished():break
		var acted:=false
		for id in b.bonds:
			if b.can_bond(id):b.act("bond:"+id);acted=true;break
		if acted:continue
		if b.can_activate():b.act("activate");continue
		var who:=b.actor()
		var state:Dictionary=b.members[who]
		var best:="strike"
		var power:=T.basic_damage(who,int(state.active)>0)
		for id in state.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:
				best=id;power=int(d.damage)
		if b.planned_target==who and b.round_number%3!=0 and int(state.hp)<int(state.max_hp)*.35:
			best="guard"
		b.act(best)
# Tarasque shell telegraph demands different tactics from ordinary outings.
func invasion_strategy(b:B):
	for i in 150:
		if b.finished():break
		var entry_nightmare:=b.enemy_attack>=37 and int(b.members[T.DRAGON].level)==4
		var hold_for_exposed:=entry_nightmare and b.lineup=="champ_vyrden"
		if b.round_number%3!=2 and (not hold_for_exposed or b.round_number%3==0):
			var used:=false
			for id in b.bonds:
				if b.can_bond(id):b.act("bond:"+id);used=true;break
			if used:continue
		if b.can_activate() and b.round_number%3!=0:b.act("activate");continue
		var who:=b.actor()
		var info:Dictionary=b.members[who]
		var best:="strike"
		var power:=T.basic_damage(who,int(info.active)>0)
		for id in info.moves:
			var d:=T.definition(id)
			if b.unavailable(id).is_empty() and int(d.damage)>power:best=id;power=int(d.damage)
		var champ_cover:=entry_nightmare and b.lineup=="champ_calysta"
		if b.can_cover(b.planned_target) and ((champ_cover and who==CAT and float(info.hp)/float(info.max_hp)>.55) or (not champ_cover and b.round_number%3==2)):
			b.act("cover:"+b.planned_target);continue
		if b.round_number%3==2:
			if who==b.planned_target:
				b.act("champ_fade" if who==CAT and b.unavailable("champ_fade").is_empty() else "guard");continue
		b.act(best)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var old:=Save.initial()
	old.checkpoint="chapter17_complete"
	old.tremor_lineup="champ_calysta"
	check(not T.actor_unlocked(old,CAT) and T.known(old,CAT).is_empty() and not T.can_train(old,CAT),"Cannot recruit or train Champ early")
	check(B.selected_lineup(old)=="trio" and not B.allowed_lineup(old,"champ_calysta"),"Early and malformed lineup falls back")
	var reject:=B.new()
	check(not reject.configure({"enemy":"Echo","enemy_hp":80,"enemy_attack":5,"lineup":"champ_calysta"},old),"Cannot force early companion")
	var data:=fixture()
	check(T.actor_unlocked(data,CAT) and T.known(data,CAT)==["champ_pounce","champ_fade"],"Adoption unlocks starter kit")
	check(B.selected_lineup(data)=="trio","Legacy saves default to the canonical trio")
	check(A.level(data,CAT)==4,"Champ enters at shared Lv4")
	var progress:=data.duplicate(true)
	check(not T.train(progress,CAT).is_empty() and T.train(progress,CAT)=="" and progress.training[CAT].points==1,"Only one training session/day")
	progress.day+=1
	check(not T.train(progress,CAT).is_empty() and T.known(progress,CAT).has("champ_ambush"),"Two sessions unlock Six-Paw Ambush")
	check(T.valid_training(progress),"Training ledger valid")
	progress.adventures={"tremors":8,"tremor_cursor":8}
	check(A.xp(progress,CAT)==200 and A.level(progress,CAT)==6,"Shared outing XP without a duplicate ledger")
	for lineup in ["champ_calysta","champ_vyrden"]:
		var b:=battle(data,lineup)
		check(b.party.size()==3 and b.members.size()==3 and b.alive(CAT),"Three living combat slots with Champ")
		check(b.bonds.size()==2 and b.bonds.has(BOND) and not b.bonds.has("trio"),"Only present pairs have gauges")
		check(not b.can_bond("trio"),"No trio ultimate with substitute")
		b.act("guard")
		while b.actor()!=CAT:b.act("guard")
		check(not b.can_activate() and b.act("activate")=="" and b.members[CAT].gauge==0,"Champ has no Blade Mode")
		check(b.can_cover(T.DRAGON),"Champ can guard Clover")
		b.act("cover:"+T.DRAGON)
		if not b.ready.is_empty():
			while b.round_number==1 and not b.finished():b.act("guard")
		check(b.bonds[BOND]==10 and b.members[T.DRAGON].hp==b.members[T.DRAGON].max_hp,"Successful cover charges companion bond 10%")
		var pair:=battle(data,lineup)
		for i in 12:
			if pair.can_bond(BOND):break
			pair.act("strike")
		check(pair.can_bond(BOND),"Normal meaningful attacks charge bond naturally")
		var before:=pair.enemy_hp
		var round_before:=pair.round_number
		check(not pair.act("bond:"+BOND).is_empty() and pair.bonds[BOND]==0 and pair.last_members==[T.DRAGON,CAT],"Bond uses both turns and own gauge")
		check(pair.enemy_hp<before and pair.exposed,"Six Paws marks the target")
		if pair.round_number==round_before:
			check(T.DRAGON not in pair.ready and CAT not in pair.ready,"Both partners spent actions")
		var attacker:=pair.actor()
		var expected:=roundi(float(T.basic_damage(attacker,int(pair.members[attacker].active)>0)+int(pair.members[attacker].level)-1)*1.15)
		pair.act("strike")
		check(pair.last_damage==expected and not pair.exposed,"Next attack gets one 15% vulnerability bonus")
		check(not pair.can_bond(BOND),"No immediate reuse")
		var ko:=battle(data,lineup)
		ko.bonds[BOND]=100;ko.members[CAT].hp=0
		check(not ko.can_bond(BOND),"Unconscious companion cannot use Bond")
	var trials:=0
	for lineup in ["champ_calysta","champ_vyrden"]:
		for difficulty in B.MODES:
			for event in A.catalog("tremors"):
				if not event.has("battle"):continue
				var prepared:=data.duplicate(true)
				prepared.adventures={"tremors":4*maxi(0,int(event.recommended_level)-4)}
				var spec:Dictionary=event.battle.duplicate(true)
				spec.lineup=lineup
				var b:=B.new()
				check(b.configure(spec,prepared,difficulty),"Configure alternate encounter")
				strategy(b);trials+=1
				check(b.success(),"Winnable "+lineup+" "+difficulty+" "+event.id+" remaining "+str(b.enemy_hp))
	# Rare boss remains winnable with either alternate team, even at entry level.
	for lineup in ["champ_calysta","champ_vyrden"]:
		for difficulty in B.MODES:
			for lv in [4,8]:
				var prepared:=data.duplicate(true)
				prepared.adventures={"tremors":4*(lv-4)}
				var inv:=B.new()
				check(inv.configure({"enemy":"Tarasque","enemy_sprite":"tremor_tarasque","enemy_hp":220,"enemy_attack":16,"invasion":true,"lineup":lineup},prepared,difficulty),"Alternate invasion configures")
				invasion_strategy(inv);trials+=1
				check(inv.success(),"Invasion winnable "+lineup+" "+difficulty+" Lv"+str(lv))
	var love:=Love.new_save()
	love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(Love.write_save(love),"Love fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	check(Save.write(data),"Save old campaign")
	view=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	await click("BladesRoutines")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await settle();all_fit()
		await click("BladesTremorParty");all_fit()
		check(opener.find_child("BladesChampPortrait",true,false)!=null and opener._art_texture("portraits","champ_happy")!=null,"Portrait at party picker")
		await click("BladesPartyBack")
		await click("BladesTraining");all_fit()
		if opener.training_actor!=CAT:await click("BladesTrainChamp")
		check(opener.training_actor==CAT and button("BladesTrainChamp")!=null,"Champ training selectable")
		all_fit()
		await click("BladesTrainingBack")
	await click("BladesTremorParty")
	await click("BladesLineup_champ_vyrden")
	check(Save.read().tremor_lineup=="champ_vyrden","Save lineup selection")
	var stored:=Save.read()
	var selected:=B.new()
	check(selected.configure({"enemy":"Test","enemy_hp":60,"enemy_attack":7},stored) and selected.lineup=="champ_vyrden","Real Tremor uses selected party")
	await click("BladesRoutineBack");await click("BladesPractice");all_fit()
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesPracticeChamp")
	var live:=opener.trio_battle as B
	var stage:=opener.find_child("BladesTrioBattleStage",true,false)
	check(live.lineup=="champ_calysta" and stage.normal[CAT].resource_path.ends_with("champ.png") and stage.atlases[CAT].get_size()==Vector2(1024,256),"Champ battle sprite and action atlas installed")
	check(stage.powered[CAT]==stage.normal[CAT],"No powered costume required")
	for shape in [Vector2i(360,640),Vector2i(650,320),Vector2i(1280,720)]:
		view.size=shape;await settle();all_fit()
		await click("BladesTrioBonds");all_fit()
		check(button("BladesTrioBond_clover_champ")!=null and button("BladesTrioBond_trio")==null,"Only actual party bonds displayed")
		await click("BladesTrioBackActions")
	# Drive the real combat controls through Champ's turn at phone landscape.
	view.size=Vector2i(650,320);await settle()
	await click("BladesTrioStrike");await click("BladesTrioStrike")
	check(live.actor()==CAT and button("BladesTrioActivate")==null,"Champ turn has no weapon activation button")
	await click("BladesTrioMoves");all_fit()
	await click("BladesTrioMove_champ_pounce");all_fit()
	check(live.last_actor==CAT and live.last_action=="champ_pounce" and live.members[CAT].cooldowns.champ_pounce==2,"Champ pounce works through real UI")
	var cat_stage=opener.find_child("BladesTrioBattleStage",true,false)
	check(cat_stage.combat_cue=="champ_pounce" and cat_stage.participants==[CAT],"Companion gets own animation cue")
	view.size=Vector2i(1280,720);await settle()
	live.bonds[BOND]=100;opener._render();await settle()
	await click("BladesTrioBonds");await click("BladesTrioBond_clover_champ")
	check(opener.find_child("BladesTrioBondCutin",true,false)!=null and S.CHAMP_BOND_FX!=null and live.exposed,"Bond cut-in, generated FX and vulnerability")
	await create_timer(3.2).timeout
	await click("BladesTrioLeave")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Practice doesn't write save")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond untouched")
	for emotion in ["neutral","happy","alert","grumpy"]:check(opener._art_texture("portraits","champ_"+emotion)!=null,"Portrait "+emotion)
	view.free();await settle(8)
	print("BLADES CHAMP: ",trials," alternate difficulty encounters, training, shared XP, guard, bond, save and UI. Failures: ",failures)
	quit(int(failures>0))
