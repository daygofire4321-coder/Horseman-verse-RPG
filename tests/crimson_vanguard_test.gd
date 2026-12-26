extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const V := preload("res://scripts/core/crimson_vanguard.gd")
const Content := preload("res://scripts/core/content_store.gd")
const Save := preload("res://scripts/core/save_store.gd")
const Party := preload("res://scripts/core/party_engine.gd")
const Inv := preload("res://scripts/core/inventory_engine.gd")
const Battle := preload("res://scripts/core/party_battle_engine.gd")
const Field := preload("res://scripts/core/field_adventure.gd")
var fails:=0
func _initialize() -> void: _run.call_deferred()
func check(ok:bool, note:String)->void:
	if not ok: fails+=1; push_error(note)
func fixture(level:int)->Dictionary:
	var data:=Save.new_save()
	var prog:={}
	for id in ["asmodeus","haniel","alric","joren"]:
		prog[id]={"level":level,"xp":0,"hp":100+8*(level-1),"max_hp":100+8*(level-1)}
	data["campaigns"]={"love_beyond":{"opening_parts_completed":9,"economy":{"gold":20},"secret_subchapters":{"militia_gate":{"cleared":true,"rewarded":true}},"progression":prog,"party":{"active":["asmodeus","haniel","alric"]},"inventory":{"starter_granted":true,"backpack":{},"slots":{}}}}
	return data
func tap(view:SubViewport,game:Node,id:String)->void:
	for i in range(4): await process_frame
	var b:=game.get("frontend_body").find_child(id,true,false) as Button
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Clickable "+id)
	if b==null or b.disabled or not b.is_visible_in_tree(): return
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Fits %s %s %s"%[id,view.size,b.get_global_rect()])
	var pos:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=pos;e.global_position=pos;view.push_input(e,true)
	for i in range(4): await process_frame
func action(f:RefCounted)->Dictionary:
	var actor:Dictionary=f.current_actor()
	var target:=0
	for i in range(f.enemies.size()-1,-1,-1):
		if f.enemies[i].hp>0: target=i; break
	var marked:bool = f.enemies[0].get("boss_phase")=="marked" and int(f.enemies[0].get("boss_target_slot",-1))==f.allies.find(actor) and f.enemies[0].hp>0
	var best:Dictionary={}
	for m:Dictionary in f.current_moves():
		if f.move_cooldown_left(m.id)>0: continue
		if marked and m.kind=="guard": return {"id":m.id,"target":-1}
		if m.kind=="heal":
			for j in f.targets(m.id):
				if f.allies[j].max_hp-f.allies[j].hp>=int(m.power)+3 and f.allies[j].hp<int(f.allies[j].max_hp)*0.62:
					return {"id":m.id,"target":j}
		if m.kind=="damage" and int(m.power)>int(best.get("power",0)):
			best={"id":m.id,"power":m.power,"target":target}
	return best
func fight(f:RefCounted)->bool:
	for i in range(160):
		if f.finished:return f.victory
		var a:=action(f)
		if a.is_empty():return false
		if not f.use_move(a.id,a.target).ok:return false
	return false
func play(game:Node)->void:
	for i in range(160):
		if not game.get("_vanguard_battling"): return
		var f:RefCounted=game.get("party_battle")
		var a:=action(f)
		if a.is_empty():check(false,"No move");return
		if not game.call("_do_adventure_turn","move",a.id,a.target):check(false,"Valid turn");return
	check(false,"Quest battle terminates")
