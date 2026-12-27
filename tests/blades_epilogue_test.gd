extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const E:=preload("res://scripts/blades/blades_epilogue.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Love:=preload("res://scripts/core/save_store.gd")
var failures:=0
var layouts:=0
var view:SubViewport
var game:Control
var opener:Control
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func settle(n:=4)->void:
	for i in n:await process_frame
func button(id:String)->Button:return opener.find_child(id,true,false) as Button
func click(id:String)->void:
	var b:=button(id)
	check(b!=null and not b.disabled and b.is_visible_in_tree(),"Available "+id+" ("+opener.mode+")")
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func open_game(shape:Vector2i)->void:
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(6)
	opener=game.find_child("BladesOpening",true,false)
func fit()->void:
	layouts+=1
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for c in opener.find_children("*","Control",true,false):
		if c.is_visible_in_tree() and (c is Button or c is Label or c.name=="BladesEpilogueIllustration"):
			check(bounds.encloses(c.get_global_rect()),"Layout "+str(c.name)+" "+str(c.get_global_rect())+" / "+str(view.size)+" mode "+opener.mode)
func play()->void:
	for i in E.LINES.size():
		check(opener.mode=="epilogue" and opener.epilogue_index==i,"Correct epilogue page "+str(i))
		if opener.mode!="epilogue":return
		var art:=opener.find_child("BladesEpilogueIllustration",true,false) as TextureRect
		check(art!=null and art.texture!=null,"Artwork visible "+str(i))
		fit()
		await click("BladesEpilogueNext")
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":77}}
	check(Love.write_save(love),"Love fixture")
	var d:=Save.initial();d.checkpoint="chapter22_complete";d.flags={"grocery_store_resolved":true,"chapter22_complete":true};d.day=23
	check(not E.available(d) and not E.finish(d),"Gated before Chapter 26")
	check(Save.write(d),"Chapter 22 fixture")
	await open_game(Vector2i(818,370))
	check(button("BladesEpilogue")==null,"No early epilogue")
	opener._begin_practice(T.MERLIN)
	check(opener.mode=="menu","Direct early Camelot practice rejected")
	d.checkpoint="chapter26_complete";d.flags.chapter26_complete=true;d.street_savings_lost=528
	check(Save.write(d),"Old completed save")
	var baseline:=Save.read()
	await open_game(Vector2i(818,370));fit()
	var before_bytes:=FileAccess.get_file_as_string(Save.PATH)
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	check(E.available(baseline) and not E.seen(baseline),"Legacy save epilogue accessible")
	for who in T.CAMELOT_FORMS:check(not T.actor_unlocked(baseline,who),"Not unlocked before epilogue "+who)
	check(T.actor_unlocked(baseline,T.MORDRED),"Existing Berserker stays unlocked")
	await click("BladesCredits");fit()
	check(opener.find_child("BladesGameCredit",true,false).text=="Pale Horseman: Beyond the Page","Ending credits show the game title")
	await click("BladesAudioCredits");fit()
	check(button("BladesAudioSource0").text.contains("elmasmalo1") and button("BladesAudioSource0").tooltip_text.ends_with("/350841/"),"Level-Up attribution")
	check(button("BladesAudioSource1").text.contains("CGEffex") and button("BladesAudioSource1").tooltip_text.ends_with("/94102/"),"Dragon attribution")
	check(button("BladesAudioLicense").tooltip_text=="https://creativecommons.org/licenses/by/4.0/","License link")
	await click("BladesAudioBack");fit()
	check(FileAccess.get_file_as_string(Save.PATH)==before_bytes,"Credits do not alter progress")
	await click("BladesCreditsEpilogue")
	await click("BladesEpilogueNext");await click("BladesEpilogueLeave")
	check(FileAccess.get_file_as_string(Save.PATH)==before_bytes,"Exiting early no write")
	await click("BladesCreditsEpilogue");await play()
	check(opener.mode=="camelot_pick","First finish goes to Camelot Legends")
	var saved:=Save.read();var expected:=baseline.duplicate(true);expected.flags[E.FLAG]=true
	check(saved==expected and E.seen(saved),"Only one completion flag")
	check(opener.mode=="camelot_pick","Postgame bonus roster")
	var snapshot:Dictionary=game._blades_unlock_snapshot(saved)
	for who in T.CAMELOT_FORMS:
		check(T.actor_unlocked(saved,who) and snapshot.has("blades/"+who),"Unlock notification "+who)
		fit();await click("BladesCamelot_"+who);fit()
		check(opener.mode=="practice" and opener.practice.fighter==who,"Practice entry for "+who)
		check(button("BladesActivate")==null,"Native character no transform")
		await click("BladesMoves");fit()
		var id:String=T.starters(who)[0]
		await click("BladesTechnique_"+id)
		check(opener.practice.turn>=1,"Actual move applied "+who)
		await click("BladesPracticeBack")
		check(opener.mode=="camelot_pick","Return to Camelot picker")
	var final_bytes:=FileAccess.get_file_as_string(Save.PATH)
	check(final_bytes!=before_bytes,"Completion persisted")
	for shape in [Vector2i(390,700),Vector2i(1280,720)]:
		await open_game(shape);fit();await click("BladesCredits");fit();await click("BladesAudioCredits");fit();await click("BladesAudioBack");await click("BladesFinaleCreditsBack");await click("BladesEpilogue");await play()
		check(opener.mode=="menu","Replay returns")
		await click("BladesPractice");await click("BladesFinalePreview");fit();await click("BladesCamelotLegends");fit()
		check(FileAccess.get_file_as_string(Save.PATH)==final_bytes,"Replay and practice byte-identical")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond untouched")
	print("EPILOGUE: 11 beats, 4 artwork plates, old-save gate, no duplicate unlock, 4 fighter UI entries, ",layouts," layout checks; failures ",failures)
	view.free();await settle();quit(0 if failures==0 else 1)
