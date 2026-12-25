extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const A:=preload("res://scripts/blades/adventures.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
var layouts:=0
func _initialize():run.call_deferred()
func check(ok:bool,why:String):
	if not ok:failures+=1;push_error(why)
func frames(n:=4):
	for i in n:await process_frame
func click(name_:String):
	var b:=game.find_child(name_,true,false) as Button
	check(b!=null and not b.disabled,"Available button "+name_)
	if b==null or b.disabled:return
	b.pressed.emit();await frames()
func fits():
	var rect:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	layouts+=1
	check(opener.find_children("*","ScrollContainer",true,false).is_empty(),"No scrolling")
	for control in opener.find_children("*","Control",true,false):
		if not control.is_visible_in_tree():continue
		if control is Button or control is Label or control.name=="BladesJournalSketch":
			check(rect.encloses(control.get_global_rect()),"Journal fits %s / %s / %s" % [view.size,opener.mode,control.name])
func fixture()->Dictionary:
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"grocery_store_resolved":true,"ch18_trio_unlocked":true,"chapter18_complete":true}
	d.adventures={"seed":12345,"tremor_invasion_seed":1}
	while A.invasion_roll(d):d.adventures.tremor_invasion_seed+=1
	return d
func open_game(shape:Vector2i):
	if is_instance_valid(view):view.free();await frames()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await frames(8)
	opener=game.find_child("BladesOpening",true,false)
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	check(J.catalog().size()==36,"Thirty regular species, rare Tarasque, Hydra, Champ and three investigation species")
	var art_hashes:Dictionary={}
	var missing_art:=0
	for e in J.catalog():
		check(not str(e.lore).is_empty(),"Existing Vyrden lore "+e.key)
		for author in J.AUTHORS:
			check(not J.note(e.key,author).is_empty(),"Character note "+e.key+"/"+author)
			var path:=J.image_path(e.key,author)
			if ResourceLoader.exists(path):
				var texture:Texture2D=load(path)
				if texture!=null:
					check(texture.get_width()>=120 and texture.get_height()>=120,"Readable illustration "+path)
					var digest:=FileAccess.get_sha256(path)
					check(not art_hashes.has(digest),"Unique illustration "+path)
					art_hashes[digest]=true
				else:missing_art+=1
			else:missing_art+=1
	check(missing_art==0,"All 108 artist-specific illustrations imported; missing "+str(missing_art))
	var data:=fixture()
	var story_only:=J.entries(data,A.order(data,"tremors"))
	check(story_only.size()==2 and story_only.has(J.HYDRA) and story_only.has(J.CHAMP),"Existing Chapter 18 save unlocks Hydra and adopted Champ")
	var earlier:=Save.initial();earlier.checkpoint="chapter12_complete"
	check(J.entries(earlier,[]).is_empty(),"Story entries remain hidden before encounter")
	earlier.checkpoint="ch14_duet"
	check(J.entries(earlier,[]).has(J.HYDRA) and not J.entries(earlier,[]).has(J.CHAMP),"Hydra available when encountered, Champ hidden")
	earlier.checkpoint="ch18_tremor"
	check(J.entries(earlier,[])[J.CHAMP].outcome=="observed","Champ sighting prior to adoption")
	var first:=A.next_event(data,"tremors")
	check(A.complete(data,"tremors","invalid").is_empty() and not data.has("field_journal"),"Wrong event does not record")
	check(A.defer_tremor(data,first.id),"Pass day")
	check(J.entries(data,A.order(data,"tremors")).size()==2 and not J.entries(data,A.order(data,"tremors")).has(first.creature_sprite),"Passed outing not recorded")
	data.day+=1
	var offered:=A.next_event(data,"tremors")
	var xp_before:=A.xp(data,"tremors")
	check(A.observe_tremor(data,offered.id),"Creature observed")
	check(data.field_journal.has(offered.creature_sprite) and data.field_journal[offered.creature_sprite].outcome=="observed","Sighting immediately unlocks all three drawings")
	check(A.xp(data,"tremors")==xp_before and A.available(data,"tremors"),"Sighting is not a completed outing")
	check(not A.observe_tremor(data,offered.id),"Repeated same-day observation does not duplicate")
	check(Save.write(data) and Save.read().field_journal.has(offered.creature_sprite),"Sighting survives retreat/reload")
	var reward:=A.complete(data,"tremors",offered.id)
	check(reward.xp==25 and reward.journal_discovered.is_empty(),"Completion upgrades existing sighting without a second entry or XP bonus")
	check(A.complete(data,"tremors",offered.id).is_empty(),"Double-click cannot record")
	check(int(data.field_journal[offered.creature_sprite].visits)==1,"One sighting")
	check(Save.write(data),"Journal persists")
	var loaded:=Save.read()
	var saved_entry:Dictionary=loaded.get("field_journal",{}).get(offered.creature_sprite,{})
	check(int(saved_entry.get("visits",0))==1 and int(saved_entry.get("first_day",0))==int(data.day) and str(saved_entry.get("outcome",""))=="completed","Reload retains collected entry")
	# Legacy migration respects the deterministic deck and never attributes passes.
	var legacy:=fixture();legacy.day=40;legacy.adventures.tremors=4
	var before:=legacy.duplicate(true)
	check(J.entries(legacy,A.order(legacy,"tremors")).size()==6 and legacy==before,"Old no-skip save reconstructed read-only")
	legacy.adventures.tremor_cursor=5
	check(J.entries(legacy,A.order(legacy,"tremors")).size()==2,"Old ambiguous passes do not reveal species")
	legacy.adventures.tremor_invasion_wins=1
	check(J.entries(legacy,A.order(legacy,"tremors")).has(J.TARASQUE),"Verified prior invasion win credited")
	# Only actual rare roll enables Tarasque observation.
	var rare:=fixture()
	while not A.invasion_roll(rare):rare.adventures.tremor_invasion_seed+=1
	var event:=A.next_event(rare,"tremors")
	var rare_seen:=rare.duplicate(true)
	check(A.observe_tremor(rare_seen,event.id),"Normal creature observed before invasion")
	check(A.observe_tremor(rare_seen,event.id,true),"Rare creature observed immediately")
	check(rare_seen.field_journal[J.TARASQUE].outcome=="observed" and A.xp(rare_seen,"tremors")==0,"Invasion sighting without reward")
	var seen_reward:=A.complete(rare_seen,"tremors",event.id,false,true)
	check(seen_reward.xp==25 and rare_seen.field_journal[J.TARASQUE].outcome=="observed","Observed invader, no bonus when not repelled")
	var won:=A.complete(rare,"tremors",event.id,true,true)
	check(won.xp==50 and rare.field_journal[J.TARASQUE].outcome=="repelled" and rare.field_journal[event.creature_sprite].outcome=="observed","Rare reward and both observed, no false normal victory")
	check(J.valid_state(rare),"Valid rare ledger")
	var corrupted:=rare.duplicate(true);corrupted.field_journal[J.TARASQUE].visits=-1
	check(not J.valid_state(corrupted),"Reject malformed journal")
	# Complete a full deck through the exact reward API, no duplicates even
	# after the second pass. This fixture then tests every illustrated entry.
	var all:=fixture()
	for i in 31:
		all.day=i+1
		var next:=A.next_event(all,"tremors")
		check(not A.complete(all,"tremors",next.id).is_empty(),"Complete "+next.id)
	check(all.field_journal.size()==32 and int(all.field_journal[first.creature_sprite].visits)==2,"Full deck and repeat count")
	all.field_journal[J.TARASQUE]={"visits":1,"first_day":1,"last_day":31,"outcome":"repelled"}
	for key in ["folklore_nurikabe","folklore_baobhan_sith","folklore_afanc"]:
		check(J.observe(all,A.order(all,"tremors"),key),"Observe actual optional case specimen "+key)
		check(J.resolve_case(all,A.order(all,"tremors"),key),"Resolve case specimen "+key)
	check(Save.write(all),"Complete journal fixture")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":97}}
	check(Love.write_save(love),"Love save fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var bytes:=FileAccess.get_file_as_string(Save.PATH)
	# Actual campaign menu route; every author page and lore readable without
	# scrolling on three device shapes. No read-only interaction writes saves.
	await open_game(Vector2i(650,320));await click("BladesRoutines");await click("BladesFieldJournal");fits()
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await frames()
		for i in J.catalog().size():
			opener.journal_page=int(i/opener._journal_cards_per_page())
			opener._go("field_journal");await frames()
			fits()
			await click("BladesJournalCard_"+str(i))
			fits()
			for author in J.AUTHORS:
				if author!="calysta":await click("BladesJournalArtist_"+author)
				var sketch=opener.find_child("BladesJournalSketch",true,false)
				check(sketch!=null and sketch.texture!=null,"Actual artist picture shown "+str(i)+"/"+author)
				fits()
			await click("BladesJournalLoreToggle");fits()
			var lore=opener.find_child("BladesJournalLore",true,false)
			check(lore!=null and not lore.text.is_empty(),"Actual lore displayed")
			await click("BladesJournalEntryBack")
	check(FileAccess.get_file_as_string(Save.PATH)==bytes,"Journal browsing never writes")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond untouched")
	# Fresh save: unknown card reveals no name, clicking cannot open it.
	var fresh:=fixture();check(Save.write(fresh),"Fresh save")
	await open_game(Vector2i(360,640));await click("BladesRoutines");await click("BladesFieldJournal")
	var unknown=game.find_child("BladesJournalCard_0",true,false) as Button
	check(unknown!=null and unknown.disabled and "???" in unknown.text and not "Griffin" in unknown.text,"Undiscovered entry is spoiler-free")
	await click("BladesJournalBack")
	await click("BladesExploreTremors")
	check(Save.read().field_journal.has(first.creature_sprite) and Save.read().field_journal[first.creature_sprite].outcome=="observed","Real sighting unlocks immediately before any fight/reward")
	opener._leave_adventure();await frames()
	await click("BladesFieldJournal");await click("BladesJournalCard_0")
	check(opener.journal_key==first.creature_sprite,"Retreat keeps unlocked specimen")
	await click("BladesJournalEntryBack");await click("BladesJournalBack")
	await click("BladesExploreTremors")
	check(int(Save.read().field_journal[first.creature_sprite].visits)==1,"Reopening same day not farmable")
	for i in 12:
		if game.find_child("BladesAdventureChoice0",true,false)!=null:break
		await click("BladesAdventureNext")
	await click("BladesAdventureChoice0")
	for i in 12:
		if game.find_child("BladesAdventureCollect",true,false)!=null:break
		await click("BladesAdventureNext")
	await click("BladesAdventureCollect")
	check(Save.read().field_journal.has(first.creature_sprite),"Real adventure writes journal")
	await click("BladesFieldJournal");await click("BladesJournalCard_0")
	check(opener.journal_key==first.creature_sprite,"Real discovery visible immediately")
	view.free();await frames()
	print("BLADES FIELD JOURNAL: ",art_hashes.size()," distinct artwork files, ",layouts," responsive journal checks, migration, skip, repeat, invasion, save isolation. Failures: ",failures)
	quit(int(failures>0))
