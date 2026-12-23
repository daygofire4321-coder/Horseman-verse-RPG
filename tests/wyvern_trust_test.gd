extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Care := preload("res://scripts/core/wyvern_care.gd")
const Content := preload("res://scripts/core/content_store.gd")
const House := preload("res://scripts/core/household_food.gd")
const Inventory := preload("res://scripts/core/inventory_engine.gd")
const Economy := preload("res://scripts/core/economy_engine.gd")
const Battle := preload("res://scripts/core/party_battle_engine.gd")
const Field := preload("res://scripts/core/field_adventure.gd")
const Roster := preload("res://scripts/core/party_engine.gd")
var failures := 0
func _initialize() -> void: _run.call_deferred()
func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)
func _frames() -> void:
	for i in 5: await process_frame
func _button(game: Node,id: String) -> Button:
	return game.find_child(id,true,false) as Button
func _tap(view: SubViewport,game: Node,id: String) -> bool:
	await _frames()
	var button := _button(game,id)
	for n in range(4):
		if button != null and button.is_visible_in_tree(): break
		var next := _button(game,"TownNext")
		if next==null or not next.is_visible_in_tree(): next = _button(game,"RoutineNextPage")
		if next==null or next.disabled or not next.is_visible_in_tree(): break
		next.pressed.emit()
		await _frames()
		button = _button(game,id)
	var ok := button != null and button.is_visible_in_tree() and not button.disabled
	_check(ok,"Reachable "+id+" at "+str(view.size))
	if not ok: return false
	var rect := button.get_global_rect()
	_check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(rect),"%s fits %s: %s" % [id,view.size,rect])
	for down in [true,false]:
		var e := InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed=down;e.position=rect.get_center();e.global_position=e.position
		view.push_input(e,true)
	await _frames()
	return true
func _fixture(station: bool) -> Dictionary:
	var s := Save.new_save()
	s.campaigns["love_beyond"]={"opening_parts_completed":9,"field_outcomes":{"cliffside_wyvern":"fight"},
		"party":{"active":["asmodeus","haniel","alric"]},"household_food":{"food":41,"hunger":0},
		"inventory":{"starter_granted":true,"backpack":{},"slots":{}}, "economy":{"gold":20},
		"secret_subchapters":{"militia_gate":{"cleared":station}}}
	return s
func _reload(game: Node) -> void:
	game.save_data=Save.load_save()
	game.selected_campaign="love_beyond"
