extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Home:=preload("res://scripts/core/household_projects.gd")
const Food:=preload("res://scripts/core/household_food.gd")
const Cook:=preload("res://scripts/core/cooking.gd")
const F:=preload("res://scripts/core/figurines.gd")
const Work:=preload("res://scripts/core/carpentry.gd")
const Garden:=preload("res://scripts/core/ingredient_garden.gd")
const Fish:=preload("res://scripts/core/fishing.gd")
const Care:=preload("res://scripts/core/wyvern_care.gd")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String):
	if not ok:failures+=1;push_error(note)
func settle(n:int=6):
	for i in n:await process_frame
func node(g:Node,id:String)->Button:return g.find_child(id,true,false) as Button
func tap(v:SubViewport,g:Node,id:String,pages:Array=["RoutineNextPage","CampaignPageNext","TownNext"])->void:
	await settle()
	var b:=node(g,id)
	for i in 15:
		if b!=null and b.is_visible_in_tree():break
		var advance:Button
		for p in pages:
			var n:=node(g,p)
			if n!=null and n.is_visible_in_tree() and not n.disabled:advance=n;break
		if advance==null:break
		advance.pressed.emit();await settle();b=node(g,id)
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Reachable "+id+" at "+str(v.size))
	if b==null or not b.is_visible_in_tree() or b.disabled:return
	var rect:=b.get_global_rect()
	check(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(rect),"Fits "+id+" "+str(rect))
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=rect.get_center();e.global_position=e.position;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;v.push_input(e,true);await settle(1)
	await settle()
func disk()->PackedByteArray:return FileAccess.get_file_as_bytes(Save.Slots.file_path(Save.SAVE_PATH))
func fixture(stage:int=6,adopted:=true)->Dictionary:
	var d:=Save.new_save();d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":stage},"household_food":{"food":32,"hunger":30},"interludes":{"homestead_asmodeus":{"gardening_sessions":4},"homestead_haniel":{"woodwork_sessions":12}}}
	if adopted:
		d.campaigns.love_beyond.field_outcomes={"cliffside_wyvern":"fight"};d.campaigns.love_beyond.wyvern_companion={"adopted":true,"name":"Bramble","feeds":3}
	return d
func hub(size:Vector2i,stage:int,adopted:bool):
	check(Save.write_save(fixture(stage,adopted)),"fixture")
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	var before:=disk();var actions:int=g.interlude_engine.state.actions_left
	await tap(v,g,"DailyHomesteading")
	var map:Control=g.find_child("HomesteadLocationMap",true,false)
	check(map!=null and map.art.resource_path.ends_with(Home.art(g.save_data)),"Real growing background stage "+str(stage))
	check(map.pins.size()==(9 if adopted else 8),"Map only includes adopted wyvern")
	check(g.find_child("DailyKitchen",true,false)==null and g.find_child("DailyFishing",true,false)==null,"Removed clustered daily controls")
	for i in map.pins.size():
		var bounds:Rect2=map.pins[i].get_global_rect()
		check(Rect2(Vector2.ZERO,Vector2(size)).grow(2).encloses(bounds),"Pin fits "+str(map.pins[i].name))
		for j in range(i+1,map.pins.size()):
			check(not bounds.intersects(map.pins[j].get_global_rect()),"No pin overlap "+str(map.pins[i].name)+" / "+str(map.pins[j].name)+" "+str(size))
	await tap(v,g,"HomesteadPin_Kitchen")
	check(g._market_view_key=="home_kitchen","Actual kitchen map click")
	await tap(v,g,"HomeKitchenBack")
	check(g._market_view_key=="homestead_hub","Back to hub")
	await tap(v,g,"HomesteadPin_Fishing")
	check(g._market_view_key=="fishing_menu","Actual fishing map click")
	await tap(v,g,"MarketBack");check(g._market_view_key=="homestead_hub","Fishing returns to hub")
	await tap(v,g,"HomesteadPin_Decor")
	check(g._market_view_key=="carpentry_decor","Actual cave decorating map click")
	await tap(v,g,"MarketBack");check(g._market_view_key=="homestead_hub","Decor returns straight to hub")
	await tap(v,g,"HomesteadHubBack")
	check(g.interlude_engine.state.actions_left==actions and disk()==before,"Navigation spends no actions or gold and writes no save")
	v.free()
