extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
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
		if opener.mode!="vault_dialogue":break
		await click("BladesVaultDialogueNext")
func adventure_lines():
	for i in 30:
		if not available("BladesAdventureNext"):break
		await click("BladesAdventureNext")
func enter_vault():
	await click("BladesRoutines");await click("BladesVaultEntry")
func choose_hero(who:String):
	var option:=game.find_child("BladesVaultFighter",true,false) as OptionButton
	check(option!=null,"Equipment fighter selector")
	if option==null:return
	var index:int=-1
	for i in option.item_count:
		if option.get_item_text(i)==T.display_name(who):index=i;break
	check(index>=0,"Selectable unlocked fighter "+who)
	if index>=0:option.select(index);option.item_selected.emit(index);await frames()

# Find an actual deterministic dialogue outing for the mark transaction.
func peaceful_fixture(d:Dictionary)->Dictionary:
	var out:=d.duplicate(true);out.day=int(d.day)+1
	out.adventures.erase("tremor_last_day")
	var minimum:=int(out.adventures.tremors)
	for cursor in range(minimum,minimum+30):
		out.adventures.tremor_cursor=cursor
		var event:=A.next_event(out,"tremors")
		if event.kind=="dialogue":
			out.adventures.tremor_invasion_seed=1
			while A.invasion_roll(out):out.adventures.tremor_invasion_seed+=1
			return out
	return {}

# Use real buttons, choose the legally strongest ordinary technique, and
# disable the three components before striking the core of the final boss.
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
func start_encounter(id:String):
	if id=="mimic_first":
		await click("BladesVaultInspectMimic");await dialogue()
		check(V.state(Save.read()).mimics.get(id,false),"Inspect first mimic choice saved")
	elif id=="mimic_second":
		await click("BladesVaultOpenMimic");await dialogue()
		check(V.state(Save.read()).mimics.has(id) and not V.state(Save.read()).mimics[id],"Blind mimic choice saved")
		check(opener.trio_battle!=null and bool(opener.trio_battle.spec.get("surprise",false)),"Blind mimic surprise actual model")
		return
	await click("BladesVaultFight");await dialogue()
	check(opener.mode=="trio_battle" and opener.trio_battle.vault_profile==id,"Actual battle opens "+id)
	if id=="mimic_first":check(opener.trio_battle.vault_inspected and not bool(opener.trio_battle.spec.get("surprise",false)),"Inspected mimic actual model")