func _drive_quest(size: Vector2i,station: bool) -> void:
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var game=Game.instantiate();view.add_child(game)
	await _frames()
	game.save_data=_fixture(station)
	game.selected_campaign="love_beyond"
	_check(Save.write_save(game.save_data),"Fixture written.")
	game._show_love_adventure()
	await _frames()
	# Existing real town route then either captain or public scout.
	(_button(game,"LoveMarket") as Button).pressed.emit()
	await _frames()
	if station:
		await _tap(view,game,"TownGuardStation")
		await _tap(view,game,"BountyWyvernTrust")
	else: await _tap(view,game,"TownWyvernScout")
	await _tap(view,game,"WyvernAccept")
	await _tap(view,game,"WyvernTracks")
	await _tap(view,game,"WyvernClueBack")
	_reload(game)
	game._wyvern_quest()
	await _tap(view,game,"WyvernRockfall")
	await _tap(view,game,"WyvernClueBack")
	await _tap(view,game,"WyvernExposed")
	await _tap(view,game,"WyvernRetryRoute")
	await _tap(view,game,"WyvernShelter")
	await _tap(view,game,"WyvernApproach")
	_reload(game);game._wyvern_quest()
	await _tap(view,game,"WyvernAdopt")
	var r:=Care.read(game.save_data)
	_check(r.adopted and r.quest=="completed" and r.feeds==0 and r.name=="Bramble","One egg adopted with default name.")
	_check(int(game.save_data.campaigns.love_beyond.inventory.backpack.get(Care.EGG,0))==1,"Real protected egg granted.")
	var before:=JSON.stringify(game.save_data)
	game._wyvern_adopt()
	_check(JSON.stringify(game.save_data)==before,"Double click can’t duplicate egg.")
	var inv:=Inventory.new();inv.begin(game.save_data,Content.read_dictionary("res://data/items/love_beyond.json"))
	_check(not inv.compatible(Care.EGG,"haniel") and not inv.equip("haniel",0,Care.EGG,["haniel"]),"Egg cannot equip.")
	_check(not inv.take_from_backpack(Care.EGG) and not inv.add_to_backpack(Care.EGG),"Egg cannot discard or duplicate.")
	# Actual name dialog is available directly after adoption.
	if size.x==1280:
		game._wyvern_name(true)
		await _frames()
		var name_dialog: AcceptDialog=game.find_child("WyvernNameDialog",true,false)
		_check(name_dialog!=null,"Name popup exists.")
		if name_dialog!=null:
			var field: LineEdit=name_dialog.find_child("WyvernNameField",true,false)
			field.text="Pebble"
			name_dialog.confirmed.emit()
			await _frames()
		_reload(game)
		_check(Care.read(game.save_data).name=="Pebble","Custom name saved/reloaded.")
	game._enter_homestead("haniel")
	await _frames()
	await _tap(view,game,"DailyHomesteading")
	await _tap(view,game,"HomesteadPin_Wyvern")
	if size.x==1280:
		var old_disk := Save.load_save()
		if FileAccess.file_exists(Save.BACKUP_PATH): DirAccess.remove_absolute(Save.BACKUP_PATH)
		_check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Obstruct backup to test atomic feeding.")
		game._wyvern_feed(true)
		_check(Care.read(game.save_data).feeds==0 and House.read(game.save_data).food==41 and Save.load_save()==old_disk,"Save failure does not consume food or increase growth.")
		_check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Restore backup path.")
	await _tap(view,game,"WyvernFeed")
	_check(Care.read(game.save_data).feeds==1 and House.read(game.save_data).food==39,"Actual feeding costs two food.")
	await _tap(view,game,"WyvernEventDone")
	_check(Care.read(game.save_data).seen.has("warmth"),"First milestone saved after reading.")
	# Immediate repeat and switching POV cannot advance a shared day.
	game._wyvern_feed(true)
	_check(Care.read(game.save_data).feeds==1,"Second feeding same day rejected.")
	game._enter_homestead("asmodeus")
	game._wyvern_feed(true)
	_check(Care.read(game.save_data).feeds==1,"Switching POV does not reset day.")
	# Advance actual game days, including missed days; reload each feed before
	# acknowledgment, proving growth/food/event pending survive on disk.
	for n in range(2,15):
		game._ordinary_tomorrow()
		if n==5:
			game._ordinary_tomorrow()
			_check(Care.read(game.save_data).feeds==4,"Missed day does not reset.")
		game._wyvern_feed(true)
		_check(int(Care.read(game.save_data).feeds)==n,"One new feed on day %d" % n)
		var expected:=Care.stage(n)
		_reload(game)
		var saved:=Care.read(game.save_data)
		_check(saved.feeds==n and saved.stage==expected,"Stage survives reload: "+expected)
		if n>=3:
			_check(int(game.save_data.campaigns.love_beyond.inventory.backpack.get(Care.EGG,0))==0,"Hatching transforms egg, no duplicate.")
		for id in saved.pending.duplicate():
			game._wyvern_event_done(str(id))
			_check(Care.read(game.save_data).seen.has(id),"Flag saved "+str(id))
		_check(Care.read(game.save_data).pending.is_empty(),"No repeated major events.")
	_check(Care.adult(game.save_data) and House.read(game.save_data).food==13,"14 days uses exactly 28 food; adult unlocked.")
	# Adult care remains available and not mandatory.
	game._ordinary_tomorrow()
	var adult_before: int=Care.read(game.save_data).feeds
	game._wyvern_feed(true)
	_check(Care.read(game.save_data).feeds==adult_before and Care.adult(game.save_data),"Adult feeds optional, no further progression.")
	_reload(game)
	_check(Care.adult(game.save_data),"Adult remains after reload.")
	var live:=FileAccess.get_file_as_string(Save.SAVE_PATH)
	game._show_love_campaign()
	game._start_love_replay(8)
	game._leave_love_replay()
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH)==live and Care.adult(game.save_data),"Replay doesn't alter companion.")
	view.free();await _frames()