func sandbox(size:Vector2i,all:bool):
	var original:=Save.new_save();original.campaigns["love_beyond"]={"opening_parts_completed":1,"economy":{"gold":3}}
	check(Save.write_save(original),"original save")
	var before:=disk()
	var bakpath:=Save.Slots.file_path(Save.BACKUP_PATH);var backup:=FileAccess.get_file_as_bytes(bakpath) if FileAccess.file_exists(bakpath) else PackedByteArray()
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._show_love_extras();await settle()
	await tap(v,g,"LoveHomesteadTestLab")
	var ids:=["kitchen","garden","fishing","carpentry","carve","volume","decor","shelf","wyvern"] if all else ["kitchen","volume"]
	for id:String in ids:
		await tap(v,g,"HomeTest_"+id,["CampaignPageNext"])
		check(g._home_test_active and g._completed_story_part()>=9,"Extras launch from uncleared campaign "+id)
		match id:
			"kitchen":
				check(g._market_view_key=="home_cook" and not Cook.job(g.save_data).is_empty(),"Real hands-on kitchen")
				g._home_cooking_next(int(Cook.job(g.save_data).token))
				check(Cook.job(g.save_data).cuts.size()==1,"Test chop is interactive")
			"garden":
				check(g._market_view_key=="ingredient_garden","Real ingredient garden")
				g._garden_plot("bed_1");g._garden_action("bed_1",0,"harvest","")
				check(Garden.plot(g.save_data,"bed_1").is_empty(),"Test harvest is interactive")
			"fishing":
				check(g._market_view_key=="fishing_water","Real fishing location")
				g._fishing_cast(false)
				check(not Fish.read(g.save_data).job.is_empty(),"Test cast is interactive")
			"carpentry":
				check(g._market_view_key=="carpentry_work" and Work.read(g.save_data).active.id=="bench","Real bench project")
				var j:Dictionary=Work.read(g.save_data).active
				g._carpentry_mark(int(j.token),0,0)
				check(Work.read(g.save_data).active.hits.has(0),"Test woodwork is interactive")
			"carve":
				check(g._market_view_key=="figurine_work" and not F.read(g.save_data).active.is_empty(),"Real 2D carving")
			"volume":
				var lab=g._volume_lab
				check(is_instance_valid(lab) and lab.practice_fixture,"Real 3D lab labelled test")
				if is_instance_valid(lab):
					lab._pick_tool(0);lab._stroke(lab.camera.unproject_position(Vector3(-.7,.5,1)))
					check(lab.removed>0,"Test volume stroke")
					g._figure_volume_checkpoint(lab.snapshot());g._figure_volume_exit(lab.snapshot());await settle()
			"decor":check(g._market_view_key=="carpentry_decor","Real decorating")
			"shelf":check(g._market_view_key.begins_with("figurine_shelf"),"Real shelf display")
			"wyvern":
				check(g._market_view_key=="wyvern_care","Real care menu")
				g._wyvern_feed(true);check(Care.read(g.save_data).feeds==4,"Test wyvern feeds")
		if g._home_test_active:g._pause_exit();await settle()
		check(not g._home_test_active and g._completed_story_part()==1,"Original campaign restored after "+id)
		check(disk()==before,"Original disk bytes unchanged after "+id)
		check((FileAccess.get_file_as_bytes(bakpath) if FileAccess.file_exists(bakpath) else PackedByteArray())==backup,"Backup bytes unchanged after "+id)
		# Open the test list again from its first page so paged buttons remain reachable.
		g._home_test_shortcuts();await settle()
	v.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	await hub(Vector2i(1280,720),0,false)
	await hub(Vector2i(740,380),4,true)
	await hub(Vector2i(360,640),6,true)
	await sandbox(Vector2i(1280,720),true)
	await sandbox(Vector2i(360,640),false)
	print("HOMESTEAD NAVIGATION failures: ",failures)
	quit(1 if failures else 0)
