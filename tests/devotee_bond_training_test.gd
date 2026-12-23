extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Content := preload("res://scripts/core/content_store.gd")
const Training := preload("res://scripts/core/training_engine.gd")
const Roster := preload("res://scripts/core/party_engine.gd")
const Battle := preload("res://scripts/core/party_battle_engine.gd")
const Field := preload("res://scripts/core/field_adventure.gd")
const Cutin := preload("res://scripts/core/bond_cinematic.gd")
const DEVO := "infernal_devotee_ally"
const BOND := "twin_cleavers_hell"
var failures := 0
func _initialize() -> void: _run.call_deferred()
func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures+=1
		push_error(msg)
func _settle() -> void:
	for i in 4: await process_frame
func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(2)
		return
	var game = Game.instantiate()
	root.add_child(game)
	await _settle()
	var save := Store.new_save()
	save.campaigns["love_beyond"] = {"opening_parts_completed":6,"party":{"active":["asmodeus",DEVO,"haniel"]}}
	game.save_data = save
	var profile: Dictionary = game._bond_profile({})
	_check(not profile.bond_definitions.any(func(d):return d.id==BOND),"Cannot unlock by reaching Part 6 alone.")
	var train := Training.new()
	var config := Content.read_dictionary("res://data/training/love_beyond.json")
	train.begin(config,save)
	_check(not train.can_train(DEVO,17),"Unrecruited cannot train.")
	save.campaigns.love_beyond["arc1_story_flags"] = {"bounty_devotee_recruited":true}
	save.campaigns.love_beyond["opening_parts_completed"] = 17
	game.save_data = save
	profile = game._bond_profile({},true)
	var defs: Array = profile.bond_definitions.filter(func(d):return d.id==BOND)
	_check(defs.size()==1,"Recruitment adds fifth bond exactly once.")
	if defs.is_empty():
		quit(1)
		return
	# Previously learned path is stable. Train new entries only.
	var old: Array = ["devotee_sunder","devotee_ember","devotee_resolve","devotee_reap"]
	save.campaigns.love_beyond["training"] = {DEVO:{"learned":old.duplicate(),"points":0}}
	train.begin(config,save)
	_check(train.next_move(DEVO,16).id=="devotee_breaker","Existing learned moves preserved; new training appended.")
	for i in 4: _check(bool(train.session(DEVO,16).ok),"Breaker training session.")
	_check(not train.can_train(DEVO,16) and train.next_move(DEVO,17).id=="devotee_tempest","Final skill retains chapter gate.")
	for i in 5: _check(bool(train.session(DEVO,17).ok),"Tempest training session.")
	train.write_to(save)
	_check(train.learned(DEVO)==old+["devotee_breaker","devotee_tempest"],"Both new moves learned in order.")
	var gear := Roster.new()
	gear.begin(save,Content.read_dictionary("res://data/party/love_beyond.json"))
	var sheets := {}
	for id in ["asmodeus",DEVO,"haniel"]:
		sheets[id]=gear.sheet(id,save)
	var first: Dictionary = sheets[DEVO]
	_check(first.battle_moves.any(func(m):return m.id=="devotee_tempest") and first.battle_moves.any(func(m):return m.id=="devotee_breaker"),"Moves reach combat catalog.")
	# Force each actual skill through authoritative combat without enemy phase.
	for move_id in ["devotee_breaker","devotee_tempest"]:
		var sheet := first.duplicate(true)
		sheet["speed"]=99
		sheet["moves"]=sheet.battle_moves.duplicate(true)
		var fight := Battle.new()
		fight.setup([DEVO,"haniel"],[],{DEVO:sheet,"haniel":sheets.haniel},["wild_boar","gray_wolf","wild_boar"],{"trained_tactics":true})
		for foe in fight.enemies: foe["hp"]=200
		_check(fight.current_actor().id==DEVO,"Devotee acts first.")
		_check(bool(fight.use_move(move_id,0).ok),"Learned move accepted.")
		if move_id=="devotee_breaker": _check(fight.enemies[0].exposed==7,"Breaker applies expose.")
		else: _check(fight.enemies[1].hp==191 and fight.enemies[2].hp==200,"Tempest splashes exactly one other foe.")
	# A full gauge, two partners, single enemy; preserve the third turn.
	sheets["asmodeus"]["speed"]=99
	sheets[DEVO]["speed"]=80
	sheets["haniel"]["speed"]=20
	var battle := Battle.new()
	battle.setup(["asmodeus",DEVO,"haniel"],[],sheets,["wild_boar","gray_wolf"],profile)
	for foe in battle.enemies:
		foe["max_hp"]=240
		foe["hp"]=240
	_check(battle.bond_options().any(func(d):return d.id==BOND and d.ready),"Full gauge is ready with both unused partners.")
	_check(bool(battle.use_bond(BOND,1).ok),"Bond resolves target 1.")
	_check(battle.enemies[0].hp==240 and battle.enemies[1].hp<240 and battle.enemies[1].weaken_percent==20,"Only selected foe damaged and staggered.")
	_check(battle.current_actor().id=="haniel" and battle.bond_used.has(BOND) and battle.bond_gauges[BOND]==0,"Both turns spent; third party unaffected.")
	_check(not battle.use_bond(BOND,1).ok,"Rapid reactivation rejected.")
	var copy := Battle.new()
	Field.restore(copy,JSON.parse_string(JSON.stringify(Field.capture(battle))))
	_check(copy.bond_used.has(BOND) and copy.bond_gauges[BOND]==0,"Save roundtrip keeps spend.")
	var cut := Cutin.new()
	root.add_child(cut)
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",false)
	cut.show_bond(defs[0],{},{"enemy_deltas":[-82],"enemy_labels":["Wolf"]})
	cut.timer.kill()
	_check(cut.art_beats.size()==4 and cut.fx.size()==4 and cut.voices.size()==4,"Four cut-ins, four effects and four sound cues installed.")
	for slot in 2:
		var poses: Dictionary = cut.pose_frames[slot]
		var seen := {}
		for pose in ["cleaver_ready","cleaver_slash","cleaver_reverse","cleaver_finish"]:
			var tex: Texture2D = poses.get(pose)
			_check(tex!=null,"Authored pose "+pose)
			if tex!=null:
				_check(tex.get_width()==204 and tex.get_height()==204 and tex.get_image().get_used_rect().end.y==201,"Consistent frame and foot anchor.")
				seen[hash(tex.get_image().get_data())]=true
		_check(seen.size()==4,"Distinct poses per actor.")
	_check(cut.pose_name_at(0,1.22)=="cleaver_slash" and cut.pose_name_at(1,1.66)=="cleaver_slash" and cut.pose_name_at(0,2.08)=="cleaver_reverse" and cut.pose_name_at(1,2.50)=="cleaver_reverse","Alternating barrage poses.")
	_check(cut.pose_name_at(0,3.15)=="cleaver_finish" and cut.pose_name_at(1,3.22)=="cleaver_slash","Finish cuts through after windup.")
	cut._advance(3.19); _check(not cut.summary.visible,"No premature HP readout.")
	cut._advance(3.24); _check(cut.summary.visible,"HP readout at final crosscut.")
	cut._finish()
	await _settle()
	game.free()
	await _settle()
	print("DEVOTEE BOND AND TRAINING failures: ",failures)
	quit(int(failures>0))
