extends SceneTree
const P:=preload("res://scripts/blades/passive_abilities.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const Practice:=preload("res://scripts/blades/weapon_practice.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const O:=preload("res://scripts/blades/blades_opening.gd")
var failures:=0
var layouts:=0
var view:SubViewport
var game:Control
var opener:Control
func _initialize():run.call_deferred()
func check(ok:bool,why:String):
	if not ok:failures+=1;push_error(why)
func settle(n:=4):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id);check(b!=null and not b.disabled,"Available "+id)
	if b==null or b.disabled:return
	b.pressed.emit();await settle()
func fit():
	layouts+=1
	var rect:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for c in opener.find_children("*","Control",true,false):
		if c.is_visible_in_tree() and (c is Button or c.name=="BladesAbilityInspector" or c.name=="BladesAbilitySlot_0" or c.name=="BladesAbilitySlot_1" or c.name=="BladesAbilitySlot_2"):
			check(rect.encloses(c.get_global_rect()),"%s fits %s (%s)" % [c.name,view.size,opener.mode])
func check_slots(slots:Array,identifier:String):
	check(slots.size()>=1 and slots.size()<=3,"One to three innate abilities "+identifier)
	var ids:Dictionary={}
	for a in slots:
		check(not str(a.name).is_empty() and not str(a.description).is_empty() and not ids.has(a.id),"Unique readable ability "+identifier)
		ids[a.id]=true
