extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const S:=preload("res://scripts/blades/blades_save.gd")
const Q:=preload("res://scripts/blades/secret_subchapters.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Love:=preload("res://scripts/core/save_store.gd")
var failures:=0
var layouts:=0
var view:SubViewport
var opener:Control
var game:Control
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:run.call_deferred()
func frames(n:=4)->void:
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String)->void:
	var b:=button(id)
	check(b!=null and not b.disabled,"Available "+id+" in "+str(opener.mode))
	if b!=null and not b.disabled:b.pressed.emit();await frames()
func open_game(shape:Vector2i)->void:
	if is_instance_valid(view):view.free();await frames()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await frames(6)
	opener=game.find_child("BladesOpening",true,false)
	game.save_data.settings.difficulty="story";await frames()
func action(b:B)->String:
	if b.can_activate():return "activate"
	var who:=b.actor()
	for id in (["black_flame_wave","dragon_breath","street_counter"] if who=="clover" else ["radiant_break","turning_kick","calis_guidance"]):
		if b.unavailable(id).is_empty():return id
	return "strike"
func fits()->void:
	layouts+=1
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for c in opener.find_children("*","Control",true,false):
		if c.is_visible_in_tree() and (c is Button or c is Label or c.name=="BladesSecretIllustration"):
			check(bounds.encloses(c.get_global_rect()),"Layout "+str(c.name)+" "+str(c.get_global_rect())+" / "+str(view.size))
func scene()->void:
	for i in 20:
		if opener.mode!="secret_scene":break
		fits()
		await click("BladesSecretNext")
func fight()->bool:
	for i in 100:
		var b:B=opener.trio_battle
		if b.finished():return b.success()
		fits()
		var id:=action(b)
		if id in ["strike","guard","activate"]:await click("BladesTrio"+id.capitalize())
		else:
			await click("BladesTrioMoves");fits()
			await click("BladesTrioMove_"+id)
	return false
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var d:=S.initial();check(not Q.discover(d,Q.SECOND),"Gate before Ch10")
	d.checkpoint="chapter12_complete";d.flags={"grocery_store_resolved":true,"chapter12_complete":true};d.day=14;d.street_savings=123
	var mixed:=d.duplicate(true)
	check(Q.discover(mixed) and Q.clear(mixed) and Q.discover(mixed,Q.SECOND) and Q.clear(mixed,Q.SECOND) and Q.valid_state(mixed),"Both secrets coexist and validate")
	check(Q.reward_ids(mixed)==[Q.REWARD,Q.SECOND_REWARD] and not Q.clear(mixed,Q.SECOND),"Independent once-only rewards")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	for diff in B.MODES:
		var b:=B.new();check(b.configure(Q.encounter(Q.SECOND),d,diff,true),"Configured "+diff)
		check(b.party==["clover","calysta"] and b.bonds.is_empty() and b.members.clover.level==3,"Fixed early pair")
		var n:=0
		while not b.finished() and n<100:b.act(action(b));n+=1
		print(diff," result ",b.result," remaining ",b.members.clover.hp,"/",b.members.calysta.hp)
		check(b.success(),"Winnable "+diff)
	check(S.write(d),"Fixture");var baseline:=S.read()
	await open_game(Vector2i(818,370));await click("BladesChapterSelect")
	for i in 10:
		if button("BladesReplay_chapter_10")!=null:break
		await click("BladesChaptersNext")
	await click("BladesReplay_chapter_10")
	for i in 60:
		if opener.story_pages[opener.page_index].id==Q.SECOND_ANCHOR:break
		for j in 10:
			if button("BladesAdvance")!=null and not button("BladesAdvance").disabled:break
			await click("BladesTextNext")
		await click("BladesAdvance")
	check(opener.story_pages[opener.page_index].id==Q.SECOND_ANCHOR,"Canon anchor")
	await click("BladesSecretVyrdenDuel");await scene()
	check(opener.mode=="trio_battle" and button("BladesTrioBonds")==null,"Real 2v1, no Bond")
	var stage:=opener.find_child("BladesTrioBattleStage",true,false)
	check(stage!=null and stage.foe!=null and stage.foe_action!=null and stage.foe_windup!=null and stage.foe_recover!=null,"Imported enemy pose art")
	check(ResourceLoader.exists("res://assets/blades/story/secret_vyrden_duel.webp") and ResourceLoader.exists("res://assets/blades/ui/investigation_butterfly_token.webp"),"Imported CG and item")
	if opener.trio_battle==null:quit(1);return
	opener.trio_battle.members.clover.hp=1;opener.trio_battle.members.calysta.hp=1
	opener.trio_battle.round_number=3
	await click("BladesTrioStrike");await click("BladesTrioStrike")
	check(opener.trio_battle.finished() and not opener.trio_battle.success(),"Defeat")
	await click("BladesSecretVyrdenResolve");await scene()
	check(opener.mode=="story" and not Q.state(S.read(),Q.SECOND).cleared,"Defeat rejoin no reward")
	await click("BladesSecretVyrdenDuel");await scene()
	var won:=await fight();check(won,"Real victory")
	if not won:quit(1);return
	await click("BladesSecretVyrdenResolve");await scene()
	var saved:=S.read();var clean:=saved.duplicate(true);clean.erase(Q.KEY)
	check(clean==baseline and Q.SECOND_REWARD in V.owned_items(saved),"Only secret reward save")
	check(opener.replaying and opener.story_pages[opener.page_index].id==Q.SECOND_ANCHOR,"Replay anchor restored")
	var bytes:=FileAccess.get_file_as_string(S.PATH)
	await open_game(Vector2i(390,700));await click("BladesPractice");await click("BladesSecretArchive");await click("BladesSecretReplay_vyrden_duel");await scene()
	won=await fight();check(won,"Archive victory")
	if won:await click("BladesSecretVyrdenResolve");await scene()
	check(bytes==FileAccess.get_file_as_string(S.PATH),"Archive replay byte identical")
	check(love_bytes==FileAccess.get_file_as_string(Love.SAVE_PATH),"Love Beyond save untouched")
	print("VYRDEN SECRET: four difficulties, defeat/rejoin, replay isolation; ",layouts," layout checks; failures ",failures);quit(0 if failures==0 else 1)
