extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/trio_battle.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const O:=preload("res://scripts/blades/blades_opening.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Love:=preload("res://scripts/core/save_store.gd")
var view:SubViewport
var game:Control
var opener:Control
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func enabled(id:String)->bool:
	var b:=game.find_child(id,true,false) as Button
	return b!=null and b.is_visible_in_tree() and not b.disabled
func click(id:String):
	check(enabled(id),"Expected "+id)
	if not enabled(id):return
	var b:=game.find_child(id,true,false) as Button
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+id+" "+str(view.size))
	b.pressed.emit();await settle()
func fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Visible control fits "+str(b.name))
func open_game(shape:Vector2i):
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game)
	game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
func fixture(lv:=4)->Dictionary:
	var data:=Save.initial()
	data.checkpoint="chapter18_complete"
	data.flags={"grocery_store_resolved":true,"chapter18_complete":true,"ch18_trio_unlocked":true,"ch12_savings_stolen":true}
	data.street_savings_lost=450;data.day=30
	data.adventures={"seed":12345,"tremors":4*(lv-4),"tremor_cursor":30}
	return data
func set_roll(data:Dictionary,want:bool):
	for seed in range(1,10001):
		data.adventures.tremor_invasion_seed=seed
		if A.invasion_roll(data)==want:return
	check(false,"Seed fixture found")
func strategy(b:B):
	for i in 150:
		if b.finished():break
		if b.round_number%3!=2:
			if b.can_bond("trio"):b.act("bond:trio");continue
			var used:=false
			for key in ["clover_calysta","clover_vyrden","calysta_vyrden"]:
				if b.can_bond(key):b.act("bond:"+key);used=true;break
			if used:continue
		if b.can_activate() and b.round_number%3!=0:b.act("activate");continue
		var who:String=b.actor();var info:Dictionary=b.members[who]
		var best:="";var damage:=0
		for move in info.moves:
			var d:=T.definition(move)
			if b.unavailable(move).is_empty() and int(d.damage)>damage:best=move;damage=int(d.damage)
		if b.round_number%3==2:
			if b.can_cover(b.planned_target):b.act("cover:"+b.planned_target);continue
			if b.actor()==b.planned_target:b.act("guard");continue
		b.act(best if damage>17 else "strike")
func enter_ambush():
	await click("BladesRoutines");await click("BladesExploreTremors")
	check(opener.mode=="adventure","Ordinary tremor appears first")
	for i in 12:
		if opener.mode=="tremor_invasion":break
		await click("BladesAdventureNext")
	check(opener.mode=="tremor_invasion" and opener.find_child("BladesInvasionAlert",true,false)!=null,"Rare invasion interrupts live investigation")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle();fit()
	for i in 8:
		if enabled("BladesInvasionFight"):break
		await click("BladesInvasionNext")
	check(enabled("BladesInvasionFight") and enabled("BladesInvasionRetreat"),"Optional challenge and retreat")
