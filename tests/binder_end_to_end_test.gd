extends SceneTree

const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/tremor_binder.gd")
const J:=preload("res://scripts/blades/field_journal.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0

func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func frames(n:=3):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func available(id:String)->bool:
	var b:=button(id)
	return b!=null and not b.disabled
func click(id:String):
	check(available(id),"Available button "+id+" in "+str(opener.mode))
	if available(id):button(id).pressed.emit();await frames()
func open_game(shape:=Vector2i(1280,720)):
	if is_instance_valid(view):view.free();await frames()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await frames(6)
	opener=game.find_child("BladesOpening",true,false)
	game.save_data.settings.difficulty="story"
	await frames()
func dialogue():
	for i in 20:
		if opener.mode!="binder_dialogue":break
		await click("BladesBinderDialogueNext")
func adventure_lines():
	for i in 30:
		if not available("BladesAdventureNext"):break
		await click("BladesAdventureNext")

# Fixture jumps past repetitive routine days, but all actual capture and
# chapter/shrine/award transitions are performed via the real UI.
func offered_fixture(d:Dictionary,key:String,require_roll:=true)->Dictionary:
	var out:=d.duplicate(true);out.day=int(d.day)+1
	out.adventures.tremors=20
	out.adventures.erase("tremor_last_day")
	out.tremor_lineup="binder_vyrden"
	for seed in range(1,100):
		out.adventures.seed=seed
		for pos in range(20,50):
			out.adventures.tremor_cursor=pos
			var event:=A.next_event(out,"tremors")
			if str(event.creature_sprite)!=key:continue
			var rng:=RandomNumberGenerator.new()
			rng.seed=seed+pos*1000003+int(hash(key))*31+104729
			if require_roll and rng.randi_range(1,100)>25:continue
			out.adventures.tremor_invasion_seed=1
			while A.invasion_roll(out):out.adventures.tremor_invasion_seed+=1
			return out
	return {}

func ordinary_species_routes(d:Dictionary,advanced:bool):
	for event in A.catalog("tremors"):
		var key:=str(event.creature_sprite)
		var spec:=event.get("battle",{}) as Dictionary
		if spec.is_empty():
			check(B.species(key).is_empty(),"No forced capture of peaceful creature "+key)
			continue
		var fight_possible:bool=event.kind=="combat"
		for choice in event.get("choices",[]):
			if choice.fight:fight_possible=true
		check(fight_possible,"Actual encounter path exists "+key)
		var engine:=Trio.new();var record:=spec.duplicate(true);record.lineup="binder_vyrden"
		check(engine.configure(record,d,"story"),"Real encounter model accepts Binder lineup "+key)
		engine.enemy_hp=maxi(1,int(engine.enemy_max*.2))
		check((engine.binding_chance()>0)==((advanced or event.severity!="critical") and key!=B.companion(d)),"Battle eligibility matches seal gate "+key)
		var training:=Trio.new()
		check(training.configure(record,d,"story",true) and training.binding_chance()==0,"No practice capture "+key)

func enter_outing(fight:bool):
	await click("BladesRoutines");await click("BladesExploreTremors")
	await adventure_lines()
	if opener.adventure_event.kind=="choice":
		var opts:Array=opener.adventure_event.choices
		var ix:=-1
		for i in opts.size():
			if bool(opts[i].fight)==fight:ix=i;break
		check(ix>=0,"Requested choice branch exists")
		if ix<0:return
		await click("BladesAdventureChoice"+str(ix))
		await adventure_lines()
	if fight:await click("BladesAdventureFight")
	else:
		check(opener.mode=="adventure","Peaceful choice does not enter combat.")
		if available("BladesAdventureDiscuss"):await click("BladesAdventureDiscuss")
		await adventure_lines();await click("BladesAdventureCollect")

func move(id:String):
	await click("BladesTrioMoves")
	await click("BladesTrioMove_"+id)

# Actual visible buttons only; inspect runtime to choose a legal action.
func combat(seal:bool,stop_for_binding:bool):
	for i in 100:
		if opener.mode!="trio_battle":break
		var b:Trio=opener.trio_battle
		if b==null or b.finished():break
		var who:=b.actor()
		if who==B.BINDER:
			if seal and available("BladesBinderSeal"):await click("BladesBinderSeal")
			elif not seal and available("BladesTrioBind"):await click("BladesTrioBind")
			elif not b.binder_observed:await move("binder_observe")
			else:
				var best:=""
				var power:=0
				for candidate in b.members[who].moves:
					var info:=b.move_definition(candidate)
					if b.unavailable(candidate).is_empty() and int(info.damage)>power:best=candidate;power=int(info.damage)
				if not best.is_empty() and (seal or not stop_for_binding):await move(best)
				elif b.unavailable("binder_command").is_empty():await move("binder_command")
				else:await click("BladesTrioGuard")
		else:
			# Use actual empowered form and its strongest available move,
			# without killing a potential bind before the Binder acts.
			if not seal and stop_for_binding and float(b.enemy_hp)/b.enemy_max<.23:
				await click("BladesTrioGuard");continue
			if b.can_activate():await click("BladesTrioActivate");continue
			var best:=""
			var power:=T.basic_damage(who,int(b.members[who].active)>0)
			for candidate in b.members[who].moves:
				var info:=b.move_definition(candidate)
				if b.unavailable(candidate).is_empty() and int(info.damage)>power:best=candidate;power=int(info.damage)
			if not best.is_empty():await move(best)
			else:await click("BladesTrioStrike")
		if opener.mode=="binder_binding":return

func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"grocery_store_resolved":true,"ch18_trio_unlocked":true,"chapter18_complete":true}
	d.adventures={"seed":12345,"tremors":3,"tremor_cursor":3,"tremor_invasion_seed":1};d.day=4
	check(B.recruit_progress(d)==5,"Legacy three completed missions and two story entries, five distinct.")
	check(Save.write(d),"Write recruitment fixture.")
	await open_game()
	await click("BladesRoutines");await click("BladesBinderResearch");await click("BladesBinderMeet");await dialogue()
	check(not B.recruited(Save.read()) and Save.read().flags.get("binder_met",false),"Meet after three completed missions without requiring six.")
	await click("BladesBinderBack");await click("BladesExploreTremors")
	check(B.recruit_progress(Save.read())==6,"Real sixth sighting counts before resolving encounter.")
	await click("BladesAdventureBack");await click("BladesBinderResearch");await click("BladesBinderMeet");await dialogue()
	check(B.recruited(Save.read()) and B.companion(Save.read()).is_empty(),"Recruitment persists and starts with no companion.")
	await click("BladesBinderParty");await click("BladesLineup_binder_vyrden")
	check(Trio.selected_lineup(Save.read())=="binder_vyrden","Choose Binder without a creature.")
	d=Save.read();ordinary_species_routes(d,false)
	# First live capture from an actual offered moderate combat event.
	d=offered_fixture(d,"tremor_amphisbaena")
	check(not d.is_empty() and Save.write(d),"Deterministic first capture fixture.")
	await open_game()
	await enter_outing(true)
	check(opener.mode=="trio_battle" and opener.trio_battle.binder_species_key=="","Unbound Binder enters real combat.")
	await combat(false,true)
	check(opener.mode=="binder_binding" and B.companion(Save.read()).is_empty(),"Successful tag awaits confirmation, no premature companion.")
	if opener.mode!="binder_binding":quit(1);return
	await click("BladesBinderConfirm")
	check(B.companion(Save.read())=="tremor_amphisbaena","First confirmed companion persists.")
	await click("BladesTrioContinue");await adventure_lines();await click("BladesAdventureCollect")
	# Peaceful branch in an actually combat-capable choice event remains peaceful.
	d=offered_fixture(Save.read(),"tremor_kappa",false);check(Save.write(d),"Choice branch fixture.")
	await open_game();await enter_outing(false)
	check(B.companion(Save.read())=="tremor_amphisbaena","Peaceful branch never forces replacement.")
	# Same species, next independently offered encounter, fight choice.
	d=offered_fixture(Save.read(),"tremor_kappa");check(Save.write(d),"Replacement candidate fixture.")
	await open_game();await enter_outing(true);await combat(false,true)
	check(opener.mode=="binder_binding","Fight choice offers legal binding.")
	if opener.mode!="binder_binding":quit(1);return
	await click("BladesBinderDecline")
	check(B.companion(Save.read())=="tremor_amphisbaena","Decline keeps prior creature exactly.")
	# Resume from disk; abandoned battle can never silently replace creature.
	await open_game();check(B.companion(opener.progress)=="tremor_amphisbaena","Reload retains exactly one creature.")
	await enter_outing(true);await combat(false,true)
	if opener.mode!="binder_binding":check(false,"Deterministic retry reaches same pending future.");quit(1);return
	await click("BladesBinderConfirm")
	check(B.companion(Save.read())=="tremor_kappa","Confirmation releases original and saves exactly one replacement.")
	await click("BladesTrioContinue");await adventure_lines();await click("BladesAdventureCollect")
	# Fast-forward the other normal sightings; then actual research and shrine UI.
	d=Save.read()
	for key in B.ORIGINAL_NORMAL:J.observe(d,A.order(d,"tremors"),key)
	check(B.journal_progress(d)==32 and B.research_available(d) and Save.write(d),"Ready for guaranteed rare sighting.")
	await open_game(Vector2i(818,370))
	await click("BladesRoutines");await click("BladesBinderResearch")
	var old_adventures:Dictionary=Save.read().adventures.duplicate(true)
	await click("BladesBinderTarasqueResearch")
	var sighting:=game.find_child("BladesBinderTarasqueSighting",true,false) as TextureRect
	check(sighting!=null and sighting.texture!=null,"Research shows a visible Tarasque sighting.")
	await dialogue()
	check(B.journal_progress(Save.read())==33 and Save.read().adventures==old_adventures,"Research fills journal but grants no combat reward.")
	await click("BladesBinderShrine")
	for index in 3:
		await click("BladesBinderClue"+str(index));await dialogue()
		check(B.state(Save.read()).shrine_clues==index+1,"Clue persists through actual confirmation.")
	await click("BladesBinderShrineFight");await dialogue()
	check(opener.mode=="trio_battle","First Bound starts through real shrine UI.")
	await combat(true,false)
	check(opener.trio_battle!=null and opener.trio_battle.success() and opener.trio_battle.first_bound_sealed,"First Bound sealed via actual skill, not killed.")
	if not available("BladesTrioContinue"):quit(1);return
	await click("BladesTrioContinue");await dialogue()
	check(B.state(Save.read()).seal and B.eligible(Save.read(),"tremor_chimera"),"Seal reward and critical unlock persist.")
	ordinary_species_routes(Save.read(),true)
	var saved:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesBinderArchive")
	await click("BladesBinderReplayRecruit");await dialogue()
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Recruit replay cannot grant duplicate reward.")
	await click("BladesBinderReplayEnding");await dialogue()
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Ending replay read-only.")
	await click("BladesBinderReplayFirstBound");await dialogue()
	await combat(true,false)
	check(opener.trio_battle!=null and opener.trio_battle.success(),"Actual archive boss replay can be sealed.")
	if available("BladesTrioContinue"):await click("BladesTrioContinue");await dialogue()
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Archive boss replay cannot alter rewards, XP, journal or companion.")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_before,"Love Beyond unchanged throughout.")
	print("BINDER E2E: recruitment, actual binding, fight/peace choices, confirmation, reload, research, shrine and replay, failures ",failures)
	quit(0 if failures==0 else 1)