func run_route(size:Vector2i,route:String,profile:Dictionary)->void:
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var g:=Game.instantiate();view.add_child(g);g.set("party_disable_disk_writes",true);g.set("save_data",fixture(7));g.set("selected_campaign","love_beyond");g.set("selected_profile",profile)
	g.call("_show_love_adventure")
	for i in range(4):await process_frame
	(g.get("frontend_body").find_child("LoveMarket",true,false) as Button).pressed.emit()
	await tap(view,g,"TownGuardStation")
	await tap(view,g,"BountyCrimsonVanguard")
	await tap(view,g,"VanguardAccept")
	for id in V.CLUES:
		await tap(view,g,"VanguardClue_"+id)
		await tap(view,g,"VanguardRecord")
	check(V.read(g.get("save_data")).clues.size()==5,"All 5 clues persisted")
	await tap(view,g,"VanguardDeduce")
	await tap(view,g,"VanguardWrong")
	await tap(view,g,"VanguardRetry")
	await tap(view,g,"VanguardCorrect")
	# Reopen at the persisted meeting, not at acceptance.
	g.call("_vanguard_open")
	for i in range(4): await process_frame
	var portrait:=g.get("frontend_body").find_child("TownIllustration",true,false) as TextureRect
	check(portrait!=null and portrait.is_visible_in_tree() and portrait.texture!=null and portrait.texture.resource_path.ends_with("/tavia_portrait.webp"),"Tavia uses her text-free portrait at %s"%view.size)
	if portrait!=null and portrait.texture!=null:
		var im:=portrait.texture.get_image()
		if im.is_compressed(): im.decompress()
		check(im.get_pixel(0,0).a<0.05,"Portrait is a true transparent cutout, not a lore card")
		check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(portrait.get_global_rect()),"Portrait fits this screen")
	for i in range(3): await tap(view,g,"VanguardMeetNext")
	await tap(view,g,"VanguardDiplomacy" if route=="diplomatic" else "VanguardDuel")
	if route!="diplomatic":
		await tap(view,g,"VanguardStart")
		var f:RefCounted=g.get("party_battle")
		check(f.boss_rule_hint().contains("Crimson Dragon"),"Telegraphed")
		if route=="loss":
			for unit:Dictionary in f.allies:unit.hp=1
			f.enemies[0].ai_damage=10000
			var guard:=0
			while g.get("_vanguard_battling") and guard<20:
				guard+=1
				var actor:Dictionary=f.current_actor()
				var m:Dictionary=f.current_moves()[0]
				g.call("_do_adventure_turn","move",m.id,0 if m.kind!="guard" else -1)
		else:play(g)
		check(V.read(g.get("save_data")).get("duel_outcome")==("lost" if route=="loss" else "won"),"Duel outcome recorded")
		await tap(view,g,"VanguardCooperate")
		# Recover by fixture-level HP not by mutating the outcome.
		if route=="loss":
			for unit:Dictionary in g.get("save_data").campaigns.love_beyond.progression.values():unit.hp=unit.max_hp
	await tap(view,g,"VanguardStart")
	var f:RefCounted=g.get("party_battle")
	check(f.allies.any(func(u):return u.id==V.GUEST),"Guest present")
	check(f.enemies.size()==3,"Commander plus two outlaws")
	check(f.boss_rule_hint().contains("Formation"),"Formation cue")
	play(g)
	check(V.read(g.get("save_data")).get("rewarded",false),"Final victory reward")
	await tap(view,g,"VanguardRewardNext")
	await tap(view,g,"VanguardFinish")
	var save:Dictionary=g.get("save_data")
	var inv:=Inv.new();inv.begin(save,Content.read_dictionary("res://data/items/love_beyond.json"))
	check(inv.ownership_count(V.REWARD)==1,"One reward")
	check(inv.equip("asmodeus",0,V.REWARD,["asmodeus"]),"Equippable existing slot")
	check(not inv.add_to_backpack(V.REWARD),"Cannot duplicate while equipped")
	check(inv.unequip("asmodeus",0,["asmodeus"]),"Can unequip")
	check(not inv.take_from_backpack(V.REWARD),"Cannot discard")
	check(not save.campaigns.love_beyond.progression.has(V.GUEST),"Guest never persisted")
	check(save.campaigns.love_beyond.party.active==["asmodeus","haniel","alric"],"Party unchanged")
	g.call("_vanguard_open")
	g.call("_vanguard_start",false)
	check(g.get("save_data")==save and not g.get("_vanguard_battling"),"No replay duplication")
	view.free()
func balance(p:Dictionary)->void:
	var data:=fixture(V.recommended(p))
	var party:=Party.new();party.begin(data,Content.read_dictionary("res://data/party/love_beyond.json"))
	var sheets:={}
	for id in party.unlocked:sheets[id]=party.sheet(id,data)
	sheets[V.GUEST]=V.guest_sheet()
	var profile:=V.profile(p)
	profile["bond_enabled"]=true
	var f:=Battle.new()
	f.setup(["asmodeus","haniel","alric"],[],sheets,["tavia_valoryn"],profile)
	check(fight(f),"Duel winnable on "+str(p.id))
	print("Duel ",p.id," rounds ",f.round_number," victory ",f.victory)
	f=Battle.new();f.setup(["asmodeus","haniel",V.GUEST],[],sheets,["false_vanguard_commander","false_vanguard_outlaw","false_vanguard_outlaw"],profile)
	check(fight(f),"Commander winnable on "+str(p.id))
	print("Commander ",p.id," rounds ",f.round_number," victory ",f.victory)