func _rules() -> void:
	var s:=_fixture(false)
	s.campaigns.love_beyond.field_outcomes={"cliffside_wyvern":"decline"}
	_check(not Care.available(s),"Declining is not victory.")
	s.campaigns.love_beyond.field_outcomes.cliffside_wyvern="fight"
	var r:=Care.read(s);r.adopted=true;r.quest="completed";r.feeds=6;r.last_feed_day=-1;Care.put(s,r)
	s.campaigns.love_beyond.household_food={"food":1,"hunger":90}
	_check(not Care.feed(s,true) and House.read(s).food==1,"Never negative.")
	s.campaigns.love_beyond.household_food.food=2
	_check(not Care.feed(s,false) and Care.low_food(s),"Dangerously low warning.")
	_check(Care.feed(s,true) and Care.read(s).stage=="juvenile" and House.read(s).food==0,"Explicit confirmation permitted.")
	var seen: Array=Care.read(s).pending.duplicate()
	for id in seen:
		_check(Care.finish_event(s,id) and not Care.finish_event(s,id),"Events acknowledge once.")
	for i in 10:
		s.campaigns.love_beyond.get_or_add("adventures",{})["day"]=i+1
		var bonus:=Care.bonus(s,"test_adventure")
		_check(bonus in [0,1],"Modest bonus.")
		if bonus>0: _check(Care.bonus(s,"test_adventure")==0,"At most one bonus per day.")
	r=Care.read(s);r.feeds=14;Care.put(s,r)
	var def:=Care.bond_definition(s)
	_check(def.companion and def.name=="Guardian of the Heavens","Dedicated companion definition.")
	var haniel:={"id":"haniel","name":"Haniel","hp":100,"max_hp":100,"speed":99,"attack":20,
		"moves":[{"id":"shoot","kind":"damage","power":12},{"id":"heal","kind":"heal","power":10},{"id":"brace","kind":"guard","power":0}]}
	var ally:={"id":"asmodeus","name":"Asmodeus","hp":100,"max_hp":100,"speed":10,"moves":[{"id":"brace","kind":"guard","power":0}]}
	var fight:=Battle.new()
	var profile:={"bond_enabled":true,"bond_definitions":[def],"enemy_damage_multiplier":0.0}
	fight.setup(["haniel","asmodeus"],[],{"haniel":haniel,"asmodeus":ally},[{"id":"dummy","name":"Dummy","max_hp":300,"ai":{"damage":0}},{"id":"dummy2","name":"Dummy 2","max_hp":200,"ai":{"damage":0}}],profile)
	_check(fight.allies.size()==2 and fight.bond_gauges[Care.BOND]==0,"Not a party slot; gauge empty.")
	fight.use_move("brace");fight.use_move("brace")
	_check(fight.bond_gauges[Care.BOND]==0,"Guard spam doesn't charge.")
	for i in 4:
		_check(fight.use_move("shoot",0).ok,"Meaningful attack.")
		fight.use_move("brace")
		if i==1:
			var resumed:=Battle.new()
			Field.restore(resumed,JSON.parse_string(JSON.stringify(Field.capture(fight))))
			_check(resumed.bond_gauges[Care.BOND]==50,"Partial companion gauge survives a saved fight.")
			fight=resumed
	_check(fight.bond_gauges[Care.BOND]==100 and fight.bond_options()[0].ready,"Four meaningful actions charge guardian.")
	var hp0:=int(fight.enemies[0].hp);var hp1:=int(fight.enemies[1].hp)
	_check(fight.use_bond(Care.BOND).ok,"Guardian fires.")
	_check(fight.enemies[0].hp<hp0 and fight.enemies[1].hp<hp1,"Area damage.")
	_check(fight.current_actor().id=="asmodeus" and not fight.bond_spent.has(Care.COMPANION),"Only Haniel’s turn spent.")
	_check(fight.allies.all(func(a):return a.ward==22),"Moderate party protection.")
	var restored:=Battle.new();Field.restore(restored,JSON.parse_string(JSON.stringify(Field.capture(fight))))
	_check(restored.bond_used.has(Care.BOND) and restored.bond_gauges[Care.BOND]==0,"Gauge and usage persist.")
	var trivial:=Battle.new();trivial.setup(["haniel"],[],{"haniel":haniel},[{"id":"little","name":"Little","max_hp":50,"ai":{"damage":0}}],profile)
	trivial.use_move("shoot",0)
	_check(trivial.bond_gauges[Care.BOND]==0 and not trivial.bond_options()[0].ready,"Trivial farming prevented.")

