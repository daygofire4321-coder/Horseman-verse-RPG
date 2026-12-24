extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
var specs:Dictionary={}
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=3):
	for i in n:await process_frame
func enabled(id:String)->bool:
	var b:=game.find_child(id,true,false) as Button
	return b!=null and b.is_visible_in_tree() and not b.disabled
func click(id:String):
	check(enabled(id),"Expected "+id)
	if not enabled(id):return
	var b:=game.find_child(id,true,false) as Button
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+id+" "+str(view.size))
	b.pressed.emit();await settle()
func open_game(shape:Vector2i):
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(6)
	opener=game.find_child("BladesOpening",true,false)
func current()->Dictionary:return opener.story_pages[opener.page_index]
func advance():
	for i in 60:
		if not enabled("BladesTextNext"):break
		await click("BladesTextNext")
	await click("BladesAdvance")
func fit():
	for button in opener.find_children("*","Button",true,false):
		if button.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Layout "+str(view.size)+" "+str(button.name)+" "+str(current().id))
func spec_for(id:String,level:int=5)->Dictionary:
	var data:Dictionary=specs[id].duplicate(true)
	data.player_level=level
	if id=="ch23_mordred_duet":
		data.ally_level=8;data.ally_moves=T.starters(T.EXCALIBUR);data.known_moves=T.starters(T.DRAGON)
	return data
func strategy(b:B)->String:
	if b.is_finale_duet():
		var attack:=b.finale_enemy_action()
		if b.enemy_helmet and b.hydra_actor==T.EXCALIBUR:return "strike"
		if attack.scope=="none":return "strike"
		if attack.scope=="adjacent":return "guard"
		if attack.scope=="all":return "guard"
		var target:=T.DRAGON if b.hydra_round%2==1 else T.EXCALIBUR
		return "guard" if b.hydra_actor==target else "strike"
	if b.is_morgan_finale():
		if b.finale_reflected:return "magics_true_nature"
		if b.turn>=3 and b.can_use("staffless_reflection"):return "staffless_reflection"
		return "guard"
	if b.is_mordred_finale():
		return "fafnirs_tempest" if b.finale_enemy_action().scope=="none" and b.can_use("fafnirs_tempest") else "guard"
	return "guard"
func drive_model():
	var configs:=0
	for id in specs.keys():
		for difficulty in B.MODES:
			for level in [5,8]:
				var b:=B.new();check(b.configure(spec_for(id,level),difficulty),"Configure "+str(id))
				for i in 40:
					if b.finished():break
					check(not b.act(strategy(b)).is_empty(),"Accepted "+str(id))
				check(b.success() and b.hp>0,"Finish "+str(id)+" "+difficulty+" Lv"+str(level))
				if b.is_finale_duet():check(b.hydra_ally_hp>0 and not b.enemy_helmet and b.target_hp>0 and not b.can_bond_finish(),"Both survive, helmet broken, no Bond")
				if b.is_morgan_finale():check(b.finale_reflected and b.target_hp==0 and b.active_turns==0,"Reflection and actual finisher")
				if b.is_mordred_finale():check(b.target_hp>0 and b.result=="survived","No premature Mordred kill")
				configs+=1
	var cover:=B.new();cover.configure(spec_for("ch23_mordred_duet"),"normal")
	var c_before:=cover.hp;var a_before:=cover.hydra_ally_hp
	cover.act("guard");cover.act("guard_ally")
	check(cover.hp==c_before and cover.hydra_ally_hp<a_before and cover.hydra_last_ally_counter>0,"Calysta can intercept a single target")
	check(not cover.can_duet_cover(),"No cover on sweeping area attack")
	var m:=B.new();m.configure(spec_for("ch24_morgan_finale"),"normal")
	check(not m.can_use("magics_true_nature") and m.act("magics_true_nature").is_empty(),"Finisher gated until reflection")
	for n in 5:m.act("guard")
	check(not m.finished() and m.finale_telegraph().contains("Spell Reflection"),"Missed opening is repeatable")
	m.act("staffless_reflection");check(m.finale_reflected and m.can_use("magics_true_nature"),"Reflection opens finisher")
	m.act("magics_true_nature");check(m.success(),"Delayed reflection still completes")
	var fail:=B.new();fail.configure(spec_for("ch25_mordred_finale"),"nightmare")
	fail.hp=1;fail.act("strike");check(fail.finished() and not fail.success(),"Actual KO requires retry, not canon advancement")
	print("Finale battle configurations: ",configs)
