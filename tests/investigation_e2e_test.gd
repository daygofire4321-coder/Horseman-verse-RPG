extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const I:=preload("res://scripts/blades/special_investigations.gd")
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
func dialogue():
	for i in 30:
		if opener.mode!="investigation_dialogue":break
		await click("BladesInvestigationNext")
func board():
	await click("BladesRoutines");await click("BladesInvestigations")
func open_case(id:String):
	await click("BladesInvestigation_"+id)
func layout(label:String):
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for item in opener.find_children("*","Button",true,false):
		if item.is_visible_in_tree() and not str(item.name).begins_with("BladesTrioMove"):
			check(bounds.encloses(item.get_global_rect()),"Layout "+label+" "+str(item.name)+" "+str(item.get_global_rect()))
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
	d.adventures={"seed":12345,"tremors":0,"tremor_cursor":0,"tremor_invasion_seed":1};d.day=20;d.street_savings=0;d.street_savings_lost=400
	check(Save.write(d),"Old save with trio and no investigations")
	await open_game(Vector2i(818,320));await board()
	layout("board locked")
	for id in I.IDS:check(button("BladesInvestigation_"+id)!=null and not available("BladesInvestigation_"+id),"Locked before completed Tremors "+id)
	d.adventures.tremors=20;d.adventures.tremor_cursor=20
	check(Save.write(d),"Later progression fixture")
	await open_game();await board()
	for i in I.IDS.size():
		var id:String=I.IDS[i]
		var rec:=I.record(id)
		await open_case(id)
		await click("BladesInvestigationAccept")
		if i==0:
			await click("BladesInvestigationDialogueBack")
			check(not I.state(Save.read(),id).accepted,"Back does not accept")
			await click("BladesInvestigationAccept")
		await dialogue()
		check(I.state(Save.read(),id).accepted,"Accept persisted "+id)
		for n in [1,0,2]:
			await click("BladesInvestigationClue_"+str(n));await dialogue()
			check(n in I.state(Save.read(),id).clues,"Clue persisted "+id)
			if i==0 and n==1:
				await open_game(Vector2i(390,700));await board();await open_case(id);layout("reload clue")
		await click("BladesInvestigationChoice_"+str(i%2));await dialogue()
		check(int(I.state(Save.read(),id).choice)==i%2,"Choice persisted "+id)
		await click("BladesInvestigationFight");await dialogue()
		check(opener.mode=="trio_battle" and opener.trio_battle.vault_profile=="investigation_"+id,"Actual boss opened "+id)
		if opener.mode!="trio_battle":quit(1);return
		if i==0:
			var before:=FileAccess.get_file_as_string(Save.PATH)
			await click("BladesTrioLeave")
			check(FileAccess.get_file_as_string(Save.PATH)==before,"Withdraw no save writes")
			await click("BladesInvestigationFight");await dialogue()
		var won:=await combat();check(won,"Actual boss win "+id)
		if not won:quit(1);return
		await click("BladesTrioContinue")
		check(I.state(Save.read(),id).won and not I.state(Save.read(),id).completed,"Victory saved but no duplicate claim "+id)
		if i==1:
			await open_game(Vector2i(818,320));await board();await open_case(id);layout("claim checkpoint")
		await click("BladesInvestigationClaim");await dialogue()
		check(I.state(Save.read(),id).completed and rec.reward_id in I.reward_ids(Save.read()),"Unique reward "+id)
		check(opener.underlay.texture!=null and opener.underlay.texture.resource_path.contains(rec.location),"Actual case backdrop "+id)
		check(opener._vault_item_icon(rec.reward_id)!=null,"Unique reward icon "+id)
		layout("solved "+id)
		await click("BladesInvestigationCaseBack")
	# Gear available before the merchant invitation is accepted.
	check(V.owned_items(Save.read()).size()==5 and not V.shop_unlocked(Save.read()),"Five unique earned items independent of merchant")
	await click("BladesInvestigationGear");layout("gear")
	await click("BladesVaultSlot_relic");layout("relic menu")
	await click("BladesVaultEquip_midnight_ticket")
	check(V.equipped(Save.read(),T.DRAGON).any(func(item):return item.id=="midnight_ticket"),"Reward equipped")
	await click("BladesVaultGearBack")
	check(opener.mode=="investigations","Equipment returns to cases")
	var saved:=FileAccess.get_file_as_string(Save.PATH)
	await open_case("midnight_express");await click("BladesInvestigationReplay")
	var replay_won:=await combat()
	check(replay_won,"Archive boss playable")
	if replay_won:await click("BladesTrioContinue")
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Replay no save writes")
	check(I.reward_ids(Save.read()).size()==5 and int(Save.read().day)==20 and A.completed(Save.read(),"tremors")==20 and int(Save.read().street_savings_lost)==400,"No repeated rewards or unrelated progression")
	check(love_before==FileAccess.get_file_as_string(Love.SAVE_PATH),"Love Beyond isolated")
	print("SPECIAL INVESTIGATIONS E2E: five cases, clue and choice cold reload, withdraw, wins and claim, art, mobile, gear, replay, save isolation. Failures ",failures)
	quit(int(failures>0))
