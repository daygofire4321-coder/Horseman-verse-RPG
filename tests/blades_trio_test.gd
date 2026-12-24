extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const P:=preload("res://scripts/blades/weapon_practice.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func enabled(id:String)->bool:
	var button:=game.find_child(id,true,false) as Button
	return button!=null and button.is_visible_in_tree() and not button.disabled
func click(id:String):
	check(enabled(id),"Expected "+id)
	if not enabled(id):return
	var button:=game.find_child(id,true,false) as Button
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Button fits "+id+" "+str(view.size))
	button.pressed.emit();await settle()
func open_game(shape:Vector2i):
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game)
	game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
func advance():
	for i in 60:
		if not enabled("BladesTextNext"):break
		await click("BladesTextNext")
	await click("BladesAdvance")
func current()->Dictionary:return opener.story_pages[opener.page_index]
func all_buttons_fit():
	for button in opener.find_children("*","Button",true,false):
		if button.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Visible control fits "+str(view.size)+" "+str(button.name))
func fixture()->Dictionary:
	var data:=Save.initial()
	data.checkpoint="chapter18_complete"
	data.flags={"grocery_store_resolved":true,"chapter17_complete":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true,"ch12_savings_stolen":true}
	data.street_savings_lost=450
	return data
func battle_fixture(data:Dictionary,difficulty:String="normal")->B:
	var b:=B.new()
	check(b.configure({"enemy":"Trial echo","enemy_sprite":"ch17_mordred","enemy_hp":300,"enemy_attack":10},data,difficulty,true),"Trio configures")
	return b
