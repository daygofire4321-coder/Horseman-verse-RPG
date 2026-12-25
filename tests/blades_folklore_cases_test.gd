extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const F:=preload("res://scripts/blades/folklore_cases.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const N:=preload("res://scripts/blades/folklore_nurikabe.gd")
const D:=preload("res://scripts/blades/folklore_baobhan_sith.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
var view:SubViewport
var game:Control
var opener:Control
var fails:=0
var layouts:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,why:String)->void:
	if not ok:fails+=1;push_error(why)
func frames(n:=3)->void:
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func available(id:String)->bool:
	var b:=button(id);return b!=null and not b.disabled
func click(id:String)->void:
	check(available(id),"Available "+id+" in "+str(opener.mode))
	if available(id):button(id).pressed.emit();await frames()
func open_game(shape:Vector2i)->void:
	if is_instance_valid(view):view.free();await frames()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await frames(6)
	opener=game.find_child("BladesOpening",true,false)
	game.save_data.settings.difficulty="story";await frames()
func layout(where:String)->void:
	layouts+=1
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	check(opener.find_children("*","ScrollContainer",true,false).is_empty(),"No scroll "+where)
	for item in opener.find_children("*","Control",true,false):
		if item.is_visible_in_tree() and (item is Button or item is Label or item.name=="NurikabeMazeMap"):
			check(bounds.encloses(item.get_global_rect()),"Layout "+where+" "+str(item.name)+" "+str(item.get_global_rect())+" / "+str(view.size))
func dialogue()->void:
	for i in 20:
		if opener.mode!="folklore_dialogue":break
		layout("dialogue")
		await click("BladesFolkloreNext")
func open_board()->void:
	await click("BladesRoutines");await click("BladesInvestigations");layout("existing board")
	await click("BladesFolkloreBoard");layout("folklore board")
func open_case(id:String)->void:
	await click("BladesFolklore_"+id);layout("case "+id)
func accept_case()->void:
	await click("BladesFolkloreAccept");await dialogue();layout("puzzle")
func claim()->void:
	await click("BladesFolkloreClaim");await dialogue();layout("reward")
func dance(route:String)->void:
	await click("DanceStartUntimed")
	for i in D.TOTAL:
		layout("dance beat "+str(i))
		await click("DanceArrow"+str(D.PATTERN[i]))
	await click("DancePeace" if route=="peace" else "DanceFight")
func afanc(route:String)->void:
	for i in 3:
		await click("BladesAfancClue_"+str(i));layout("flood clues")
	if route=="peace":
		for key in ["Inlet","Town","Lake"]:
			await click("BladesAfanc"+key);layout("sluice")
	await click("BladesAfancPeace" if route=="peace" else "BladesAfancFight")
func combat()->bool:
	for i in 180:
		if opener.mode!="trio_battle" or opener.trio_battle==null:break
		var b:Trio=opener.trio_battle
		if b.finished():return b.success()
		var who:=b.actor()
		if b.can_activate():await click("BladesTrioActivate");continue
		var best:="";var power:=T.basic_damage(who,int(b.members[who].active)>0)
		for id in b.members[who].moves:
			var move:=b.move_definition(id)
			if b.unavailable(id).is_empty() and int(move.damage)>power:best=id;power=int(move.damage)
		if float(b.members[who].hp)/float(b.members[who].max_hp)<.30 and b.planned_target==who and not b.wide_round():
			await click("BladesTrioGuard")
		elif not best.is_empty():
			await click("BladesTrioMoves");await click("BladesTrioMove_"+best)
		else:await click("BladesTrioStrike")
	return false
func fixture(n:int)->Dictionary:
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true}
	d.day=20;d.street_savings=0;d.street_savings_lost=245;d.adventures={"seed":12345,"tremors":n,"tremor_cursor":n,"tremor_invasion_seed":1}
	return d
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var d:=fixture(1)
	check(Save.write(d),"Legacy fixture")
	await open_game(Vector2i(818,320));await open_board()
	for id in F.IDS:check(not available("BladesFolklore_"+id),"Gate "+id)
	d=fixture(12);check(Save.write(d),"Trio save")
	d=Save.read() # Compare JSON-normalized numeric types.
	await open_game(Vector2i(818,320));await open_board();await open_case("nurikabe");await accept_case()
	check(J.entries(Save.read(),A.order(Save.read(),"tremors")).has("folklore_nurikabe"),"Journal unlocked upon encounter")
	await click("Nurikabe_east");await click("Nurikabe_north")
	var maze_state:=F.state(Save.read(),"nurikabe")
	check(int(maze_state.puzzle.bumps)==1 and maze_state.puzzle.walls.size()==1,"Bump discovers invisible wall")
	await open_game(Vector2i(390,700));await open_board();await open_case("nurikabe")
	check(F.state(Save.read(),"nurikabe")==maze_state,"Maze survives reload")
	await click("NurikabeHint")
	for i in 32:
		var st:=F.state(Save.read(),"nurikabe")
		if st.puzzle.route!="":break
		layout("maze")
		var dir:=N.next_hint(int(st.puzzle.position))
		check(not dir.is_empty(),"Hint finds route")
		await click("Nurikabe_"+dir)
	await claim()
	check(V.owned_items(Save.read())==["wayfarers_compass"],"Only one reward")
	await click("BladesFolkloreCaseBack");await open_case("baobhan_sith");await accept_case()
	await dance("fight")
	await click("BladesFolkloreFight");layout("fairy boss")
	check(opener.mode=="trio_battle" and opener.trio_battle.spec.folklore_id=="baobhan_sith","Actual fairy fight")
	await click("BladesTrioLeave")
	check(F.state(Save.read(),"baobhan_sith").puzzle.route=="fight","Retreat preserves optional boss")
	await click("BladesFolkloreFight")
	var won:=await combat();check(won,"Fairy fight clears")
	if not won:quit(1);return
	await click("BladesTrioContinue");await claim()
	await click("BladesFolkloreCaseBack")
	await open_case("afanc");await accept_case();await afanc("peace");await claim()
	var final:=Save.read()
	check(final.day==d.day and final.adventures==d.adventures and final.street_savings_lost==d.street_savings_lost and final.flags==d.flags,"No day, outing, story or savings mutation")
	check(V.owned_items(final)==["wayfarers_compass","silver_dance_brooch","afanc_riverstone"],"Three one-time relics")
	for id in F.IDS:
		check(F.state(final,id).completed and final.field_journal["folklore_"+id].outcome=="completed","Journal completion "+id)
		check(int(final.field_journal["folklore_"+id].visits)==1,"One journal sighting")
		var before:=final.duplicate(true)
		check(not F.finish(final,id) and before==final,"No duplicate rewards "+id)
		var info:=V.item(str(F.record(id).reward_id))
		check(bool(info.reward_only) and not V.buy(final,info.id),"Prize not merchant stock")
	check(V.equip(final,T.DRAGON,"ward","wayfarers_compass") and V.equip(final,T.JACKET,"ward","silver_dance_brooch") and V.equip(final,T.VYRDEN,"relic","afanc_riverstone"),"All prizes usable")
	check(Save.write(final),"Gear persists")
	var saved:=FileAccess.get_file_as_string(Save.PATH)
	await open_game(Vector2i(1280,720));await open_board();await open_case("baobhan_sith")
	await click("BladesFolkloreReplay");await accept_case();await dance("peace");await claim()
	await click("BladesFolkloreCaseBack");await open_case("afanc")
	await click("BladesFolkloreReplay");await accept_case();await afanc("fight")
	await click("BladesFolkloreFight");layout("Afanc boss")
	won=await combat();check(won,"Afanc optional fight clears")
	if not won:quit(1);return
	await click("BladesTrioContinue");await claim();await click("BladesFolkloreCaseBack")
	check(saved==FileAccess.get_file_as_string(Save.PATH),"Replay never changes saved state")
	await open_game(Vector2i(818,320));await click("BladesPractice");layout("Extras")
	await click("BladesSpecialQuests");layout("Folklore archive")
	check(opener.mode=="folklore_archive","Completed folklore directly accessible from Extras")
	await open_case("nurikabe")
	check(opener.folklore_replay,"Extras starts a no-save replay")
	await click("BladesFolkloreCaseBack")
	check(saved==FileAccess.get_file_as_string(Save.PATH),"Archive visit does not write")
	check(love_before==FileAccess.get_file_as_string(Love.SAVE_PATH),"Love Beyond isolated")
	var malformed:=Save.read();malformed[F.KEY].nurikabe.puzzle.route="fight"
	check(not F.valid_state(malformed) and not Save.write(malformed),"Reject fabricated impossible route")
	print("FOLKLORE E2E ",layouts," layouts • ",fails," failures")
	quit(0 if fails==0 else 1)