func protection()->void:
	var moves=[{"id":"attack","kind":"damage","power":1},{"id":"guard","kind":"guard","power":0}]
	var sheets={"a":{"id":"a","name":"A","hp":100,"max_hp":100,"speed":30,"moves":moves,"item_slot_details":[{"id":V.REWARD,"category":"equipment"},{},{}]},"b":{"id":"b","name":"B","hp":85,"max_hp":100,"speed":10,"moves":moves}}
	var f:=Battle.new();f.setup(["a","b"],[],sheets,[{"id":"foe","max_hp":999,"ai":{"damage":20}}],{"bond_enabled":true})
	f.guard_ally(1);f.use_move("attack",0)
	check(not f.allies[0].get("vanguard_protection_used",false),"Wrong target is not a successful guard")
	f.guard_ally(1);f.use_move("attack",0)
	check(f.allies[0].get("vanguard_protection_used",false) and f.allies[1].hp==80,"Guard reduces 20 to 10 then heals 5")
	var snap:=Field.capture(f);Field.restore(f,snap)
	f.guard_ally(1);f.use_move("attack",0)
	f.guard_ally(1);f.use_move("attack",0)
	check(f.allies[1].hp==70,"Second successful guard does not heal again")

func reload_stage(game:Node,stage:String)->void:
	var disk:=Save.load_save()
	check(V.read(disk).get("stage")==stage,"Disk stage "+stage)
	game.set("save_data",disk)
	game.call("_vanguard_open")

func disk_roundtrip(profile:Dictionary)->void:
	check(Save.write_save(fixture(7)),"Write older save without bounty")
	var view:=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	var g:=Game.instantiate();view.add_child(g)
	g.set("selected_campaign","love_beyond")
	g.set("selected_profile",profile)
	g.set("market_origin","love_adventure")
	g.call("_vanguard_accept")
	reload_stage(g,"investigate")
	for id in V.CLUES:
		g.call("_vanguard_record",id)
		check(V.read(Save.load_save()).clues.has(id),"Clue persisted "+id)
		g.set("save_data",Save.load_save())
	g.call("_vanguard_evaluate")
	reload_stage(g,"deduce")
	g.call("_vanguard_answer",false)
	check(int(V.read(Save.load_save()).wrong_deductions)==1,"Wrong deduction persists")
	g.call("_vanguard_answer",true)
	reload_stage(g,"meet")
	g.call("_vanguard_choose",true)
	reload_stage(g,"duel_ready")
	g.call("_vanguard_start",true)
	check(V.read(Save.load_save()).secret_discovered,"Secret discovery persists")
	var f:RefCounted=g.get("party_battle")
	var old:=Save.load_save()
	var hp:int=f.enemies[0].hp
	var cursor:int=f.cursor
	if FileAccess.file_exists(Save.BACKUP_PATH):DirAccess.remove_absolute(Save.BACKUP_PATH)
	check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Block backup")
	var a:=action(f)
	check(not g.call("_do_adventure_turn","move",a.id,a.target),"Failed disk write rejects turn")
	check(f.enemies[0].hp==hp and f.cursor==cursor and Save.load_save()==old,"Failed turn rolled back")
	check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Unblock backup")
	play(g)
	reload_stage(g,"reconcile")
	g.call("_vanguard_cooperate")
	reload_stage(g,"final_ready")
	g.call("_vanguard_start",false)
	f=g.get("party_battle")
	# Invoke guest move through the real battle presentation, not just engine.
	for i in range(3):
		if f.current_actor().get("id")==V.GUEST:break
		a=action(f)
		g.call("_do_adventure_turn","move",a.id,a.target)
	check(f.current_actor().get("id")==V.GUEST,"Tavia gets a guest turn")
	g.call("_party_battle_use","crimson_dragon",2)
	for j in range(3):await process_frame
	check(f.enemies[2].hp<f.enemies[2].max_hp,"Guest flame deals damage")
	play(g)
	reload_stage(g,"reward")
	var before:=Save.load_save()
	var inv:=Inv.new();inv.begin(before,Content.read_dictionary("res://data/items/love_beyond.json"))
	check(inv.ownership_count(V.REWARD)==1,"Reward persisted before presentation")
	view.free()
	for i in range(4):await process_frame
	var restored:=Game.instantiate();root.add_child(restored)
	restored.set("selected_campaign","love_beyond")
	restored.set("selected_profile",profile)
	check(V.read(restored.get("save_data")).get("stage")=="reward","New game resumes reward presentation")
	restored.call("_vanguard_finish")
	check(V.read(Save.load_save()).get("stage")=="completed","Finish persists")
	restored.call("_vanguard_start",false)
	check(int(Save.load_save().campaigns.love_beyond.economy.gold)==int(before.campaigns.love_beyond.economy.gold),"No payout on revisit")
	restored.free()

func _run()->void:
	var profiles:Array=Content.read_dictionary("res://data/difficulties.json").profiles
	for p:Dictionary in profiles:balance(p)
	protection()
	await run_route(Vector2i(1280,720),"diplomatic",profiles[1])
	await run_route(Vector2i(360,640),"duel",profiles[1])
	await run_route(Vector2i(740,380),"loss",profiles[1])
	await disk_roundtrip(profiles[1])
	print("CRIMSON VANGUARD FAILURE COUNT ",fails)
	quit(1 if fails else 0)
