extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Work:=preload("res://scripts/core/carpentry.gd")
const Home:=preload("res://scripts/core/household_projects.gd")
var failures:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func settle()->void:
	for i in range(5):await process_frame
func fixture(part:int=14)->Dictionary:
	var s:=Save.new_save()
	s.campaigns["love_beyond"]={"opening_parts_completed":part,"economy":{"gold":30},"home_projects":{"stage":3,"timber_spent":0},
		"interludes":{"homestead_haniel":{"woodwork_sessions":20},"homestead_asmodeus":{"gardening_sessions":2}}}
	return s
func model()->void:
	var s:=fixture();var original:=s.duplicate(true)
	var c:=Work.begin(s,"table")
	check(not c.is_empty() and Home.status(c).timber==18 and s==original,"Reserve material once on copy")
	check(Work.begin(c,"table").is_empty() and Work.begin(c,"bench").is_empty(),"Only one active job")
	var token:=int(Work.read(c).active.token)
	check(Work.mark(c,token,1,0).is_empty(),"Wrong stage rejected")
	c=Work.mark(c,token,0,0)
	check(Work.mark(c,token,0,0).is_empty(),"No duplicate mark")
	check(Work.cancel(c,token+1).is_empty(),"Stale cancel")
	var canceled:=Work.cancel(c,token)
	check(Home.status(canceled).timber==20 and Work.read(canceled).active.is_empty(),"Cancel returns reserved timber")
	check(Work.cancel(canceled,token).is_empty(),"Refund cannot duplicate")
	for id:String in Work.RECIPES:
		if not Work.can_start(canceled,id):check(false,"Recipe available "+id);return
		canceled=Work.begin(canceled,id)
		var j:Dictionary=Work.read(canceled).active
		token=int(j.token)
		for step in range(5):
			if step==4:
				check(Work.mark(canceled,token,step,0).is_empty(),"Finish choice required")
				canceled=Work.finish_choice(canceled,token,"wax")
			for point in Work.points(step).size():
				canceled=Work.mark(canceled,token,step,point)
				check(not canceled.is_empty(),"Valid action "+id)
		check(Work.read(canceled).active.is_empty(),"Job complete")
	check(Work.read(canceled).owned.size()==6 and Home.status(canceled).timber==11,"Six unique furniture pieces; practice free")
	check(Work.begin(canceled,"table").is_empty(),"Cannot duplicate owned item")
	check(Work.begin(canceled,"practice")!= {},"Unlimited free practice")
	var placed:=Work.place(canceled,"table","left")
	placed=Work.place(placed,"table","right")
	check(not Work.read(placed).placed.has("left") and Work.read(placed).placed.right=="table","Move not duplicate")
	placed=Work.place(placed,"bench","right")
	check(Work.read(placed).owned.has("table") and Work.read(placed).placed.right=="bench","Replacement stores old item")
	placed=Work.place(placed,"","right")
	check(Work.read(placed).placed.is_empty(),"Store clears slot")
	check(Work.place(placed,"unowned","left").is_empty(),"Unknown item not created")
func button(view:SubViewport,b:Button)->void:
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Button available")
	if b==null or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Fits %s %s" % [b.name,view.size])
	var pos:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=pos;e.global_position=pos;view.push_input(e,true)
	await settle()
func find_page(view:SubViewport,g:Node,id:String,next:String)->Button:
	for i in range(12):
		var b:=g.find_child(id,true,false) as Button
		if b!=null and b.is_visible_in_tree():return b
		var n:=g.find_child(next,true,false) as Button
		if n==null or n.disabled:break
		await button(view,n)
	return null
func pointer(view:SubViewport,pos:Vector2,touch:bool,down:bool)->void:
	if touch:
		var e:=InputEventScreenTouch.new();e.index=0;e.position=pos;e.pressed=down;view.push_input(e,true)
	else:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=pos;e.global_position=pos;view.push_input(e,true)
func drag(view:SubViewport,start:Vector2,finish:Vector2,touch:bool)->void:
	pointer(view,start,touch,true)
	if touch:
		var e:=InputEventScreenDrag.new();e.index=0;e.position=finish;e.relative=finish-start;view.push_input(e,true)
	else:
		var e:=InputEventMouseMotion.new();e.button_mask=MOUSE_BUTTON_MASK_LEFT;e.position=finish;e.relative=finish-start;view.push_input(e,true)
	pointer(view,finish,touch,false)
	await settle()
