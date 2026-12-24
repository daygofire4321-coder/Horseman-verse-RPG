extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/blades/blades_save.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const Battle := preload("res://scripts/blades/story_battle.gd")
const Tech := preload("res://scripts/blades/techniques.gd")
var view: SubViewport
var game: Control
var opener: Control
var failures := 0
var visits := 0
var spec: Dictionary
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	if not ok: failures += 1; push_error(note)
func settle(n := 4):
	for i in n: await process_frame
func enabled(id: String) -> bool:
	var b := game.find_child(id,true,false) as Button
	return b != null and b.is_visible_in_tree() and not b.disabled
func click(id: String):
	check(enabled(id),"Expected "+id)
	if not enabled(id):return
	var b := game.find_child(id,true,false) as Button
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+id+" at "+str(view.size))
	b.pressed.emit()
	await settle()
func current() -> Dictionary:
	return opener.story_pages[opener.page_index]
func open_game(shape: Vector2i):
	if is_instance_valid(view): view.free(); await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game)
	game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
func advance():
	for i in 60:
		if not enabled("BladesTextNext"):break
		await click("BladesTextNext")
	await click("BladesAdvance")
func battle_to_end():
	var b=opener.story_battle
	check(b.fighter=="arthur" and b.partner=="Clarent" and not b.allow_blade and b.known_moves.is_empty(),"Temporary fixed Clarent battle; no training or weapon gauge")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle()
		var stage=opener.find_child("BladesStoryBattleStage",true,false)
		check(stage!=null and stage.sprite.resource_path.ends_with("ch17_arthur.png") and stage.enemy_texture.resource_path.ends_with("ch17_mordred.png"),"Actual memory fighter sprites at "+str(shape))
		for button in opener.find_children("*","Button",true,false):
			if button.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Memory battle button fits "+str(button.name))
	for i in 8:
		if b.finished():break
		await click("BladesStoryGuard" if i%2==0 else "BladesStoryStrike")
	check(b.success() and b.result=="story_defeat" and b.target_hp>0,"Arthur never kills Mordred, forced canon resolution")
	await click("BladesStoryBattleContinue")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var prior:=Save.initial()
	prior.checkpoint="chapter14_complete"
	prior.flags={"grocery_store_resolved":true,"chapter12_complete":true,"chapter14_complete":true,"ch12_savings_stolen":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true}
	prior.street_savings_lost=450
	check(Save.write(prior),"Legacy Chapter 14 save")
	var love:=LoveSave.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(LoveSave.write_save(love),"Love Beyond fixture")
	var love_bytes:=FileAccess.get_file_as_string(LoveSave.SAVE_PATH)
	await open_game(Vector2i(1280,720))
	check(opener._cleared_sections().size()==14,"Old save exposes exactly 14 cleared chapters")
	await click("BladesContinue")
	check(current().id=="ch15_wake","Legacy game continues to Chapter Fifteen")
	while opener.mode=="story" and visits<250:
		var page:=current();visits+=1
		var key:=str(page.get("portrait",""))
		if not key.is_empty(): check(opener._art_texture("portraits",key)!=null,"New portrait resolves "+key)
		check(opener._art_texture("story",str(page.art))!=null,"New background or cut-in resolves "+str(page.id))
		if page.get("art_has_lead",false):
			check(opener._art_texture("story",str(page.art_fallback))!=null,"Clean fallback")
		if page.id=="ch16_fafnir_reveal":
			check(Save.read().flags.get("ch16_fafnir_revealed",false),"Fafnir is only revealed at authored checkpoint")
			check(Save.read().street_savings==0 and Save.read().street_savings_lost==450,"No refund of stolen money")
			await open_game(Vector2i(360,640));await click("BladesContinue")
			check(current().id=="ch16_fafnir_reveal","Reload resumes revelation")
		if page.id=="ch17_duel": view.size=Vector2i(650,320);await settle()
		await advance()
		if opener.mode=="story_battle":
			spec=opener.story_battle.spec.duplicate(true)
			await battle_to_end()
	check(visits==189 and Save.read().checkpoint=="chapter17_complete","All 189 authored story beats cleared normally")
	check(opener._cleared_sections().size()==17,"All chapters available for replay")
	check(Tech.completed_chapter(Save.read())==17 and Tech.actor_unlocked(Save.read(),Tech.DRAGON) and Tech.actor_unlocked(Save.read(),Tech.JACKET),"Completed-chapter and prior unlocks")
	check(not Tech.actor_unlocked(Save.read(),"arthur") and not Tech.actor_unlocked(Save.read(),"mordred"),"Memory actors don't become premature permanent unlocks")
	check(FileAccess.get_file_as_string(LoveSave.SAVE_PATH)==love_bytes,"Love Beyond save unchanged")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesChapterSelect")
	opener._open_replay("chapter_17");await settle()
	check(opener.replaying and current().id=="ch17_wake","Chapter 17 replay is available")
	var replay_visits:=0
	while opener.mode=="story" and replay_visits<100:
		replay_visits+=1;await advance()
		if opener.mode=="story_battle":await battle_to_end()
	check(replay_visits==73 and opener.mode=="chapters","Replay converges back to Chapter Select")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Replay is byte-identical to main campaign save")
	for difficulty in Battle.MODES:
		for action in ["strike","guard"]:
			var b:=Battle.new()
			check(b.configure(spec,difficulty),"Memory configures on "+difficulty)
			for i in 10:
				if b.finished():break
				b.act(action)
			check(b.result=="story_defeat" and b.success() and b.target_hp>0,"Canon conclusion on "+difficulty+" using "+action)
	print("Blades Chapters 15–17: ",visits," beats; replay ",replay_visits,"; failures ",failures)
	view.free()
	quit(0 if failures==0 else 1)