func drive_live():
	var b:B=opener.story_battle
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await settle();fit()
		await click("BladesMoves");fit();await click("BladesMovesBack")
		if b.is_finale_duet():check(game.find_child("BladesFinaleDuetStage",true,false)!=null and game.find_child("BladesHydraBond",true,false)==null,"Dedicated duel, no Hydra/Bond")
		else:check(game.find_child("BladesStoryBattleStage",true,false)!=null and not enabled("BladesStoryActivate"),"Native story fighter")
	for i in 40:
		if b.finished():break
		var act:=strategy(b)
		if act=="guard" or act=="strike":await click("BladesStoryGuard" if act=="guard" else "BladesStoryStrike")
		else:
			await click("BladesMoves");await click("BladesTechnique_"+act)
		fit()
	check(b.success(),"Live encounter finishes "+str(b.spec.id))
	await click("BladesStoryBattleContinue")
	view.size=Vector2i(1280,720);await settle()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var expected:=0
	for n in [23,24,25,26]:
		var data:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/blades/chapters_%d.json"%n))
		check(data is Dictionary,"Chapter JSON")
		if not data is Dictionary:quit(1);return
		var pages:Array=data.sections[0].pages;expected+=pages.size()
		for page in pages:
			if page.has("battle"):specs[page.battle.id]=page.battle
	check(specs.size()==3,"Exactly three canon encounters")
	drive_model()
	var prior:=Save.initial();prior.checkpoint="chapter22_complete"
	prior.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"chapter22_complete":true}
	prior.adventures={"tremors":8};prior.day=17
	check(Save.write(prior),"Legacy Ch22 save")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(Love.write_save(love),"Love fixture")
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	await open_game(Vector2i(1280,720))
	check(opener._cleared_sections().size()==22 and enabled("BladesContinue"),"Continue from Ch22")
	for who in T.NATIVE_FORMS:check(not T.actor_unlocked(Save.read(),who),"No early finale unlock")
	await click("BladesContinue")
	check(current().section=="chapter_23","Legacy save opens Chapter 23")
	var seen:=0
	while opener.mode=="story" and seen<expected+1:
		var page:=current();seen+=1
		check(opener._art_texture("story",str(page.art))!=null,"Story art "+str(page.id))
		if page.has("portrait"):check(opener._art_texture("portraits",str(page.portrait))!=null,"Portrait "+str(page.id))
		if page.get("art_has_lead",false):check(opener._art_texture("story",str(page.art_fallback))!=null,"Clean foreground fallback")
		if page.get("battle") is Dictionary or page.id in ["ch24_begin","ch25_darkness","ch26_awakens"]:
			var key:String=page.id
			await open_game(Vector2i(360,640));await click("BladesContinue")
			check(current().id==key,"Cold reload exact pre-battle checkpoint "+key)
		if seen%11==0:view.size=Vector2i(650,320);await settle()
		elif seen%11==1:view.size=Vector2i(1280,720);await settle()
		fit();await advance()
		if opener.mode=="story_battle":await drive_live()
	check(seen==expected and opener.mode=="finale_credits" and Save.read().checkpoint=="chapter26_complete","All story pages and final credits")
	check(Save.read().flags.get("chapter26_complete",false) and Save.read().day==17 and Save.read().adventures.tremors==8,"Preserved saves and clear flag")
	for who in T.NATIVE_FORMS:check(T.actor_unlocked(Save.read(),who),"Finale fighter unlock "+who)
	var unlocks:Dictionary=game._blades_unlock_snapshot(Save.read())
	for key in ["blades/finale_clover","blades/finale_calysta","blades/finale_vyrden","blades/finale_mordred"]:check(unlocks.has(key),"Real finale unlock popup "+key)
	for shape in [Vector2i(360,640),Vector2i(650,320),Vector2i(1280,720)]:
		view.size=shape;await settle();fit()
	await click("BladesFinaleCreditsBack")
	check(opener._cleared_sections().size()==26,"26 completed chapters")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesChapterSelect")
	for chapter in range(23,27):
		opener._open_replay("chapter_"+str(chapter));await settle()
		var replayed:=0
		while opener.mode=="story" and replayed<200:
			replayed+=1;await advance()
			if opener.mode=="story_battle":await drive_live()
		check(opener.mode=="chapters" and FileAccess.get_file_as_string(Save.PATH)==before,"Chapter replay isolated "+str(chapter))
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_before,"Love Beyond untouched")
	view.free();await settle()
	print("BLADES FINALE CHAPTERS: ",expected," pages; three battles, four replays, 24 difficulty paths, save isolation. Failures: ",failures)
	quit(int(failures>0))