func strategy(b:B):
	for i in 60:
		if b.finished():break
		if b.can_bond("trio"):b.act("bond:trio");continue
		var used:=false
		for key in ["clover_calysta","clover_vyrden","calysta_vyrden"]:
			if b.can_bond(key):b.act("bond:"+key);used=true;break
		if used:continue
		if b.can_activate():b.act("activate");continue
		var who:=b.actor();var info:Dictionary=b.members[who]
		var best:="";var damage:=0
		for move in info.moves:
			var d:=T.definition(move)
			if b.unavailable(move).is_empty() and int(d.damage)>damage:best=move;damage=int(d.damage)
		b.act(best if damage>17 else "strike")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var data:=fixture()
	var legacy:=data.duplicate(true);legacy.checkpoint="chapter17_complete";legacy.flags.erase("ch18_trio_unlocked");legacy.flags.erase("chapter18_complete")
	check(not T.actor_unlocked(legacy,T.VYRDEN) and not A.available(legacy,"tremors"),"No premature trio before Chapter 18")
	check(Save.write(legacy),"Legacy Chapter 17 save")
	var old_love:=Love.new_save();old_love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":71}}
	check(Love.write_save(old_love),"Love save fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	await open_game(Vector2i(1280,720))
	check(opener._cleared_sections().size()==17,"Legacy 17 clear")
	await click("BladesContinue")
	check(current().id=="ch18_tremor","Continue Chapter 18 directly")
	var visits:=0
	while opener.mode=="story" and visits<95:
		var page:=current();visits+=1
		check(opener._art_texture("story",str(page.art))!=null,"Page art "+str(page.id))
		if page.has("portrait"):check(opener._art_texture("portraits",page.portrait)!=null,"Portrait "+str(page.id))
		if page.id=="ch18_teleport":view.size=Vector2i(360,640);await settle()
		await advance()
		if opener.mode=="story_battle":
			var solo=opener.story_battle
			check(solo.fighter==T.DRAGON and solo.spec.id=="ch18_wampus" and solo.spec.nonlethal_ko,"Canon solo nonlethal encounter")
			var solo_stage=opener.find_child("BladesStoryBattleStage",true,false)
			check(solo_stage!=null and solo_stage.enemy_texture!=null and solo_stage.enemy_texture.resource_path.ends_with("ch18_champ.png"),"Champ actual sprite")
			for i in 20:
				if solo.finished():break
				await click("BladesStoryStrike")
			check(solo.success(),"Solo subdual completes")
			await click("BladesStoryBattleContinue")
	check(visits==67 and Save.read().checkpoint=="chapter18_complete","67 story beats and Chapter 18 completion")
	check(opener._cleared_sections().size()==18 and T.actor_unlocked(Save.read(),T.VYRDEN),"Vyrden unlock; 18 replay chapters")
	check(Save.read().street_savings==0 and Save.read().street_savings_lost==450,"No restored savings")
	check(Save.read().flags.get("ch18_champ_adopted",false),"Canon Champ adopted flag")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesPractice")
	await click("BladesPracticeVyrden")
	for i in 4:await click("BladesGuard")
	if enabled("BladesActivate"):
		await click("BladesActivate")
		check(opener.practice.active_turns==2,"Vyrden practice activation")
		var stage=opener.find_child("BladesPracticeStage",true,false)
		check(stage.pose_texture(-1,1.).resource_path.ends_with("vyrden_blade.png"),"White butterfly sprite in live practice")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Vyrden solo practice no writes")
	await click("BladesPracticeBack")
	await click("BladesPracticeTrio")
	check(opener.trio_battle.members.size()==3,"Trio practice entry")
	var tri_stage=opener.find_child("BladesTrioBattleStage",true,false)
	for who in B.TEAM:check(tri_stage.normal[who]!=null and tri_stage.powered[who]!=null,"Both actual sprites "+who)
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle();all_buttons_fit()
		await click("BladesTrioBonds");all_buttons_fit();await click("BladesTrioBackActions")
		await click("BladesTrioMoves");all_buttons_fit();await click("BladesTrioBackActions")
	var b:=opener.trio_battle as B
	b.bonds.trio=100;opener._render();await settle()
	await click("BladesTrioBonds");await click("BladesTrioBond_trio")
	check(b.trio_used and b.bonds.trio==0 and b.round_number==2,"Live UI consumes all three turns and once-only gauge")
	check(opener.find_child("BladesTrioBondCutin",true,false)!=null,"Trio cut-in appears")
	await create_timer(2.4).timeout
	b.bonds.trio=100
	check(not b.can_bond("trio"),"Cannot repeat trio even with gauge forced full")
	await click("BladesTrioLeave")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Trio practice never writes")
	await click("BladesPracticePickerBack");await click("BladesRoutines")
	check(enabled("BladesExploreTremors") and not enabled("BladesGoodDeeds") and not enabled("BladesCleanStreets"),"Shared new routine replaces obsolete routes")
	var ordinary:=Save.read()
	var seeded:Dictionary=ordinary.get("adventures",{}).duplicate(true)
	seeded.tremor_invasion_seed=1;ordinary["adventures"]=seeded
	while A.invasion_roll(ordinary):seeded.tremor_invasion_seed+=1
	check(Save.write(ordinary),"Deterministic ordinary outing fixture")
	opener.progress=Save.read();opener._render();await settle()
	var event:=A.next_event(Save.read(),"tremors")
	await click("BladesExploreTremors")
	for i in 15:
		if enabled("BladesAdventureFight") or enabled("BladesAdventureChoice0") or enabled("BladesAdventureDiscuss"):break
		await click("BladesAdventureNext")
	if enabled("BladesAdventureDiscuss"):await click("BladesAdventureDiscuss")
	elif enabled("BladesAdventureChoice0"):
		await click("BladesAdventureChoice0")
		if opener.adventure_phase=="approach":
			for i in 15:
				if enabled("BladesAdventureFight"):break
				await click("BladesAdventureNext")
	if enabled("BladesAdventureFight"):
		await click("BladesAdventureFight")
		var live:=opener.trio_battle as B
		check(live!=null,"Shared outing launches actual trio combat")
		strategy(live);opener._render();await settle()
		check(live.success(),"First outing battle win")
		await click("BladesTrioContinue")
	for i in 15:
		if enabled("BladesAdventureCollect"):break
		await click("BladesAdventureNext")
	await click("BladesAdventureCollect")
	check(A.completed(Save.read(),"tremors")==1 and not enabled("BladesExploreTremors"),"One daily event reward")
	for who in B.TEAM:check(A.xp(Save.read(),who)==25,"Equal XP "+who)
	check(Save.read().street_savings==0,"No cash refund")
	await open_game(Vector2i(650,320));await click("BladesRoutines")
	check(not enabled("BladesExploreTremors") and A.xp(Save.read(),"vyrden")==25,"Cold reload preserves XP and day gate")
	await click("BladesNextDay");check(enabled("BladesExploreTremors"),"Next day unlock")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond untouched")
	data=fixture()
	var trials:=0
	for difficulty in B.MODES:
		for row in A.catalog("tremors"):
			check(row.id.begins_with("tremors_"),"Valid deck ID")
			if not row.has("battle"):continue
			var sim:=B.new()
			var prepared:=data.duplicate(true)
			prepared.adventures={"tremors":4*maxi(0,int(row.recommended_level)-4)}
			check(sim.configure(row.battle,prepared,difficulty),"Tremor configure "+row.id)
			strategy(sim);trials+=1
			check(sim.success(),"Winnable "+difficulty+" "+row.id+" HP "+str(sim.enemy_hp))
	check(A.catalog("tremors").size()==30,"30 authored folklore events")
	var ledger:=fixture();ledger.deeds=7;ledger.adventures={"seed":12345,"clover":3,"calysta":7}
	var seen:Dictionary={}
	for day in 15:
		ledger.day=day+1
		var e:=A.next_event(ledger,"tremors")
		check(not seen.has(e.id),"Unique event before deck repeats")
		seen[e.id]=true
		check(A.complete(ledger,"tremors","wrong").is_empty(),"Wrong reward rejected")
		check(not A.complete(ledger,"tremors",e.id).is_empty(),"Legitimate correct reward")
		check(A.complete(ledger,"tremors",e.id).is_empty(),"Same-day duplicate reward rejected")
		check(A.valid_state(ledger),"New ledger remains valid")
	check(ledger.deeds==7 and ledger.adventures.clover==3 and ledger.adventures.calysta==7 and ledger.street_savings==0,"Prior ledgers not overwritten")
	for who in B.TEAM:check(A.xp(ledger,who)==375 and A.level(ledger,who)==7,"Equal level advancement "+who)
	# Make sure wide volleys do not permanently hide Vyrden from targeted guards.
	var rotation:=battle_fixture(data)
	var targets:Dictionary={}
	for i in 15:
		if rotation.finished():break
		if rotation.round_number%3!=0:targets[rotation.planned_target]=true
		rotation.act("guard")
	check(targets.size()==3,"All three can be telegraphed targets")
	# Deliberate successful cover with Clover as target: only this pair gains the bonus.
	var guard:=battle_fixture(data)
	guard.act("guard");check(guard.can_cover(T.DRAGON),"Telegraphed ally guard available")
	guard.act("cover:"+T.DRAGON);guard.act("strike")
	check(guard.bonds.clover_calysta==10 and guard.bonds.trio==19,"Successful cover +10 pair/trio (plus Vyrden attack)")
	check(int(guard.members[T.DRAGON].hp)==int(guard.members[T.DRAGON].max_hp),"Cover intercepted targeted blow")
	# Pair actions each consume both members, have their own gauges, and cannot
	# include a fighter who has already acted or is unconscious.
	for key in ["clover_calysta","clover_vyrden","calysta_vyrden"]:
		var pair:=battle_fixture(data)
		if key=="calysta_vyrden":pair.act("strike")
		pair.bonds[key]=100
		var old_round:=pair.round_number
		check(pair.can_bond(key),"Pair enabled "+key)
		var hp_before:=pair.enemy_hp
		check(not pair.act("bond:"+key).is_empty(),"Pair performed "+key)
		check(pair.bonds[key]==0 and pair.enemy_hp<hp_before and pair.last_members.size()==2,"Pair spends its own gauge and attacks")
		if pair.round_number==old_round:
			for who in B.PAIRS[key].members:check(who not in pair.ready,"Pair member turn consumed")
	var charged:=battle_fixture(data)
	for i in 15:
		if charged.can_bond("trio"):break
		charged.act("strike")
	check(charged.can_bond("trio"),"Trio charges through meaningful attacks")
	charged.members["vyrden"].hp=0
	check(not charged.can_bond("trio"),"KO partner blocks ultimate")
	var solo_practice:=P.new(T.VYRDEN,T.starters(T.VYRDEN),4)
	for i in 3:solo_practice.act("guard")
	check(solo_practice.can_activate(),"Independent Vyrden charge")
	solo_practice.act("activate")
	check(solo_practice.can_use("vyrden_white_swarm"),"Empowered move only when white mode active")
	solo_practice.act("vyrden_white_swarm");solo_practice.act("strike")
	check(not solo_practice.can_use("vyrden_white_swarm"),"Expires on two actions")
	print("BLADES TRIO: ",visits," story beats, ",trials," encounter difficulty combinations, failures ",failures)
	view.free();quit(0 if failures==0 else 1)
