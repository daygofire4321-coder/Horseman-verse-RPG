extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Life:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
const Projects:=preload("res://scripts/core/household_projects.gd")
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,note:String)->void:
	if not ok: failures+=1;push_error(note)
func settle()->void:
	for i in range(5):await process_frame
func tap(view:SubViewport,button:Button)->void:
	check(button!=null and button.is_visible_in_tree() and not button.disabled,"Visible action")
	if button==null or button.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Fits %s %s" % [button.name,view.size])
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=button.get_global_rect().get_center();e.global_position=e.position;view.push_input(e,true)
	await settle()
func find_page(view:SubViewport,g:Node,id:String,next:String)->Button:
	for i in range(15):
		var b:=g.find_child(id,true,false) as Button
		if b!=null and b.is_visible_in_tree():return b
		var n:=g.find_child(next,true,false) as Button
		if n==null or n.disabled:break
		await tap(view,n)
	return null
func fixture(stage:int=0,adopted:bool=false)->Dictionary:
	var data:=Save.new_save()
	data.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":200},
		"interludes":{"homestead_asmodeus":{"gardening_sessions":2},"homestead_haniel":{"woodwork_sessions":12}},
		"home_projects":{"stage":stage,"timber_spent":0},"household_food":{"food":10,"hunger":50},
		"progression":{"asmodeus":{"hp":50,"max_hp":100,"level":3,"xp":0},"haniel":{"hp":50,"max_hp":100,"level":3,"xp":0}}}
	if adopted:data.campaigns.love_beyond["wyvern_companion"]={"adopted":true,"name":"Bramble","feeds":14}
	return data
func core()->void:
	var d:=fixture()
	var orig:=d.duplicate(true)
	check(Life.garden(d).kind=="plant","Old save gets empty plot")
	var planted:=Life.tend(d,"plant",0,0)
	check(d==orig and not planted.is_empty(),"Transaction clones")
	check(Life.garden(planted).kind=="wait","Cannot harvest immediately")
	check(Life.tend(planted,"plant",0,0).is_empty(),"Stale planting blocked")
	planted.campaigns.love_beyond["adventures"]={"day":1}
	check(Life.garden(planted).kind=="wait","One dawn not enough")
	planted.campaigns.love_beyond.adventures.day=2
	check(Life.garden(planted).kind=="harvest","Two dawns ripe")
	var harvest:=Life.tend(planted,"harvest",0,2)
	check(int(Food.read(harvest).food)==14 and Life.read(harvest).plots[0]==-1,"Harvest exactly four")
	check(Life.tend(harvest,"harvest",0,2).is_empty(),"No harvest duplication")
	var expanded:=fixture(4)
	check(Life.garden(expanded)["yield"]==5 and Life.read(expanded).plots.size()==2,"Expansion yields two beds")
	expanded=Life.tend(expanded,"plant",0,0)
	expanded=Life.tend(expanded,"plant",1,0)
	expanded.campaigns.love_beyond["adventures"]={"day":3}
	check(Life.garden(expanded).kind=="harvest","Ripe crops never expire")
	Food.write(expanded,{"food":98,"hunger":0})
	check(Life.garden(expanded).kind=="wait" and Life.tend(expanded,"harvest",0,3).is_empty(),"Full pantry never wastes crop")
	Food.write(expanded,{"food":89,"hunger":0})
	expanded=Life.tend(expanded,"harvest",0,3)
	expanded=Life.tend(expanded,"harvest",1,3)
	check(Food.read(expanded).food==99,"Capacity respected")
	# Project order and legacy currency/lessons preserved, materials paid once.
	var build:=fixture(3)
	build=Projects.contribute(build,3)
	check(Projects.stage(build)==4 and Projects.status(build).timber==10,"Two timber consumed for expanded beds")
	check(Projects.contribute(build,3).is_empty(),"Stale project cannot repeat")
	build=Projects.contribute(build,4)
	check(Projects.stage(build)==5 and Food.capacity(Food.read(build))==129,"Pantry applies new capacity")
	var ledger:=Food.read(build);Food.add_food(ledger,150);Food.write(build,ledger)
	check(Food.read(build).food==129,"Large pantry survives roundtrip")
	build=Projects.contribute(build,5)
	check(Projects.stage(build)==6 and Projects.status(build).next.is_empty(),"No wyvern spoiler/gate")
	build.campaigns.love_beyond["wyvern_companion"]={"adopted":true}
	check(Projects.status(build).next.name=="Wyvern Roost","Roost only after adoption")
	build=Projects.contribute(build,6)
	check(Projects.stage(build)==7 and Projects.status(build).next.is_empty(),"Seven total completed, no duplicate")
	var meal:=Life.cook(fixture(),"root_stew",0)
	check(Food.read(meal).food==8 and Food.read(meal).hunger==0 and Food.damage_bonus(Food.read(meal))==3,"Stew costs two, relieves hunger, bonus additive")
	check(Life.cook(meal,"root_stew",0).is_empty(),"One meal per shared day")
	check(Life.cook(fixture(),"hearty_roast",0).is_empty(),"Roast requires pantry")
	var roast:=Life.cook(fixture(5),"hearty_roast",0)
	check(Food.read(roast).food==7 and Food.damage_bonus(Food.read(roast))==4,"Roast costs three, bonus")
	roast.campaigns.love_beyond["adventures"]={"day":1}
	check(Food.damage_bonus(Food.read(roast))==2 and Life.cook(roast,"hearty_roast",0).is_empty(),"Expired at dawn, stale callback rejected")
	check(Life.moments(harvest).any(func(m):return m.id=="harvest"),"First harvest unlocks a scene")
	check(Life.moments(build).any(func(m):return m.id=="roost"),"Roost unlocks personalized scene")