func resolve_original():
	for i in 15:
		if enabled("BladesAdventureChoice0") or enabled("BladesAdventureDiscuss") or enabled("BladesAdventureFight"):break
		await click("BladesAdventureNext")
	# Fixed first slot is peaceful griffin choice; retreat returns to it.
	check(opener.adventure_event.id=="tremors_crossroads","Original outing preserved")
	await click("BladesAdventureChoice0")
	for i in 15:
		if enabled("BladesAdventureCollect"):break
		await click("BladesAdventureNext")
	await click("BladesAdventureCollect")
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var data:=fixture()
	var original:String=A.next_event(data,"tremors").id
	check(A.prepare_invasion(data),"Generate persistent seed only once")
	var persisted_seed:=int(data.adventures.tremor_invasion_seed)
	check(not A.prepare_invasion(data) and int(data.adventures.tremor_invasion_seed)==persisted_seed and A.next_event(data,"tremors").id==original,"Seed initialization does not reshuffle or reroll")
	var count:=0
	for seed in range(1,10001):
		data.adventures.tremor_invasion_seed=seed
		if A.invasion_roll(data):count+=1
	check(count>=70 and count<=130,"Approximate 1% across 10,000 independent seeds: "+str(count))
	set_roll(data,true);check(A.invasion_roll(data),"Forced rare test seed")
	var same:=data.duplicate(true);same.day+=1
	check(A.invasion_roll(same),"Changing date without advancing cursor does not reroll")
	var love:=Love.new_save();love.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":97}}
	check(Love.write_save(love),"Love fixture")
	var love_bytes:=FileAccess.get_file_as_string(Love.SAVE_PATH)
	check(Save.write(data),"Rare seed persists")
	await open_game(Vector2i(650,320))
	await enter_ambush()
	check(Save.read().field_journal.has("tremor_tarasque") and Save.read().field_journal.tremor_tarasque.outcome=="observed","Rare journal entry unlocks on sight, not victory")
	var line_index:int=opener.adventure_line
	await click("BladesInvasionRetreat")
	check(opener.mode=="adventure" and opener.adventure_line==line_index,"Retreat resumes exact original dialogue")
	# Reload before finishing: the roll cannot be farmed or lost.
	await open_game(Vector2i(360,640))
	await enter_ambush();check(int(Save.read().field_journal.tremor_tarasque.visits)==1,"Reload does not duplicate Tarasque sighting");await click("BladesInvasionRetreat")
	await resolve_original()
	check(A.xp(Save.read(),"tremors")==25 and A.invasion_wins(Save.read())==0,"Retreat earns only ordinary outing XP")
	check(A.cursor(Save.read())==31 and not A.available(Save.read(),"tremors"),"Ordinary day and cursor consumed")
	# Force the same test roll in a new isolated fixture; no developer-only
	# hook exists in the actual game. The rare result is still from the real RNG.
	data=fixture();set_roll(data,true);check(Save.write(data),"Fresh rare fixture")
	await open_game(Vector2i(650,320));await enter_ambush();await click("BladesInvasionFight")
	var b:=opener.trio_battle as B
	check(b!=null and b.invasion and b.enemy=="Tarasque","Actual rare boss encounter")
	var stage=opener.find_child("BladesTrioBattleStage",true,false)
	check(stage!=null and stage.foe!=null and stage.foe_action!=null,"Distinct idle and charge boss sprites")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size=shape;await settle();fit()
	# Defeat voluntarily and retry: no completion written by battle state.
	for i in 240:
		if b.finished():break
		b.act("guard")
	check(b.finished() and not b.success(),"Guarding indefinitely loses, no free rewards")
	opener._render();await settle()
	check(A.invasion_wins(Save.read())==0 and A.completed(Save.read(),"tremors")==0,"Defeat cannot award")
	check(Save.read().field_journal.tremor_tarasque.outcome=="observed","Defeat retains observed journal entry")
	await click("BladesTrioRetry")
	b=opener.trio_battle
	strategy(b);check(b.success(),"Retry can defeat rare boss")
	opener._render();await settle()
	await click("BladesTrioContinue")
	check(opener.invasion_win and opener.adventure_phase=="resolution","Rare victory replaces ordinary fight with resolution")
	for i in 12:
		if enabled("BladesAdventureCollect"):break
		await click("BladesAdventureNext")
	await click("BladesAdventureCollect")
	var final:=Save.read()
	check(A.invasion_wins(final)==1 and A.completed(final,"tremors")==1 and A.cursor(final)==31,"One and only one rare completion")
	check(final.field_journal.tremor_tarasque.outcome=="repelled" and int(final.field_journal.tremor_tarasque.visits)==1,"Victory upgrades sighting exactly once")
	for who in B.TEAM:check(A.xp(final,who)==50,"Bonus EXP each "+who)
	check(not A.available(final,"tremors") and not A.invasion_roll(final),"Day ends; no second roll")
	check(A.complete(final,"tremors",original,true).is_empty(),"Cannot duplicate rare reward")
	check(FileAccess.get_file_as_string(Love.SAVE_PATH)==love_bytes,"Love Beyond unchanged")
	var ordinary:=fixture();set_roll(ordinary,false)
	check(A.complete(ordinary,"tremors",A.next_event(ordinary,"tremors").id,true).is_empty(),"Non-invasion cannot claim boss bonus")
	var trials:=0
	for lv in [4,6,8]:
		for difficulty in B.MODES:
			var sim:=B.new();check(sim.configure(O.TARASQUE,fixture(lv),difficulty),"Boss config")
			strategy(sim);trials+=1
			check(sim.success(),"Winnable "+difficulty+" level "+str(lv)+" HP "+str(sim.enemy_hp))
	print("TARASQUE INVASION: ",count,"/10000 rolls • ",trials," balance paths • ",failures," failures")
	view.free();quit(int(failures>0))
