extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const A:=preload("res://scripts/blades/adventures.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
var visits:=0
var spec:Dictionary
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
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
	game=Game.instantiate();view.add_child(game)
	game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
func current()->Dictionary:return opener.story_pages[opener.page_index]
func advance():
	for i in 60:
		if not enabled("BladesTextNext"):break
		await click("BladesTextNext")
	await click("BladesAdvance")
func all_buttons_fit():
	for button in opener.find_children("*","Button",true,false):
		if button.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Visible control fits "+str(view.size)+" "+str(button.name)+" at "+str(current().id))
func win_duel():
	var b:B=opener.story_battle
	check(b.is_morgan_duel() and b.fighter==T.VYRDEN and b.level>=4 and b.partner=="White Butterflies","Morgan duel uses real Vyrden and earned levels")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle();all_buttons_fit()
		var stage=opener.find_child("BladesStoryBattleStage",true,false)
		check(stage!=null and stage.sprite.resource_path.ends_with("vyrden.png") and stage.enemy_texture.resource_path.ends_with("ch22_morgan.png"),"Real on-model sprites")
		check(stage.enemy_action_texture!=null and stage.enemy_windup_texture!=null and stage.enemy_guard_texture!=null,"Morgan attack/windup/guard poses")
		await click("BladesMoves");all_buttons_fit();await click("BladesMovesBack")
	for i in 6:
		check(b.morgan_telegraph().contains("guard")==(i%2==1),"Correct spike warning")
		await click("BladesStoryGuard" if i%2==1 else "BladesStoryStrike")
	check(b.result=="survived" and b.hp>0 and b.target_hp>0,"The Witch is not killed; Vyrden survives")
	await click("BladesStoryBattleContinue")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var prior:=Save.initial()
	prior.checkpoint="chapter18_complete"
	prior.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch18_champ_adopted":true,"ch12_savings_stolen":true}
	prior.street_savings_lost=450;prior.day=7;prior.adventures={"tremors":4,"tremor_cursor":4}
	check(Save.write(prior),"Legacy Ch18 save")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(Love.write_save(love),"Love fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	await open_game(Vector2i(1280,720))
	check(opener._cleared_sections().size()==18,"Only eighteen cleared at old bookmark")
	await click("BladesContinue")
	check(current().id=="ch19_awaken","Old Ch18 continue")
	while opener.mode=="story" and visits<300:
		var page:=current();visits+=1
		check(opener._art_texture("story",str(page.art))!=null,"Art loads "+str(page.id))
		if page.has("portrait"):check(opener._art_texture("portraits",page.portrait)!=null,"Portrait loads "+str(page.id))
		if page.get("art_has_lead",false):check(opener._art_texture("story",str(page.art_fallback))!=null,"Foreground and clean location")
		if page.id in ["ch20_resolve","ch21_models","ch22_tremor","ch22_duel"]:
			var key:String=page.id
			var shape:=Vector2i(360,640) if key=="ch20_resolve" or key=="ch22_tremor" else Vector2i(650,320)
			await open_game(shape);await click("BladesContinue")
			check(current().id==key,"Cold reload exact scene "+key)
			check(T.completed_chapter(Save.read())==int(key.substr(2,2))-1,"Correct number of cleared chapters")
		all_buttons_fit()
		await advance()
		if opener.mode=="story_battle":
			spec=opener.story_battle.spec.duplicate(true)
			await win_duel()
	check(visits==243 and Save.read().checkpoint=="chapter22_complete","All 243 new pages and final save")
	check(opener._cleared_sections().size()==22 and T.completed_chapter(Save.read())==22,"22 cleared chapters")
	check(A.xp(Save.read(),T.VYRDEN)==100 and Save.read().street_savings_lost==450 and Save.read().day==7,"Prior XP, savings loss and days unchanged")
	check(Save.read().flags.get("ch18_champ_adopted",false),"Narrative companion remains adopted")
	check(not T.actor_unlocked(Save.read(),"morgan") and not T.actor_unlocked(Save.read(),"mordred"),"No premature playable antagonist")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesChapterSelect")
	for section in ["chapter_19","chapter_20","chapter_21","chapter_22"]:
		opener._open_replay(section);await settle()
		check(opener.replaying and current().section==section,"Replay opens "+section)
		var limit:=0
		while opener.mode=="story" and limit<100:
			limit+=1
			await advance()
			if opener.mode=="story_battle":await win_duel()
		check(opener.mode=="chapters" and FileAccess.get_file_as_string(Save.PATH)==before,"Replay stays read only "+section)
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond unaffected")
	for difficulty in B.MODES:
		for level in [4,8]:
			var b:=B.new();spec.player_level=level;check(b.configure(spec,difficulty),"All difficulty configurations")
			for i in 6:b.act("guard" if i%2==1 else "strike")
			check(b.result=="survived" and b.hp>0 and b.target_hp>0,"Six-exchange holdout "+difficulty+" Lv"+str(level))
	var nightmare:=B.new();spec.player_level=4;nightmare.configure(spec,"nightmare")
	for i in 6:nightmare.act("strike")
	check(nightmare.result=="retry","Nightmare punishes careless strike spam")
	nightmare.configure(spec,"nightmare")
	for i in 3:nightmare.act("guard")
	check(nightmare.can_activate(),"Guarding charges White Butterflies")
	nightmare.act("activate")
	check(nightmare.active_turns==2 and nightmare.gauge==0 and nightmare.can_use("vyrden_white_swarm"),"Actual empowered technique on rooftop")
	nightmare.act("vyrden_white_swarm");nightmare.act("guard")
	check(nightmare.result=="survived" and nightmare.active_turns==0,"Activation and technique survive and expire")
	nightmare.configure(spec,"nightmare");nightmare.target_hp=1
	nightmare.act("strike");check(nightmare.target_hp==1,"Morgan cannot die through combat")
	print("BLADES CH22: ",visits," pages; four replays; eight balance paths; failures ",failures)
	quit(int(failures>0))