func shape(size:Vector2i)->void:
	check(Save.write_save(fixture(3,true)),"Write existing stage 3 save")
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var g:=Game.instantiate();view.add_child(g);g.selected_campaign="love_beyond"
	g._enter_homestead("asmodeus");await settle()
	if size.x==1280:
		var before:=Save.load_save()
		if FileAccess.file_exists(Save.BACKUP_PATH):DirAccess.remove_absolute(Save.BACKUP_PATH)
		check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Obstruct backup")
		g._take_interlude_action("garden")
		check(Save.load_save()==before and g.interlude_engine.state.actions_left==3 and Life.garden(g.save_data).kind=="plant","Save failure rolls back crop and action")
		g._ordinary_tomorrow()
		check(Life.day(g.save_data)==0 and Food.read(g.save_data).hunger==50,"Failed dawn cannot age crops or hunger")
		check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Restore backup")
		await settle()
	var garden:=await find_page(view,g,"Daily_action_garden","RoutineNextPage")
	await tap(view,garden)
	check(Life.garden(g.save_data).kind=="wait" and g.interlude_engine.state.actions_left==2,"Real plant uses one action")
	check(Life.read(Save.load_save()).plots[0]==0,"Plant persisted")
	g._enter_homestead("haniel");await settle()
	check(Life.day(g.save_data)==0 and Life.garden(g.save_data).kind=="wait","POV cannot age garden")
	g._take_interlude_action("woodwork")
	check(Projects.status(g.save_data).timber==13,"Actual woodworking earns one timber")
	g._ordinary_tomorrow()
	g._enter_homestead("asmodeus")
	check(g.interlude_engine.state.actions_left==3 and Life.day(g.save_data)==1,"Shared dawn refreshes actions once")
	g._take_interlude_action("rest")
	g._enter_homestead("haniel")
	g._enter_homestead("asmodeus")
	check(g.interlude_engine.state.actions_left==2,"Switching cannot refresh same-day actions")
	g._ordinary_tomorrow()
	check(Life.day(g.save_data)==2,"Two real dawns")
	await settle()
	garden=await find_page(view,g,"Daily_action_garden","RoutineNextPage")
	await tap(view,garden)
	check(Food.read(g.save_data).food==15 and Life.read(g.save_data).harvests==1,"Real harvest adds upgraded five")
	var manage:=g.find_child("RoutineManageTab",true,false) as Button
	await tap(view,manage)
	var kitchen:=await find_page(view,g,"DailyKitchen","RoutineNextPage")
	await tap(view,kitchen)
	if size.x==1280:
		var before:=Save.load_save()
		if FileAccess.file_exists(Save.BACKUP_PATH):DirAccess.remove_absolute(Save.BACKUP_PATH)
		check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Block kitchen backup")
		g._home_cook("root_stew",Life.day(g.save_data))
		check(Save.load_save()==before and Food.read(g.save_data).food==15 and Life.read(g.save_data).meal_day==-1,"Cooking rollback")
		check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Restore kitchen backup")
		await settle()
	var stew:=await find_page(view,g,"HomeCook_root_stew","CampaignPageNext")
	await tap(view,stew)
	check(Food.read(g.save_data).food==13 and Food.damage_bonus(Food.read(g.save_data))==1,"Real kitchen: food and bonus")
	check(Life.read(Save.load_save()).meal_day==2,"Meal save durable")
	await tap(view,await find_page(view,g,"HomeKitchenBack","CampaignPageNext"))
	g._show_home_moments();await settle()
	var scene:=await find_page(view,g,"HomeMoment_harvest","CampaignPageNext")
	await tap(view,scene)
	await tap(view,await find_page(view,g,"HomeMomentDone","CampaignPageNext"))
	check(Life.read(Save.load_save()).seen.has("harvest"),"Domestic scene persisted")
	g._show_home_projects();await settle()
	for i in range(3,7):
		var project:=await find_page(view,g,"HomeProjectContribute","CampaignPageNext")
		await tap(view,project)
		check(Projects.stage(g.save_data)==i+1 and g.current_curated_image==Projects.art(g.save_data),"Actual upgrade and art "+str(i+1))
		check(Projects.stage(Save.load_save())==i+1,"Upgrade persisted")
	g._enter_homestead("haniel")
	g.interlude_engine.state.hp=20
	g.save_data.campaigns.love_beyond.progression.asmodeus.hp=15
	g._take_interlude_action("rest")
	check(g.interlude_engine.state.hp==70,"Rest nook restores 50")
	check(int(g.save_data.campaigns.love_beyond.progression.asmodeus.hp)==65,"Active companion also benefits from same rest")
	g._ordinary_tomorrow()
	check(not Food.read(g.save_data).has("meal_bonus"),"Bonus expired after real day")
	check(g.save_data.campaigns.love_beyond.opening_parts_completed==9,"No canonical progress changes")
	view.free()
func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	for size in [Vector2i(1280,720),Vector2i(360,640),Vector2i(740,380)]:
		await shape(size)
	print("HOMESTEAD LIFE failures: ",failures)
	quit(1 if failures else 0)
