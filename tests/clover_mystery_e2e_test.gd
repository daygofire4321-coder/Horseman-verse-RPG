extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const M:=preload("res://scripts/blades/clover_mystery.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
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
	game.save_data.settings.difficulty="story";await frames()
func layout(label:String):
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for item in opener.find_children("*","Button",true,false):
		if item.is_visible_in_tree():
			check(bounds.encloses(item.get_global_rect()),"Layout "+label+" "+str(item.name)+" "+str(item.get_global_rect()))
func dialogue():
	for i in 30:
		if opener.mode!="clover_mystery_dialogue":break
		layout("dialogue")
		await click("BladesMysteryNext")
func open_case():
	await click("BladesRoutines");await click("BladesInvestigations");await click("BladesInvestigationCloverMystery")
func twins():
	var a:=opener.find_child("BladesMysteryPortraitA",true,false) as TextureRect
	var b:=opener.find_child("BladesMysteryPortraitB",true,false) as TextureRect
	check(a!=null and b!=null and a.texture!=null and a.texture==b.texture,"Identical portraits, no identity leak")
func question(i:int):
	for j in 4:
		if button("BladesMysteryQuestion_"+str(i))!=null:break
		if available("BladesMysteryNextQuestions"):await click("BladesMysteryNextQuestions")
		else:await click("BladesMysteryPrev")
	await click("BladesMysteryQuestion_"+str(i));await dialogue()
func combat()->bool:
	for i in 170:
		if opener.mode!="trio_battle" or opener.trio_battle==null:break
		var b:Trio=opener.trio_battle
		if b.finished():return b.success()
		if b.vault_profile=="gilded_poltergeist":
			var target:="core"
			for key in ["blade","amulet","helm"]:
				if key in b.vault_targets():target=key;break
			if b.vault_target!=target:await click("BladesVaultTarget_"+target)
		var who:=b.actor()
		if b.can_activate():
			await click("BladesTrioActivate");continue
		var best:="";var power:=T.basic_damage(who,int(b.members[who].active)>0)
		for id in b.members[who].moves:
			var move:=b.move_definition(id)
			if b.unavailable(id).is_empty() and int(move.damage)>power:best=id;power=int(move.damage)
		# A targeted low-health ally can protect themself without wasting
		# the other two teammates' damage output.
		if float(b.members[who].hp)/float(b.members[who].max_hp)<.30 and b.planned_target==who and not b.wide_round():
			await click("BladesTrioGuard")
		elif not best.is_empty():
			await click("BladesTrioMoves");await click("BladesTrioMove_"+best)
		else:await click("BladesTrioStrike")
	return opener.trio_battle!=null and opener.trio_battle.success()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true}
	d.adventures={"seed":12345,"tremors":2,"tremor_cursor":2,"tremor_invasion_seed":1};d.day=20;d.street_savings=0;d.street_savings_lost=400
	check(Save.write(d),"Old save with trio and two outings")
	await open_game(Vector2i(818,320));await click("BladesRoutines");await click("BladesInvestigations")
	check(not available("BladesInvestigationCloverMystery"),"Available only after third completed Tremor")
	d.adventures.tremors=3;d.adventures.tremor_cursor=3
	check(Save.write(d),"Third Tremor fixture")
	await open_game(Vector2i(818,320));await open_case()
	layout("entry")
	await click("BladesMysteryAccept");await dialogue()
	check(M.state(Save.read()).accepted,"Accepted persisted")
	await click("BladesMysteryClue_1");await dialogue()
	check(M.state(Save.read()).clues==[1],"Optional clue persisted")
	await click("BladesMysteryConfront");await dialogue();twins();layout("interrogation landscape")
	check(M.state(Save.read()).confronted,"Confront without all clues")
	await question(0)
	var starting_side:=int(M.state(Save.read()).real_side)
	await open_game(Vector2i(390,700));await open_case();twins();layout("interrogation portrait")
	check(M.state(Save.read()).real_side==starting_side and M.state(Save.read()).questions==[0],"Cold reload preserves real identity and questions")
	for i in range(1,7):await question(i)
	check(M.state(Save.read()).questions.size()==7,"All questions asked")
	await click("BladesMysteryEvidence");await dialogue()
	for i in 3:await click("BladesMysteryHint");await dialogue()
	check(M.state(Save.read()).hints==3 and not available("BladesMysteryHint"),"Finite hint sequence")
	# Accuse the real Clover; even backing out of the revealed response must
	# preserve the original deduction. This avoids retrying a known outcome.
	await click("BladesMysteryAccuse_"+str(starting_side))
	check(M.state(Save.read()).accusation==starting_side and M.duel_pending(Save.read()),"Accusation committed before feedback")
	await click("BladesMysteryDialogueBack")
	var upgraded:=Save.read();upgraded.adventures.tremors=20;upgraded.adventures.tremor_cursor=20
	check(Save.write(upgraded),"Later progression retains case")
	await open_game(Vector2i(818,320));await open_case()
	layout("duel choice")
	await click("BladesMysteryDuel")
	check(opener.mode=="trio_battle" and opener.trio_battle.party==[T.JACKET,T.VYRDEN],"Real Calysta and Vyrden duo")
	if opener.mode!="trio_battle":quit(1);return
	layout("duel battle")
	var won:=await combat();check(won,"Controlled duel win through real controls")
	if not won:quit(1);return
	await click("BladesMysteryEndDuel")
	check(M.state(Save.read()).duel_result=="win" and not M.duel_pending(Save.read()),"Duel resolution persisted")
	await click("BladesMysteryFight");await dialogue()
	check(opener.mode=="trio_battle" and opener.trio_battle.party==Trio.TEAM,"Real Clover returns to final party")
	if opener.mode!="trio_battle":quit(1);return
	layout("boss battle")
	won=await combat();check(won,"Doppelganger defeated")
	if not won:quit(1);return
	await click("BladesTrioContinue")
	check(M.state(Save.read()).won and M.reward_ids(Save.read()).is_empty(),"Reward not granted before conclusion")
	await open_game(Vector2i(1280,720));await open_case()
	await click("BladesMysteryClaim");await dialogue()
	check(M.state(Save.read()).completed and M.REWARD_ID in V.owned_items(Save.read()),"Unique mirror earned")
	check(opener._vault_item_icon(M.REWARD_ID)!=null,"Actual unique mirror art")
	await click("BladesMysteryBack");await click("BladesInvestigationGear")
	await click("BladesVaultSlot_ward");await click("BladesVaultEquip_"+M.REWARD_ID)
	check(V.equipped(Save.read(),T.DRAGON).any(func(item):return item.id==M.REWARD_ID),"Mirror equipped via real menu")
	await open_game(Vector2i(818,320));await click("BladesPractice");await click("BladesSpecialQuests")
	layout("extras archive")
	var saved:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesMysteryArchiveReplay");await click("BladesMysteryAccept");await dialogue()
	await click("BladesMysteryConfront");await dialogue();twins()
	# Correct immediately, no mandatory clues or questions.
	var replay_side:=int(M.state(opener.mystery_replay_data).real_side)
	await click("BladesMysteryAccuse_"+str(1-replay_side));await dialogue()
	check(M.is_correct(opener.mystery_replay_data) and not M.duel_pending(opener.mystery_replay_data),"Correct early accusation on full replay")
	await click("BladesMysteryFight");await dialogue()
	won=await combat();check(won,"Replay boss won")
	if not won:quit(1);return
	await click("BladesTrioContinue");await click("BladesMysteryClaim");await dialogue()
	check(M.state(opener.mystery_replay_data).completed,"Replay completed")
	await click("BladesMysteryBack")
	check(opener.mode=="clover_mystery_archive" and FileAccess.get_file_as_string(Save.PATH)==saved,"Replay leaves save byte-identical, returns to archive")
	# A deliberately lost sparring replay must still reveal the impostor.
	await click("BladesMysteryArchiveReplay");await click("BladesMysteryAccept");await dialogue()
	await click("BladesMysteryConfront");await dialogue()
	replay_side=int(M.state(opener.mystery_replay_data).real_side)
	await click("BladesMysteryAccuse_"+str(replay_side));await dialogue()
	await click("BladesMysteryDuel")
	for turn in 240:
		if opener.trio_battle==null or opener.trio_battle.finished():break
		await click("BladesTrioGuard")
	check(opener.trio_battle!=null and opener.trio_battle.finished() and not opener.trio_battle.success(),"Actual duel defeat is nonlethal")
	if opener.trio_battle!=null and opener.trio_battle.finished():
		await click("BladesMysteryEndDuel")
		check(M.state(opener.mystery_replay_data).duel_result=="loss" and available("BladesMysteryFight"),"Loss continues to final boss")
	await click("BladesMysteryBack")
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Wrong replay loss leaves save byte-identical")
	check(int(Save.read().day)==20 and A.completed(Save.read(),"tremors")==20 and int(Save.read().street_savings_lost)==400,"No unrelated progression")
	check(love_before==FileAccess.get_file_as_string(Love.SAVE_PATH),"Love Beyond isolated")
	print("CLOVER MYSTERY E2E: identical portraits, optional evidence, all questions, three hints, save reload, actual duo and boss, reward equip, early correct full replay, three layouts. Failures: ",failures)
	quit(int(failures>0))