func probe_modal():
	await click("BladesAbilities")
	var panel=opener.find_child("BladesAbilityInspector",true,false)
	check(panel!=null,"Live ability inspector")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle()
		fit()
		var chooser:=opener.find_child("BladesAbilityCombatant",true,false) as OptionButton
		check(chooser!=null and chooser.item_count>0,"Combatant selector")
		if chooser==null:continue
		for i in chooser.item_count:
			chooser=opener.find_child("BladesAbilityCombatant",true,false) as OptionButton
			chooser.item_selected.emit(i);await settle()
			for slot in 3:check(opener.find_child("BladesAbilitySlot_"+str(slot),true,false)!=null,"Exactly three slots")
			fit()
	await click("BladesAbilityClose");await settle()
	check(opener.find_child("BladesAbilityInspector",true,false)==null,"Close without spending a turn")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var actors:Array=["clover","calysta",T.DRAGON,T.JACKET,T.VYRDEN,T.CHAMP,"arthur"]+T.NATIVE_FORMS
	for who in actors:check_slots(P.player_slots(who),who)
	var enemies:Dictionary={}
	for who in ["clover","calysta","tremors"]:
		for record in A.catalog(who):
			var spec:Dictionary=record.get("battle",{})
			if who=="tremors":check_slots(P.enemy_slots({"enemy_sprite":record.creature_sprite,"enemy":record.creature}),record.creature)
			if not spec.is_empty():enemies[str(spec.enemy_sprite)]=spec
	for path in O.STORY_FILES:
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for section in data.sections:
			for page in section.pages:
				if page.has("battle"):
					var spec:Dictionary=page.battle
					enemies[str(spec.enemy_sprite)]=spec
	enemies["tremor_tarasque"]=O.TARASQUE
	for spec in enemies.values():
		check_slots(P.enemy_slots(spec),str(spec.enemy))
		check(P.enemy_slots(spec)[0].id!="watchful","Authored enemy has its own profile "+str(spec.enemy))
	# Direct determinism and genuine finite triggers.
	var r:=P.new()
	r.configure(["clover","calysta",T.CHAMP,T.EXCALIBUR],{"enemy":"Black Knight","enemy_sprite":"ch08_black_knight"},"normal")
	check(r.slots("clover").size()==3 and r.slots("clover")[2].is_empty(),"Unused slot remains explicit")
	check(r.defend("clover",8,P.context(100,100,1))==6,"Street Instinct absorbs first hit")
	check(r.defend("clover",8,P.context(94,100,2))==8,"First-hit protection not infinite")
	check(r.attack("clover",14,P.context(30,100,4))==16,"Low HP offensive trait")
	check(r.attack(T.CHAMP,27,P.context(100,102,1))==30,"Six-Paw Momentum is real")
	check(r.attack(T.CHAMP,118,P.context(40,102,2,false,false,false,true))==118,"No unexpected Bond amplification")
	check(r.defend(T.CHAMP,12,P.context(102,102,1,false,true,true))==5,"Invisibility and cover stack once")
	check(r.defend(T.CHAMP,12,P.context(97,102,2,false,true,true))==9,"Loyal Companion after invisibility")
	check(r.recover(T.EXCALIBUR,20,142,1)==31,"Surviving hit triggers healing, once")
	check(r.recover(T.EXCALIBUR,20,142,2)==20 and r.recover(T.EXCALIBUR,0,142,3)==0,"No repeated heal or revival")
	check(r.defend(P.ENEMY,14,P.context(100,100,1))==9,"Boss plate absorbs exactly first hit")
	check(r.defend(P.ENEMY,14,P.context(91,100,2))==14,"Plate is consumed")
	check(r.attack(P.ENEMY,10,P.context(30,100,3))==14,"Boss pressure and low-health rage")
	r.configure(["clover"],{"enemy":"Black Knight","enemy_sprite":"ch08_black_knight"},"normal")
	check(r.defend("clover",8,P.context(100,100,1))==6,"Retry resets passive charges")
	# Real models, actual authored profiles and no save coupling.
	var solo:=B.new()
	check(solo.configure({"fighter":"clover","enemy":"Black Knight","enemy_sprite":"ch08_black_knight","enemy_hp":100,"enemy_attack":11},"normal"),"Story model configured")
	solo.act("strike")
	check(solo.last_damage==9 and solo.last_counter==9,"Actual story damage applies plate and first-hit defense")
	check("Black Plate" in solo.message and "Street Instinct" in solo.message,"Active effects recorded")
	var native:=Practice.new(T.EXCALIBUR)
	native.hp=35
	native.act("strike")
	check(native.hp>35-native.visual_counter and "Unyielding Courage" in native.abilities.feedback(),"Practice records real one-time healing")
	var data:=Save.initial();data.checkpoint="chapter26_complete";data.flags={"chapter26_complete":true,"ch18_champ_adopted":true,"ch18_trio_unlocked":true}
	var trio:=Trio.new()
	check(trio.configure({"enemy":"Chimera","enemy_sprite":"tremor_chimera","enemy_hp":200,"enemy_attack":15,"lineup":"champ_calysta"},data,"normal"),"Trio configured")
	trio.act("strike");trio.act("strike");trio.act("champ_pounce")
	check(trio.last_actor==T.CHAMP and trio.last_damage==33,"Actual cat technique +3, level 4")
	check(trio.abilities.slots(P.ENEMY).size()==3,"Enemy has three slots")
	# Actual UI, static roster and live combat view. No saves are changed
	# by opening, switching, resizing or closing the ability inspector.
	check(Save.write(data),"Save fixture")
	var love:=Love.new_save()
	love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":97}}
	check(Love.write_save(love),"Love fixture")
	var saved_bytes:=FileAccess.get_file_as_string(Save.PATH)
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	view=SubViewport.new();view.size=Vector2i(650,320);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	await click("BladesPractice");await probe_modal()
	await click("BladesPracticeCalysta");var turn_before:int=opener.practice.turn;await probe_modal()
	check(opener.practice.turn==turn_before,"Practice inspector does not spend")
	await click("BladesGuard")
	check("✦" in button("BladesAbilities").text and "Heroic Resolve" in opener.practice.abilities.feedback(),"Visible ability activation indicator")
	await click("BladesAbilities")
	check(opener.find_child("BladesAbilityFeedback",true,false)!=null,"Triggered ability detail shown")
	await click("BladesAbilityClose")
	await click("BladesPracticeBack")
	await click("BladesPracticeMordred");var round_before:int=opener.trio_battle.round_number;await probe_modal()
	check(opener.trio_battle.round_number==round_before,"Boss inspection does not consume round")
	check(FileAccess.get_file_as_string(Save.PATH)==saved_bytes and FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"No save mutation or Love Beyond changes")
	view.free();await settle()
	print("BLADES PASSIVES: ",actors.size()," player incarnations, ",enemies.size()," combat enemy sprites, ",layouts," inspector layout checks. Failures: ",failures)
	quit(int(failures>0))
