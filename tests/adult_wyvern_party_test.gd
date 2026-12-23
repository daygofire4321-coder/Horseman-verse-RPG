extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Care:=preload("res://scripts/core/wyvern_care.gd")
const Content:=preload("res://scripts/core/content_store.gd")
const Party:=preload("res://scripts/core/party_engine.gd")
const Training:=preload("res://scripts/core/training_engine.gd")
const Battle:=preload("res://scripts/core/party_battle_engine.gd")
const Field:=preload("res://scripts/core/field_adventure.gd")
const ID:="household_wyvern"
const BOND:="guardian_of_the_heavens"
var failures:=0
func _initialize()->void:_run.call_deferred()
func _check(ok:bool,msg:String)->void:
	if not ok: failures+=1;push_error(msg)
func _frames()->void:
	for i in 5:await process_frame
func _base(adult:bool)->Dictionary:
	var s:=Save.new_save()
	s.campaigns["love_beyond"]={"opening_parts_completed":17,"field_outcomes":{"cliffside_wyvern":"fight"},
		"party":{"active":["haniel","alric",""]},"household_food":{"food":40,"hunger":0},
		"wyvern_companion":{"adopted":true,"quest":"completed","feeds":14 if adult else 7,"name":"Pebble"},
		"progression":{"haniel":{"level":5,"hp":132,"max_hp":132},"alric":{"level":5,"hp":132,"max_hp":132}}}
	return s
func _rules()->void:
	var s:=_base(false)
	var config:=Content.read_dictionary("res://data/party/love_beyond.json")
	var p:=Party.new();p.begin(s,config)
	_check(not p.is_unlocked(ID) and not p.assign(2,ID),"Juvenile cannot join.")
	s.campaigns.love_beyond.get_or_add("arc1_story_flags",{})["wyvern_adult_fighter"]=true
	p.begin(s,config);_check(not p.is_unlocked(ID),"False flag cannot bypass growth.")
	s.campaigns.love_beyond.wyvern_companion.feeds=14
	Care.ensure_fighter_progress(s);p.begin(s,config)
	_check(p.is_unlocked(ID) and p.active==["haniel","alric",""],"Adult available but no auto-assignment.")
	var wr:=p.sheet(ID,s)
	_check(wr.name=="Pebble" and wr.level==5 and wr.max_hp==148 and wr.hp==148,"Name and starting sheet.")
	_check(p.assign(2,ID),"Wyvern uses normal roster slot.")
	p.write_to(s);p.begin(s,config)
	_check(p.active[2]==ID,"Assignment persists.")
	var tr:=Training.new();tr.begin(Content.read_dictionary("res://data/training/love_beyond.json"),s)
	for i in 3:_check(tr.session(ID,17).ok,"Train Sky Dive.")
	tr.write_to(s);wr=p.sheet(ID,s)
	_check(wr.battle_moves.any(func(m):return m.id=="wyvern_dive"),"Learned move in combat.")
	# Simulate both modes, including the loophole of switching in/out during an outing.
	var sheets:={"haniel":p.sheet("haniel",s),"alric":p.sheet("alric",s),ID:wr}
	sheets.haniel.speed=99;sheets[ID].speed=80;sheets.alric.speed=10
	var profile:={"bond_enabled":true,"bond_definitions":[Care.bond_definition(s)],"bond_practice":true,"enemy_damage_multiplier":0.0}
	var enemies:=[{"id":"dummy","name":"Dummy","max_hp":300,"ai":{"damage":0}}]
	var active:=Battle.new();active.setup(["haniel",ID,"alric"],[],sheets,enemies,profile)
	var option:Dictionary=active.bond_options().filter(func(b):return b.id==BOND)[0]
	_check(not option.companion and option.guardian_fielded and option.power==38 and option.ready,"Fielded form costs both turns.")
	_check(active.use_bond(BOND).ok and active.current_actor().id=="alric","Fielded Bond consumes Haniel and the wyvern.")
	_check(active.bond_spent.has(ID) and not active.use_bond(BOND).ok,"No repeat activation.")
	var out:=Battle.new();out.setup(["haniel","alric"],[ID],sheets,enemies,profile)
	_check(out.bond_options()[0].companion,"Reserve is optional household mode at start.")
	_check(out.use_bond(BOND).ok and out.current_actor().id=="alric" and not out.bond_spent.has(ID),"Benched companion uses only Haniel’s turn.")
	_check(out.switch_with_reserve(ID).ok,"Can bring in wyvern later.")
	_check(out.bond_used.has(BOND) and not out.bond_definitions[0].companion,"Switch cannot farm a second bond.")
	var switch:=Battle.new();switch.setup(["haniel",ID],["alric"],sheets,enemies,profile)
	switch.use_move("divine_arrow",0)
	_check(switch.current_actor().id==ID and switch.switch_with_reserve("alric").ok,"Can switch out fielded wyvern.")
	_check(not switch.bond_options()[0].companion and not switch.bond_options()[0].ready,"No free household summon after field exit.")
	var resumed:=Battle.new();Field.restore(resumed,JSON.parse_string(JSON.stringify(Field.capture(switch))))
	_check(not resumed.bond_definitions[0].companion and resumed.bond_definitions[0].guardian_fielded,"Fielded state survives reload.")
	var down:=Battle.new();down.setup(["haniel",ID,"alric"],[],sheets,enemies,profile)
	down.allies[1].hp=0
	_check(not down.bond_options()[0].ready and not down.bond_options()[0].companion,"KO'd active companion cannot be summoned for free.")