func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var love_before:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	var d:=Save.initial();d.checkpoint="chapter18_complete";d.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true}
	d.adventures={"seed":12345,"tremors":3,"tremor_cursor":3,"tremor_invasion_seed":1};d.day=8;d.street_savings=350
	var savings:=int(d.street_savings)
	check(Save.write(d),"Initial invitation fixture")
	await open_game();await click("BladesRoutines")
	check(button("BladesVaultEntry")==null,"Invitation not exposed before fourth completed outing")
	d.day+=1;var offered:=A.next_event(d,"tremors")
	A.complete(d,"tremors",offered.id);d=peaceful_fixture(d)
	check(not d.is_empty() and Save.write(d),"Fourth real completion and next safe outing fixture")
	await open_game();await enter_vault()
	await click("BladesVaultInvite");await click("BladesVaultDialogueBack")
	check(not V.state(Save.read()).accepted and V.available(Save.read()),"Declining leaves invitation available.")
	await click("BladesVaultInvite");await dialogue()
	check(V.state(Save.read()).accepted and V.balance(Save.read())==0,"Accept persists, prior outings not retroactively paid")
	await click("BladesVaultBack");await click("BladesExploreTremors");await adventure_lines()
	await click("BladesAdventureDiscuss");await adventure_lines();await click("BladesAdventureCollect")
	check(V.balance(Save.read())==10 and V.state(Save.read()).paid_through==5 and int(Save.read().street_savings)==savings,"Actual post-acceptance outing grants 10 separate marks")
	await click("BladesVaultEntry");await click("BladesVaultVisit");await dialogue()
	for id in V.CLUES:
		await click("BladesVaultClue_"+id);await dialogue()
		check(id in V.state(Save.read()).clues,"Individual evidence recorded "+id)
	# Simulate later optional routine progression without replaying 15 unrelated
	# days. Invitation/acceptance above occurred at exactly 4 missions.
	d=Save.read();d.adventures.tremors=20;d.adventures.tremor_cursor=maxi(20,int(d.adventures.get("tremor_cursor",0)))
	check(Save.write(d),"Later leveled fixture without adding relic marks")
	await open_game();await enter_vault()
	var outing_count:=A.completed(Save.read(),"tremors")
	var prebattle_marks:=V.balance(Save.read())
	await start_encounter("gnome_scouts")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesTrioLeave")
	check(FileAccess.get_file_as_string(Save.PATH)==before and V.next_encounter(Save.read())=="gnome_scouts","Withdraw safely without checkpoint/reward")
	# Each real encounter starts from the checkpoint; one reload midway proves persistence.
	for id in V.ENCOUNTERS:
		check(V.next_encounter(Save.read())==id,"Correct saved next encounter "+id)
		await start_encounter(str(id))
		var won:=await combat()
		check(won,"Actual encounter won "+id)
		if not won:quit(1);return
		if id=="gilded_poltergeist":
			for key in ["blade","amulet","helm"]:
				check(int(opener.trio_battle.vault_components[key].hp)==0,"Each boss component destroyed with target control "+key)
		await click("BladesTrioContinue")
		check(id in V.state(Save.read()).wins and V.balance(Save.read())==prebattle_marks,"Victory checkpoint no premature reward "+id)
		if id=="gilded_poltergeist":break
		await dialogue()
		if id=="gnome_wardens":await open_game();await enter_vault()
	check(V.state(Save.read()).wins==V.ENCOUNTERS and not V.shop_unlocked(Save.read()),"All six wins saved before compensation")
	# Exit before taking payment, reopen report by real menu and claim once.
	await open_game();await enter_vault();await click("BladesVaultReport");await dialogue()
	check(V.shop_unlocked(Save.read()) and V.balance(Save.read())==prebattle_marks+100,"One-time merchant reward and discount")
	check(A.completed(Save.read(),"tremors")==outing_count and int(Save.read().street_savings)==savings,"Vault battles do not affect Tremor XP or Clover savings")
	await open_game(Vector2i(818,370));await enter_vault();await click("BladesVaultShop")
	check(opener.underlay.texture!=null and opener.underlay.texture.resource_path.ends_with("vault_shop.webp"),"Real generated private collection shop backdrop")
	var icons:Dictionary={}
	for page in 5:
		for item in V.shop_items(Save.read()):
			var control:=button("BladesVaultItem_"+str(item.id))
			if control==null:continue
			check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(control.get_global_rect()),"Shop item fits mobile "+str(item.id))
			var icon:=control.icon as AtlasTexture
			check(icon!=null and icon.atlas!=null and icon.atlas.resource_path in ["res://assets/blades/ui/vault_relic_atlas.webp","res://assets/blades/ui/vault_relic_atlas_expansion.webp"],"Real item icon "+str(item.id))
			if icon!=null:icons[item.id]=[icon.atlas.resource_path, icon.region]
		if available("BladesVaultShopNext"):await click("BladesVaultShopNext")
	check(icons.size()==20,"All 20 shop icons visible across pages")
	for first in icons:
		for second in icons:
			if first!=second:check(icons[first]!=icons[second],"Unique atlas region per item")
	while available("BladesVaultShopPrev"):await click("BladesVaultShopPrev")
	await click("BladesVaultItem_copper_ward")
	var item_art:=game.find_child("BladesVaultItemIcon",true,false) as TextureRect
	check(item_art!=null and item_art.texture!=null,"Actual large item preview art")
	await click("BladesVaultBuy")
	check(not available("BladesVaultBuy") and "copper_ward" in V.state(Save.read()).owned,"Purchase unique ward, duplicate disabled")
	await click("BladesVaultItemBack")
	for i in 3:
		if available("BladesVaultItem_iron_signet"):break
		await click("BladesVaultShopNext")
	await click("BladesVaultItem_iron_signet");await click("BladesVaultBuy")
	check(V.balance(Save.read())==prebattle_marks+54,"Two 23-mark discounted purchases")
	await click("BladesVaultItemGear")
	var picker:=game.find_child("BladesVaultFighter",true,false) as OptionButton
	check(picker!=null and picker.item_count==4,"Only the four unlocked optional fighters selectable, no base or finale forms")
	await choose_hero(T.DRAGON)
	await click("BladesVaultSlot_ward");await click("BladesVaultEquip_copper_ward")
	await click("BladesVaultSlot_relic");await click("BladesVaultEquip_iron_signet")
	check(V.equipped(Save.read(),T.DRAGON).size()==2,"Both equipment slots coexist")
	await choose_hero(T.JACKET);await click("BladesVaultSlot_ward");await click("BladesVaultEquip_copper_ward")
	check(V.equipped(Save.read(),T.DRAGON).size()==1 and V.equipped(Save.read(),T.JACKET)[0].id=="copper_ward","UI transfer one-copy ownership")
	# Purchase and assign a newly stocked item from the desktop shop.
	await open_game();await enter_vault();await click("BladesVaultShop")
	for i in 4:
		if available("BladesVaultItem_lion_clasp"):break
		await click("BladesVaultShopNext")
	await click("BladesVaultItem_lion_clasp")
	check(available("BladesVaultBuy"),"New entry accessible after four missions")
	await click("BladesVaultBuy")
	check("lion_clasp" in V.state(Save.read()).owned and not available("BladesVaultBuy"),"Expansion purchase uses unique-item transaction")
	await click("BladesVaultItemGear")
	await choose_hero(T.DRAGON);await click("BladesVaultSlot_ward");await click("BladesVaultEquip_lion_clasp")
	check(V.equipped(Save.read(),T.DRAGON).any(func(gear):return gear.id=="lion_clasp"),"New ward equipped through real UI")
	await open_game();await enter_vault();await click("BladesVaultArchive")
	var saved:=FileAccess.get_file_as_string(Save.PATH)
	await click("BladesVaultReplayBoss")
	var won:=await combat()
	check(won,"Actual boss archive replay wins")
	if not won:quit(1);return
	await click("BladesTrioContinue")
	check(FileAccess.get_file_as_string(Save.PATH)==saved,"Replay boss byte-identical save")
	await click("BladesVaultReplayGauntlet")
	for id in V.ENCOUNTERS:
		check(opener.mode=="trio_battle" and opener.trio_battle.vault_profile==id,"Archive gauntlet opens "+id)
		won=await combat();check(won,"Replay gauntlet won "+id)
		if not won:quit(1);return
		await click("BladesTrioContinue")
	check(opener.mode=="vault_archive" and FileAccess.get_file_as_string(Save.PATH)==saved,"Complete replay gauntlet grants no duplicated rewards or changes")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_before,"Love Beyond unchanged")
	print("RELIC VAULT E2E: invitation, decline, marks, clues, six encounters, boss targets, checkpoint reload, unique shop, transfer, full archive replay; failures ",failures)
	quit(0 if failures==0 else 1)
