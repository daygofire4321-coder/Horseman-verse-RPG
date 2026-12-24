extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/blades/blades_save.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const Tech := preload("res://scripts/blades/techniques.gd")
const Battle := preload("res://scripts/blades/story_battle.gd")
const Practice := preload("res://scripts/blades/weapon_practice.gd")
const Stage := preload("res://scripts/blades/practice_stage.gd")
var view: SubViewport
var game: Control
var opener: Control
var failed := 0
var visits := 0
var story_spec: Dictionary
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	if not ok: failed += 1; push_error(note)
func settle(n := 4):
	for i in n: await process_frame
func enabled(id: String) -> bool:
	var b := game.find_child(id,true,false) as Button
	return b != null and b.is_visible_in_tree() and not b.disabled
func click(id: String):
	check(enabled(id),"Expected "+id)
	if not enabled(id): return
	var b := game.find_child(id,true,false) as Button
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+id)
	b.pressed.emit()
	await settle()
func current() -> Dictionary:
	return opener.story_pages[opener.page_index]
func open_game(shape: Vector2i):
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game)
	game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
func advance():
	for i in 50:
		if not enabled("BladesTextNext"):break
		await click("BladesTextNext")
	await click("BladesAdvance")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var prior := Save.initial()
	prior.checkpoint="chapter12_complete";prior.flags={"grocery_store_resolved":true,"chapter12_complete":true,"ch12_savings_stolen":true}
	prior.street_savings_lost=245
	check(Save.write(prior),"Legacy chapter twelve save")
	check(not Tech.actor_unlocked(prior,Tech.DRAGON) and not Tech.can_train(prior,Tech.DRAGON),"New fighter locked before manifestation")
	check(not Tech.actor_unlocked(prior,Tech.JACKET) and not Tech.can_train(prior,Tech.JACKET),"Jacket variant locked before Chapter Thirteen departure")
	var love:=LoveSave.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(LoveSave.write_save(love),"Love Beyond fixture")
	var love_bytes:=FileAccess.get_file_as_string(LoveSave.SAVE_PATH)
	await open_game(Vector2i(1280,720))
	check(opener._cleared_sections().size()==12,"Legacy completion preserves chapter select")
	await click("BladesPractice");check(not enabled("BladesPracticeHalfDragon") and not enabled("BladesPracticeJacket"),"No premature practice unlock")
	await click("BladesPracticePickerBack");await click("BladesContinue")
	check(current().id=="ch13_research","Chapter thirteen resumes normally")
	while opener.mode=="story" and visits<150:
		var page:=current();visits+=1
		if page.id=="ch13_annie_door":check(Tech.actor_unlocked(Save.read(),Tech.JACKET),"Jacket unlock follows Chapter Thirteen departure")
		if page.id=="ch13_cave_entrance":view.size=Vector2i(360,640);await settle()
		if page.id=="ch14_vyrden_collapse":view.size=Vector2i(740,380);await settle()
		if page.id=="ch14_gram_transforms":
			check(Tech.actor_unlocked(Save.read(),Tech.DRAGON),"Canon manifestation unlocks separately")
			check(Save.read().street_savings==0 and Save.read().street_savings_lost==245,"Theft unaffected")
			await open_game(Vector2i(740,380));await click("BladesContinue")
			check(current().id=="ch14_gram_transforms","Reload resumes exact manifestation")
		var portrait_key:=str(page.get("portrait",""))
		if not portrait_key.is_empty():
			check(opener._art_texture("portraits",portrait_key)!=null,"New authored portrait resolves: "+portrait_key)
		check(opener._art_texture("story",str(page.get("art","")))!=null,"New authored image resolves: "+str(page.id))
		await advance()
		if opener.mode=="story_battle":
			var b=opener.story_battle
			story_spec=b.spec.duplicate(true)
			check(b.fighter==Tech.DRAGON and b.partner=="Gram" and b.active_turns==2 and b.hydra_ally_actor==Tech.JACKET,"Distinct dragon and jacket Calysta in canon blade forms")
			var stage:=opener.find_child("BladesHydraBattleStage",true,false)
			check(stage!=null and stage.battle==b,"Two-fighter Hydra stage loaded")
			check(b.hydra_actor==Tech.DRAGON and b.hydra_ally_hp>0 and not b.can_bond_finish(),"Both fighters independently controlled; finisher initially locked")
			for shape in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640),Vector2i(650,320)]:
				view.size=shape;await settle()
				for control in opener.find_children("*","Button",true,false):
					if control.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(control.get_global_rect()),"Hydra button fits "+str(shape)+" "+str(control.name))
			view.size=Vector2i(740,380);await settle()
			await click("BladesMoves");await click("BladesTechnique_half_dragon_inferno")
			check(b.hydra_actor==Tech.JACKET and b.last_damage>0 and b.last_counter==0,"Clover acts first; no premature enemy counter")
			await click("BladesStoryGuardAlly")
			check(b.hydra_actor==Tech.DRAGON and b.hydra_last_ally_counter>0 and b.hydra_last_counter==0 and b.hydra_bond==28,"Calysta protects Clover, successful guard adds 10 Bond")
			for i in 50:
				if b.finished():break
				var decision:="BladesHydraBond" if enabled("BladesHydraBond") else ("BladesStoryGuard" if b.hydra_round%3==0 and b.hydra_actor==Tech.JACKET else "BladesStoryStrike")
				await click(decision)
			check(b.success() and b.hydra_bond==0 and b.hydra_last_actor=="both","Actual duo Bond Ultimate wins Hydra encounter")
			var bond_stage:=opener.find_child("BladesHydraBattleStage",true,false)
			check(bond_stage!=null and bond_stage.hydra_cue=="bond" and opener.find_child("BladesHydraBondCutin",true,false)!=null,"Actual joint full-screen cinematic starts")
			await create_timer(preload("res://scripts/blades/hydra_stage.gd").BOND_TIME+.20).timeout
			await click("BladesStoryBattleContinue")

	check(visits==74 and Save.read().checkpoint=="chapter14_complete","All 74 pages cleared")
	check(opener._cleared_sections().size()==14,"Both chapters unlocked in Chapter Select")
	check(FileAccess.get_file_as_string(LoveSave.SAVE_PATH)==love_bytes,"Love Beyond unchanged")
	var done:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesPractice");await click("BladesPracticeHalfDragon")
	var practice=opener.practice
	check(practice.fighter==Tech.DRAGON and practice.level==4 and practice.known_moves.size()==2,"Independent start stats and techniques")
	var ps:=opener.find_child("BladesPracticeStage",true,false)
	check(ps!=null and ps.pose_texture(-1,1.0).resource_path.ends_with("clover_dragon.png"),"Normal form is half-dragon")
	for i in 3:await click("BladesGuard")
	# Actual activation icon can be asserted through engine and asset path.
	check(practice.can_activate(),"Personal Gram gauge charges")
	await click("BladesActivate")
	ps=opener.find_child("BladesPracticeStage",true,false)
	check(ps!=null and ps.pose_texture(-1,1.0).resource_path.ends_with("clover_dragon_blade.png"),"Practice activation switches own form")
	check(FileAccess.get_file_as_string(Save.PATH)==done,"Practice never modifies save")
	await click("BladesPracticeBack")
	await click("BladesPracticeJacket")
	var jacket=opener.practice
	check(jacket.fighter==Tech.JACKET and jacket.partner=="Excalibur" and jacket.known_moves==Tech.starters(Tech.JACKET),"Distinct jacket roster, weapon and starter moves")
	ps=opener.find_child("BladesPracticeStage",true,false)
	check(ps!=null and ps.pose_texture(-1,1.0).resource_path.ends_with("calysta_jacket.png"),"Jacket normal sprite")
	for i in 3:await click("BladesGuard")
	await click("BladesActivate")
	ps=opener.find_child("BladesPracticeStage",true,false)
	check(ps!=null and ps.pose_texture(-1,1.0).resource_path.ends_with("calysta_jacket_blade.png"),"Jacket Blade sprite")
	check(not jacket.can_use("radiant_break") and jacket.can_use("jacket_golden_slash"),"Jacket variant has its own technique list")
	check(FileAccess.get_file_as_string(Save.PATH)==done,"Both variants' practice remains isolated")
	await click("BladesPracticeBack")
	await click("BladesPracticePickerBack")
	await click("BladesRoutines")
	await click("BladesTraining")
	for shape in [Vector2i(360,640),Vector2i(650,320),Vector2i(1280,720)]:
		view.size=shape;await settle()
		for button in opener.find_children("*","Button",true,false):
			if button.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Four-fighter training layout "+str(shape)+" "+str(button.name))
	await click("BladesTrain"+Tech.JACKET.capitalize())
	check(opener.training_actor==Tech.JACKET and enabled("BladesTrainSession"),"Jacket training can be selected from the live UI")
	var copy:=Save.read()
	for d in 5:
		copy.day=d+1;check(not Tech.train(copy,Tech.DRAGON).is_empty(),"Separate training session "+str(d))
		check(not Tech.train(copy,Tech.JACKET).is_empty(),"Jacket training session "+str(d))
	check(Tech.known(copy,Tech.DRAGON).size()==4 and Tech.known(copy,Tech.JACKET).size()==4 and Tech.entry(copy,"clover").learned.is_empty() and Tech.entry(copy,"calysta").learned.is_empty(),"New moves stored separately")
	check(Save.write(copy),"Independent training validates and saves")
	for difficulty in Battle.MODES:
		var b:=Battle.new();check(b.configure(story_spec,difficulty),"Hydra configured "+difficulty)
		check(b.act("bond").is_empty(),"Cannot activate Bond early")
		for i in 60:
			if b.finished():break
			var move:="bond" if b.can_bond_finish() else ("guard" if b.hydra_round%3==0 and b.hydra_actor==Tech.JACKET else ("half_dragon_inferno" if b.can_use("half_dragon_inferno") else ("jacket_golden_slash" if b.can_use("jacket_golden_slash") else "strike")))
			b.act(move)
		check(b.success() and b.hydra_last_actor=="both","Hydra winnable "+difficulty)
		print(difficulty," rounds ",b.hydra_round," remaining HP ",b.hp," / ",b.hydra_ally_hp)
	var floor_battle:=Battle.new();check(floor_battle.configure(story_spec),"No solo finish fixture")
	floor_battle.target_hp=1;floor_battle.act("strike")
	check(floor_battle.target_hp==1 and not floor_battle.finished(),"Hydra cannot be killed by ordinary strike")
	floor_battle.act("strike");check(floor_battle.target_hp==1 and not floor_battle.finished(),"Both regular attacks cannot kill Hydra")

	if is_instance_valid(view):view.free()
	print("BLADES CH14 ", "PASS" if failed==0 else "FAIL", " pages ",visits)
	quit(int(failed>0))
