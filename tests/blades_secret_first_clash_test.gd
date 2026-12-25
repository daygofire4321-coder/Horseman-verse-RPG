extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const S:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const Q:=preload("res://scripts/blades/secret_subchapters.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const T:=preload("res://scripts/blades/techniques.gd")
var failures:=0
var checks:=0
var view:SubViewport
var game:Control
var opener:Control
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
	game.save_data.settings.difficulty="story"
	await frames()
func fits(label:String)->void:
	checks+=1
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for c in opener.find_children("*","Control",true,false):
		if c.is_visible_in_tree() and (c is Button or c is Label or c.name=="BladesSecretIllustration"):
			check(bounds.encloses(c.get_global_rect()),"Layout "+label+" "+str(c.name)+" "+str(c.get_global_rect())+" / "+str(view.size))
func normal_advance()->void:
	for i in 10:
		var b:=button("BladesAdvance")
		if b!=null and not b.disabled:break
		await click("BladesTextNext")
	await click("BladesAdvance")
func story_anchor()->void:
	await click("BladesContinue")
	for i in 4:
		if opener.story_pages[opener.page_index].id==Q.ANCHOR:break
		await normal_advance()
	check(opener.story_pages[opener.page_index].id==Q.ANCHOR,"Real Chapter 9 descent")
func scene()->void:
	for i in 24:
		if opener.mode!="secret_scene":break
		fits("secret page")
		var line:Dictionary=opener.secret_lines[opener.secret_index]
		check("clover" not in str(line.speaker).to_lower() and "clover" not in str(line.text).to_lower(),"No premature identity")
		await click("BladesSecretNext")
func model_action(b:B)->String:
	if b.can_activate():return "activate"
	if b.first_clash_attack(b.turn+1)=="Black fireball":
		return "calis_guidance" if b.can_use("calis_guidance") else "guard"
	for move in ["radiant_break","turning_kick"]:
		if b.can_use(move):return move
	return "strike"
func combat()->bool:
	for i in 100:
		var b:B=opener.story_battle
		if b.finished():return b.success()
		var act:=model_action(b)
		fits("duel")
		if act in ["strike","guard","activate"]:
			await click("BladesStory"+act.capitalize())
		else:
			await click("BladesMoves");fits("moves")
			await click("BladesTechnique_"+act)
	return false
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var c:=S.initial();check(not Q.discover(c) and Q.valid_state(c),"Unavailable before Ch9")
	for diff in B.MODES:
		var b:=B.new()
		check(b.configure(Q.encounter(),diff) and b.fighter=="calysta" and b.level==3,"Early kit "+diff)
		var tried:=0
		while not b.finished() and tried<100:
			b.act(model_action(b));tried+=1
		check(b.success(),"Winnable "+diff+" remaining "+str(b.hp))
		var fire:=B.new();var guard:=B.new();fire.configure(Q.encounter(),diff);guard.configure(Q.encounter(),diff)
		fire.turn=1;fire.active_turns=0;guard.turn=1;guard.active_turns=0
		fire.act("strike");guard.act("guard")
		check(fire.last_counter>guard.last_counter and fire.first_clash_attack(2)=="Black fireball","Telegraph and guard "+diff)
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var data:=S.initial();data.checkpoint="ch09_arrive";data.flags={"grocery_store_resolved":true};data.day=13
	data.street_savings=245;check(S.write(data),"Early legacy fixture")
	var baseline:=S.read()
	await open_game(Vector2i(818,320));await story_anchor();fits("choice")
	await click("BladesSecretFirstClash")
	check(Q.state(S.read()).discovered and not Q.state(S.read()).cleared,"Discovery persisted")
	check(opener.mode=="secret_scene","Actual branch")
	await scene()
	check(opener.mode=="story_battle" and opener.story_battle.is_first_clash(),"Real battle")
	var stage:=opener.find_child("BladesStoryBattleStage",true,false)
	check(stage!=null and stage.enemy_texture!=null and stage.enemy_windup_texture!=null,"Art imported, battle uses early form")
	await click("BladesStoryBattleLeave")
	check(opener.mode=="story" and opener.story_pages[opener.page_index].id==Q.ANCHOR,"Withdraw returns to same canon page")
	check(not Q.state(S.read()).cleared and V.owned_items(S.read()).is_empty(),"Withdraw pays nothing")
	await click("BladesSecretFirstClash");await scene()
	opener.story_battle.hp=1;opener.story_battle.turn=1;opener.story_battle.active_turns=0
	await click("BladesStoryStrike")
	check(opener.story_battle.finished() and not opener.story_battle.success() and not Q.state(S.read()).cleared,"Losing grants no reward")
	await click("BladesStoryBattleRetry")
	check(opener.story_battle.hp==opener.story_battle.max_hp and opener.story_battle.turn==0,"Retry resets duel")
	var won:=await combat();check(won,"Actual duel won")
	if not won:quit(1);return
	await click("BladesStoryBattleContinue");await scene()
	var saved:=S.read();var clean:=saved.duplicate(true);clean.erase(Q.KEY)
	check(clean==baseline,"Story, day, flags, savings unchanged")
	check(Q.reward_ids(saved)==[Q.REWARD] and Q.REWARD in V.owned_items(saved) and not Q.clear(saved),"One-time reward")
	check(opener.mode=="story" and opener.story_pages[opener.page_index].id==Q.ANCHOR,"Return to original branch point")
	await normal_advance()
	check(opener.story_pages[opener.page_index].id=="ch09_tracking","Canonical descent intact")
	var bytes:=FileAccess.get_file_as_string(S.PATH)
	await open_game(Vector2i(390,700));await click("BladesPractice");fits("Extras portrait")
	await click("BladesSecretArchive");fits("archive portrait");await click("BladesSecretReplay")
	await scene()
	won=await combat();check(won,"Archive replay")
	if not won:quit(1);return
	await click("BladesStoryBattleContinue");await scene()
	check(opener.mode=="secret_archive" and FileAccess.get_file_as_string(S.PATH)==bytes,"Cleared archive replay byte identical")
	await open_game(Vector2i(1280,720));await click("BladesPractice");await click("BladesSecretArchive");await click("BladesSecretReplay");fits("desktop CG");await click("BladesSecretLeave")
	check(FileAccess.get_file_as_string(S.PATH)==bytes,"Exit safe")
	check(love_bytes==FileAccess.get_file_as_string(Love.SAVE_PATH),"Love Beyond untouched")
	var invalid:=S.read();invalid[Q.KEY][Q.FIRST].discovered=false
	check(not Q.valid_state(invalid) and not S.write(invalid),"No fabricated undiscovered clear")
	# Cleared Chapter Select can discover this scene, only ledger changes.
	var later:=S.read();later.erase(Q.KEY);later.checkpoint="chapter12_complete";later.flags["chapter12_complete"]=true
	check(S.write(later),"Late legacy fixture")
	var before_replay:=S.read()
	await open_game(Vector2i(1280,720));await click("BladesChapterSelect")
	for i in 7:
		if button("BladesReplay_chapter_09")!=null:break
		await click("BladesChaptersNext")
	await click("BladesReplay_chapter_09")
	for i in 40:
		if opener.story_pages[opener.page_index].id==Q.ANCHOR:break
		await normal_advance()
	check(opener.replaying and opener.story_pages[opener.page_index].id==Q.ANCHOR,"Actual Chapter Select reaches secret choice")
	await click("BladesSecretFirstClash");check(Q.state(S.read()).discovered,"Discover from cleared-chapter replay")
	var after_replay:=S.read();after_replay.erase(Q.KEY)
	check(after_replay==before_replay,"Discovery alone commits no story changes")
	await click("BladesSecretLeave");check(opener.replaying and opener.story_pages[opener.page_index].id==Q.ANCHOR,"Returns to chapter replay without changing actual checkpoint")
	print("FIRST CLASH: 4 difficulty simulations, ",checks," layout checks, alternate scene/retry/loot/save isolation; failures ",failures)
	quit(0 if failures==0 else 1)
