extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const OLD_IDS:=["tremors_crossroads","tremors_aftershock","tremors_parking_echo","tremors_lost_phone","tremors_underpass","tremors_roofline","tremors_alley_whisper","tremors_market_edge","tremors_cliff_echo","tremors_butterfly_pause","tremors_seafront","tremors_school_edge","tremors_cave_echo","tremors_streetlight","tremors_hydra_resonance"]
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
var choices:=0
var ui_pages:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=3):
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
func fixture(index:int=0,level:int=4)->Dictionary:
	var data:=Save.initial()
	data.checkpoint="chapter18_complete"
	data.flags={"grocery_store_resolved":true,"chapter17_complete":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch14_dragon_revealed":true,"ch13_jacket_revealed":true,"ch12_savings_stolen":true}
	data.street_savings_lost=450
	data.day=50;data.deeds=7
	# Cursor may be ahead of completions as declined outings award no XP.
	data.adventures={"seed":12345,"clover":3,"calysta":7,"tremor_cursor":index+30,"tremors":4*(level-4),"tremor_invasion_seed":1}
	while A.invasion_roll(data):data.adventures.tremor_invasion_seed+=1
	return data
func strategy(b:B):
	for i in 90:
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
func page_fit():
	ui_pages+=1
	var rect:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for button in opener.find_children("*","Button",true,false):
		if button.is_visible_in_tree():check(rect.encloses(button.get_global_rect()),"Page fits "+str(view.size)+" "+str(button.name)+" "+str(opener.adventure_event.get("id","")))
	var sprite:=opener.find_child("BladesTremorCreature",true,false)
	check(sprite!=null and sprite.texture!=null,"Unique live creature sprite visible")
	check(rect.encloses(sprite.get_global_rect()),"Creature sprite fits")
	var beat:Dictionary=opener.adventure_lines[opener.adventure_line]
	var expected:=str(beat.get("portrait",""))
	if expected.is_empty():
		expected={"Clover":"clover_dragon_neutral","Calysta":"calysta_jacket_confident","Vyrden":"vyrden_serene"}.get(str(beat.speaker),"")
	var portrait:=opener.find_child("BladesAdventurePortrait",true,false) as TextureRect
	if expected.is_empty():
		check(portrait==null,"Unpictured speaker has no mismatched portrait")
	else:
		check(portrait!=null and portrait.texture!=null and portrait.texture.resource_path.get_file().get_basename()==expected,"Authored Tremor portrait: "+expected)
func finish_intro():
	for i in 18:
		page_fit()
		if enabled("BladesAdventureFight") or enabled("BladesAdventureChoice0") or enabled("BladesAdventureDiscuss"):break
		await click("BladesAdventureNext")
func play_event(e:Dictionary,choice_idx:int,shape:Vector2i):
	view.size=shape
	var index:=-1
	var deck:=A.order(fixture(),"tremors")
	for i in deck.size():
		if deck[i].id==e.id:index=i;break
	var data:=fixture(index,int(e.recommended_level))
	check(index>=0 and Save.write(data),"Fixture "+str(e.id))
	opener.progress=Save.read();opener._go("routines");await settle()
	var rating=opener.find_child("BladesTremorRating",true,false)
	check(rating!=null and A.severity_label(e) in rating.text and str(int(e.recommended_level)) in rating.text,"Live severity label")
	await click("BladesExploreTremors")
	check(opener.adventure_event.id==e.id,"Exact deterministic offering")
	await finish_intro()
	if e.kind=="dialogue":
		check(enabled("BladesAdventureDiscuss"),"Conversation-only event")
		await click("BladesAdventureDiscuss")
	elif e.kind=="choice":
		choices+=1
		await click("BladesAdventureChoice%d" % choice_idx)
		if e.choices[choice_idx].fight:
			check(opener.adventure_phase=="approach","Choice opens pre-combat dialogue")
			await finish_intro()
		else:check(opener.adventure_phase=="resolution","Peaceful choice avoids fight")
	if enabled("BladesAdventureFight"):
		await click("BladesAdventureFight")
		var b:=opener.trio_battle as B
		check(b!=null and b.enemy_texture==e.creature_sprite,"Creature in actual battle")
		var stage=opener.find_child("BladesTrioBattleStage",true,false)
		check(stage!=null and stage.foe!=null,"Unique combat art")
		strategy(b);check(b.success(),"Actual encounter winnable "+e.id)
		opener._render();await settle()
		await click("BladesTrioContinue")
	for i in 20:
		page_fit()
		if enabled("BladesAdventureCollect"):break
		await click("BladesAdventureNext")
	var before:=A.completed(data,"tremors")
	await click("BladesAdventureCollect")
	var saved:=Save.read()
	check(A.completed(saved,"tremors")==before+1 and A.cursor(saved)==A.cursor(data)+1,"One XP award and cursor advance")
	check(not A.available(saved,"tremors") and saved.street_savings==0 and saved.street_savings_lost==450,"Day consumed, no stolen money recovered")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var events:=A.catalog("tremors")
	check(events.size()==30,"30 distinct folklore encounters")
	var ids:Dictionary={};var sprites:Dictionary={};var beasts:Dictionary={};var types:Dictionary={};var severity:Dictionary={};var rizz:=0
	var simulations:=0
	for i in events.size():
		var e:Dictionary=events[i]
		if i<OLD_IDS.size():check(e.id==OLD_IDS[i],"Old record order retained")
		check(not ids.has(e.id) and not sprites.has(e.creature_sprite) and not beasts.has(e.creature),"Each creature and encounter unique")
		ids[e.id]=true;sprites[e.creature_sprite]=true;beasts[e.creature]=true;types[e.kind]=true;severity[e.severity]=true
		check(ResourceLoader.exists("res://assets/blades/practice/"+e.creature_sprite+".png"),"Creature art exists "+e.creature_sprite)
		var explained:=false
		for line in e.intro:
			if line.speaker=="Vyrden":explained=true
			rizz+=line.text.to_lower().count("rizz")
		for line in e.resolution:rizz+=line.text.to_lower().count("rizz")
		for option in e.get("choices",[]):
			for line in option.reply:rizz+=line.text.to_lower().count("rizz")
		check(explained,"Vyrden explains "+e.creature)
		if e.has("battle"):
			for difficulty in B.MODES:
				for lv in [int(e.recommended_level),8]:
					var data:=fixture(i,lv)
					var b:=B.new();check(b.configure(e.battle,data,difficulty),"Battle config "+e.id)
					strategy(b);simulations+=1
					check(b.success(),"Winnable at Lv%d / %s / %s / HP %d" % [lv,difficulty,e.id,b.enemy_hp])
	check(types.size()==3 and severity.size()==5 and rizz>0,"Three activity types, five tiers, modern slang")
	# Reproduce old 15-entry shuffle exactly for legacy saves mid-deck.
	var legacy:=fixture();legacy.adventures={"seed":12345,"tremors":4,"tremor_last_day":3}
	var first:=OLD_IDS.slice(1);var rng:=RandomNumberGenerator.new();rng.seed=12345+1229
	for i in range(first.size()-1,0,-1):
		var j:=rng.randi_range(0,i);var swap:Variant=first[i];first[i]=first[j];first[j]=swap
	first.push_front(OLD_IDS[0])
	var expanded:=A.order(legacy,"tremors")
	for i in 15:check(expanded[i].id==first[i],"Legacy shuffle retained "+str(i))
	check(A.next_event(legacy,"tremors").id==first[4],"Legacy next offer exact")
	check(Save.write(legacy),"Legacy fixture persisted")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":97}}
	check(Love.write_save(love),"Love fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	await open_game(Vector2i(650,320));await click("BladesRoutines")
	check(enabled("BladesTremorPass"),"Pass available")
	var old_xp:=A.xp(Save.read(),"tremors")
	await click("BladesTremorPass")
	check(A.xp(Save.read(),"tremors")==old_xp and A.cursor(Save.read())==5 and not enabled("BladesTremorPass"),"Pass advances cursor once, zero XP, daily lock")
	await open_game(Vector2i(360,640));await click("BladesRoutines")
	check(not enabled("BladesTremorPass") and A.cursor(Save.read())==5,"Pass persisted across reload")
	await click("BladesNextDay")
	check(enabled("BladesExploreTremors") and A.next_event(Save.read(),"tremors").id==first[5],"Next day next deterministic event")
	# All actual events, and both routes of each choice.
	for i in events.size():
		var e:Dictionary=events[i]
		await play_event(e,0,Vector2i(650,320) if i%2==0 else Vector2i(360,640))
		if e.kind=="choice":await play_event(e,1,Vector2i(360,640) if i%2==0 else Vector2i(650,320))
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond save isolated")
	var ledger:=fixture();ledger.adventures={"seed":12345,"clover":3,"calysta":7}
	var seen:Dictionary={}
	for i in 30:
		ledger.day=i+1
		var event:=A.next_event(ledger,"tremors");check(not seen.has(event.id),"No duplicate before whole deck");seen[event.id]=true
		if i%4==0:
			check(A.defer_tremor(ledger,event.id),"Allowed pass")
			check(not A.defer_tremor(ledger,event.id),"Pass cannot duplicate")
		else:
			check(not A.complete(ledger,"tremors",event.id).is_empty(),"Correct reward")
			check(A.complete(ledger,"tremors",event.id).is_empty(),"Reward cannot duplicate")
		check(A.valid_state(ledger),"Expanded ledger valid")
	check(A.cursor(ledger)==30 and A.completed(ledger,"tremors")==22,"Passed threats don't award XP")
	for who in B.TEAM:check(A.xp(ledger,who)==550,"Equal rewards "+who)
	print("FOLKLORE: ",events.size()," creatures • ",choices," choice routes • ",ui_pages," live dialogue layouts • ",simulations," difficulty/level battle checks • ",failures," failures")
	view.free();quit(int(failures>0))