func mark(view:SubViewport,g:Node,index:int,touch:bool)->void:
	var surface:=g.find_child("CarpentryCanvas",true,false) as Control
	check(surface!=null and surface.is_visible_in_tree(),"Interactive surface")
	if surface==null:return
	var p:Vector2=surface.get_global_transform()*surface.call("hit_position",index)
	pointer(view,p,touch,true);pointer(view,p,touch,false);await settle()
func run_shape(size:Vector2i,touch:bool)->void:
	check(Save.write_save(fixture()),"Fixture written")
	var view:=SubViewport.new();view.size=size;root.add_child(view)
	var g:=Game.instantiate();view.add_child(g);g.selected_campaign="love_beyond"
	g._enter_homestead("haniel");await settle()
	await button(view,await find_page(view,g,"DailyHomesteading","RoutineNextPage"))
	await button(view,g.find_child("HomesteadPin_Carpentry",true,false) as Button)
	await button(view,g.find_child("CarpentryRecipes",true,false) as Button)
	await button(view,g.find_child("CarpentryBuild_table",true,false) as Button)
	check(Work.read(Save.load_save()).active.id=="table","Actual build begins and saves")
	var before:=Save.load_save()
	if size.x==1280:
		if FileAccess.file_exists(Save.BACKUP_PATH):DirAccess.remove_absolute(Save.BACKUP_PATH)
		check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Block backup")
		await mark(view,g,0,touch)
		check(Work.read(g.save_data).active.hits.is_empty() and Save.load_save()==before,"Failed interactive mark rolls back")
		check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Unblock backup")
	for i in range(3):await mark(view,g,i,touch)
	check(int(Work.read(g.save_data).active.step)==1,"Measure finished via "+str(touch))
	var surface:=g.find_child("CarpentryCanvas",true,false) as Control
	var a:Vector2=surface.get_global_transform()*surface.call("hit_position",0)
	var b:Vector2=surface.get_global_transform()*surface.call("hit_position",3)
	await drag(view,a,b,touch)
	check(int(Work.read(g.save_data).active.step)==2,"One actual drag saws across all marks")
	# Reload in the middle of the build, with the same material reservation.
	var save:=Save.load_save()
	g.set("save_data",save);g.call("_carpentry_work");await settle()
	for i in range(4):await mark(view,g,i,touch)
	check(int(Work.read(g.save_data).active.step)==3,"Assembly persists and advances")
	for pair in [[0,2],[3,5]]:
		surface=g.find_child("CarpentryCanvas",true,false) as Control
		a=surface.get_global_transform()*surface.call("hit_position",pair[0])
		b=surface.get_global_transform()*surface.call("hit_position",pair[1])
		await drag(view,a,b,touch)
	check(int(Work.read(g.save_data).active.step)==4,"Sanding accepts gestures")
	await button(view,g.find_child("CarpentryFinish_oil",true,false) as Button)
	for i in range(5):await mark(view,g,i,touch)
	check(Work.read(Save.load_save()).owned.get("table")=="oil" and Work.read(g.save_data).active.is_empty(),"Finished piece exactly once")
	check(Home.status(g.save_data).timber==18 and g.interlude_engine.state.actions_left==3,"Only timber, no action or story cost")
	await button(view,g.find_child("CarpentryDecorate",true,false) as Button)
	await button(view,g.find_child("DecorNext",true,false) as Button)
	for slot:String in ["left","right"]:
		surface=g.find_child("CaveDecorCanvas",true,false) as Control
		check(surface!=null and Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(surface.get_global_rect()),"Decor canvas fits")
		var pos:Vector2=surface.get_global_transform()*surface.call("slot_position",slot)
		pointer(view,pos,touch,true);pointer(view,pos,touch,false);await settle()
	check(Work.read(Save.load_save()).placed.get("right")=="table" and not Work.read(g.save_data).placed.has("left"),"Actual pointer placement and move persisted")
	await button(view,g.find_child("DecorStore",true,false) as Button)
	surface=g.find_child("CaveDecorCanvas",true,false) as Control
	var pos:Vector2=surface.get_global_transform()*surface.call("slot_position","right")
	pointer(view,pos,touch,true);pointer(view,pos,touch,false);await settle()
	check(Work.read(g.save_data).placed.is_empty() and Work.read(g.save_data).owned.has("table"),"Store via pointer, no lost furniture")
	check(int(g.save_data.campaigns.love_beyond.opening_parts_completed)==14,"Canonical cursor unchanged")
	view.free()
func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	model()
	await run_shape(Vector2i(1280,720),false)
	await run_shape(Vector2i(360,640),true)
	await run_shape(Vector2i(740,380),true)
	print("CARPENTRY failures: ",failures)
	quit(1 if failures else 0)