func _guardian_ui(size: Vector2i, reduced: bool) -> void:
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var game=Game.instantiate();view.add_child(game)
	await _frames()
	var save:=_fixture(true)
	var r:=Care.read(save);r.adopted=true;r.quest="completed";r.feeds=14;r.name="Bramble the Magnificent";Care.put(save,r)
	save.campaigns.love_beyond.opening_parts_completed=17
	save.campaigns.love_beyond.party.active=["haniel","alric",""]
	game.save_data=save
	game.selected_campaign="love_beyond"
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",reduced)
	game._party_battle_start("cliffside_alley")
	var battle: RefCounted=game.party_battle
	for foe in battle.enemies: foe.hp=220;foe.max_hp=220
	_check(battle.current_actor().id=="haniel","Haniel leads actual practice.")
	_check(battle.allies.size()==2 and battle.bond_gauges.get(Care.BOND,0)==100,"Adult bond available, no extra member.")
	game._party_battle_draw()
	game._set_combat_tab("bond")
	await _frames()
	for n in 4:
		var btn:=_button(game,"CombatAction_Bond_"+Care.BOND)
		if btn!=null and btn.is_visible_in_tree(): break
		var next:=_button(game,"CombatNextActions")
		if next==null or next.disabled: break
		next.pressed.emit()
		await _frames()
	await _tap(view,game,"CombatAction_Bond_"+Care.BOND)
	var cut=game.get_node_or_null("BondCinematic")
	_check(cut!=null,"Actual command opens Guardian cinematic.")
	if cut!=null:
		cut.timer.kill()
		_check(cut.art_beats.size()==4 and cut.fx.size()==4 and cut.voices.size()==4,"All authored plates and cues imported.")
		_check(cut.pose_texture_at(1,0)!=null and cut.pose_texture_at(1,2.5)!=null,"Companion sprite; not a normal ally.")
		cut._advance(1.4)
		_check(cut._actor_shift(1,100).y==0 if reduced else cut._actor_shift(1,100).y < -30,"Wyvern ascends; reduced motion safe.")
		cut._advance(float(cut.timing[4])+0.1)
		_check(cut.summary.visible,"True damage readout follows impact.")
		var captured:=Field.capture(battle)
		await _tap(view,game,"SkipBondAnimation")
		_check(Field.capture(battle)==captured,"Skipping doesn't repeat or cancel turn.")
	_check(battle.current_actor().id=="alric" and battle.bond_used.has(Care.BOND),"Haniel’s action only.")
	_check(Care.adult(game.save_data),"Practice doesn't change companion.")
	view.free();await _frames()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2);return
	_rules()
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:
		await _drive_quest(size,size.x==1280)
	await _guardian_ui(Vector2i(1280,720),false)
	await _guardian_ui(Vector2i(360,640),true)
	print("WYVERN TRUST failures: ",failures)
	quit(int(failures>0))