func _ui(size:Vector2i)->void:
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var game=Game.instantiate();view.add_child(game);await _frames()
	game.save_data=_base(true);game.selected_campaign="love_beyond";game.party_disable_disk_writes=true
	_check(game._pause_team_data("").roster.has(ID),"Real Team Edit shows adult.")
	_check(game._pause_team_data("").names[ID]=="Pebble","Chosen name displayed.")
	_check(game._pause_team_assign(2,ID)=="","Assign through actual editor action.")
	game._party_battle_start("cliffside_alley")
	var fight:RefCounted=game.party_battle
	for foe in fight.enemies:foe.hp=220;foe.max_hp=220
	game._party_battle_draw();await _frames()
	var sprite:=game.find_child("BattlerSprite_"+ID,true,false) as TextureRect
	_check(sprite!=null and sprite.texture!=null and not sprite.flip_h,"Correct adult sprite faces right.")
	_check(fight.allies.size()==3 and fight.allies.any(func(a):return a.id==ID and a.name=="Pebble"),"Real party contains named wyvern.")
	# The actual Bond action is ready on Haniel's turn.
	var actor:Dictionary=fight.current_actor()
	_check(actor.id=="haniel" or actor.id==ID,"A partner leads.")
	game._set_combat_tab("bond")
	await _frames()
	for i in 4:
		var action:=game.find_child("CombatAction_Bond_"+BOND,true,false) as Button
		if action!=null and action.is_visible_in_tree():break
		var next:=game.find_child("CombatNextActions",true,false) as Button
		if next==null or next.disabled:break
		next.pressed.emit();await _frames()
	var btn:=game.find_child("CombatAction_Bond_"+BOND,true,false) as Button
	_check(btn!=null and btn.is_visible_in_tree() and not btn.disabled and "both turns" in btn.text,"Fielded bond card reflects cost.")
	if btn!=null and not btn.disabled:
		var point:=btn.get_global_rect().get_center()
		_check(Rect2(Vector2.ZERO,Vector2(size)).grow(2).encloses(btn.get_global_rect()),"Bond button fits.")
		for d in [true,false]:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if d else 0;e.pressed=d;e.position=point;e.global_position=point;view.push_input(e,true)
		await _frames()
		var cut=game.get_node_or_null("BondCinematic")
		_check(cut!=null,"Actual user action opens guardian.")
		if cut!=null:
			_check(cut.pose_texture_at(1,0)!=null and cut.pose_texture_at(1,2.5)!=null,"Custom adult frames in cutscene.")
			cut._finish()
		_check(fight.current_actor().id=="alric" and fight.bond_used.has(BOND),"Remaining third ally keeps action.")
	view.free();await _frames()
func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	_rules()
	await _ui(Vector2i(1280,720))
	await _ui(Vector2i(360,640))
	await _ui(Vector2i(740,380))
	print("ADULT WYVERN PARTY failures: ",failures)
	quit(int(failures>0))
