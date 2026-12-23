extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const F:=preload("res://scripts/core/figurines.gd")
const Art:=preload("res://scripts/core/figurine_art.gd")
const Shape:=preload("res://scripts/core/figurine_shape.gd")
const Home:=preload("res://scripts/core/household_projects.gd")
var fails:=0
func _initialize()->void:_run.call_deferred()
func check(ok:bool,note:String)->void:
	if not ok:fails+=1;push_error(note)
func settle()->void:
	for i in range(5):await process_frame
func fixture(stage:int=5)->Dictionary:
	var s:=Save.new_save()
	s.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":stage,"timber_spent":0},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":24}},"carpentry":{"owned":{"display":"wax","table":"wax"},"placed":{"right":"display","center":"table"}}}
	return s
func core()->void:
	check(F.catalog().size()==60,"60 actual unique patterns")
	for slot:String in F.SLOTS:check(F.parts(slot).size()==12,"12 "+slot)
	for id:String in F.catalog():
		var path:="res://assets/love_beyond/figurines/"+id+".png"
		check(ResourceLoader.exists(path,"Texture2D"),"Actual texture "+id)
		var tex:=Art.texture(id,"wood")
		check(tex!=null and tex.get_width()>40 and tex.get_height()>40,"Usable texture "+id)
	# Every authored part participates in a real normalized outline.
	for i in range(12):
		var design:Dictionary={"material":"wood"}
		for slot:String in F.SLOTS:design[slot]=F.parts(slot)[i].id
		var mask:=Shape.target(design)
		check(mask.size()>35 and mask.size()<Shape.GRID*Shape.GRID-35,"Valid outline for pattern family "+str(i))
		for row:Dictionary in Shape.layout(design):
			check(Rect2(Vector2.ZERO,Vector2.ONE).encloses(row.rect),"All modular attachments fit inside the block")
	var base:=fixture(0)
	check(not F.can_build(base),"Requires workshop")
	check(not F.material_unlocked(base,"stone"),"Stone locked")
	check(F.unlocked_count(base)<60,"Parts are collectible")
	var d:=fixture()
	var ready:=d.duplicate(true)
	var love:Dictionary=d.campaigns.love_beyond
	love["enemy_intel"]={"wild_boar":true,"gray_wolf":true,"forest_lynx":true,"grizzly_bear":true,"cliffside_wyvern":true}
	love["field_outcomes"]={"a":"done","b":"done","c":"done","d":"done","e":"done"}
	love.interludes.homestead_asmodeus.hunts=6
	love.home_projects.stage=6
	check(not F.unlocked(d,"wings_wyvern"),"Discovery alone cannot unlock wyvern")
	love.field_outcomes["cliffside_wyvern"]="fight"
	check(F.unlocked_count(d)==60,"Every pattern obtainable from real progress")
	check(not F.choose(d,"head","head_wyvern").size(),"Studio needed")
	var built:=F.build(d)
	check(F.read(built).built and Home.status(built).timber==22 and Home.status(built).gold==92,"Station costs exactly gold/timber")
	check(F.build(built).is_empty(),"Station cannot rebuy")
	check(not F.choose(built,"head","body_fox").size(),"Cross-slot ID rejected")
	for slot:String in F.SLOTS:
		var id:=str(F.parts(slot)[-1].id)
		built=F.choose(built,slot,id)
		check(not built.is_empty(),"Choose any unlocked component")
	built=F.choose(built,"material","metal")
	check(F.can_begin(built),"Metal unlocked and affordable")
	var started:=F.begin(built)
	check(Home.status(started).gold==84,"Metal reserves eight G")
	var token:=int(F.read(started).active.token)
	var j:Dictionary=F.read(started).active
	var target:=Shape.target(j.design)
	var waste:=Shape.allowed(j.design,0)
	check(target.size()>50 and waste.size()>50 and target.size()+waste.size()==Shape.GRID*Shape.GRID,"Real silhouette partitions entire block")
	check(F.sculpt_cells(started,token,0,[target[0],-1,99999]).is_empty(),"Protected shape cannot be chiseled away")
	var cut:=F.sculpt_cells(started,token,0,[waste[0],waste[1],waste[1]])
	check(F.progress(F.read(cut).active).size()==2,"A physical stroke removes only unique waste cells")
	check(F.sculpt_cells(cut,token,0,[waste[0]]).is_empty(),"Repeat stroke does not advance again")
	var legacy:Dictionary=j.duplicate(true)
	legacy.erase("cells");legacy.hits=[0,1]
	check(F.progress(legacy).size()>=floori(waste.size()*.5)-1,"Old numbered progress migrates to half the surface")
	var altered:Dictionary=j.design.duplicate(true);altered.head="head_rabbit"
	check(Shape.target(altered)!=target,"Different actual parts create different outlines")
	altered=j.design.duplicate(true);altered.material="wood"
	check(Shape.target(altered)==target,"Material does not change actual outline")
	check(F.begin(started).is_empty(),"No concurrent job")
	check(F.sculpt(started,token,1,0).is_empty(),"Wrong step rejected")
	started=F.sculpt(started,token,0,0)
	check(F.sculpt(started,token,0,0).is_empty(),"Unique mark")
	var canceled:=F.cancel(started,token)
	check(Home.status(canceled).gold==92 and F.cancel(canceled,token).is_empty(),"Cancel refunds once")
	started=F.begin(canceled)
	token=int(F.read(started).active.token)
	for step in range(3):
		for i in F.points(step).size():started=F.sculpt(started,token,step,i)
	check(F.read(started).active.stage==3,"Three gesture stages")
	var completed:=F.complete(started,token,"  Dragon rabbit  ")
	check(F.read(completed).collection.size()==1 and F.find(completed,token).name=="Dragon rabbit","Named sculpture")
	check(F.complete(completed,token,"Duplicate").is_empty(),"No repeat reward")
	check(F.find(completed,token).design.horns=="horns_antennae","Mixed component IDs persisted")
	var display:=F.display(completed,"niche",token)
	display=F.display(display,"display",token)
	check(not F.read(display).displayed.has("niche") and F.read(display).displayed.display==token,"Display can move")
	display=F.display(display,"display",-1)
	check(F.find(display,token).name=="Dragon rabbit" and F.read(display).displayed.is_empty(),"Removing display retains sculpture")
	check(F.display(display,"bookshelf",token).is_empty(),"Must build furniture to display there")
	check(F.read(ready).collection.is_empty(),"Older saves remain untouched")
	check(Art.texture("head_rabbit","stone")!=null and Art.texture("head_rabbit","metal")!=null,"Material textures generated")
func button(v:SubViewport,b:Button)->void:
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Visible usable button")
	if b==null or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(b.get_global_rect()),"Fits %s %s" % [b.name,v.size])
	var p:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.pressed=down;e.position=p;e.global_position=p;v.push_input(e,true)
	await settle()
func node(g:Node,id:String)->Button:return g.find_child(id,true,false) as Button
func find_page(v:SubViewport,g:Node,id:String,next:String)->Button:
	for i in range(12):
		var b:=node(g,id)
		if b!=null and b.is_visible_in_tree():return b
		var n:=node(g,next)
		if n==null or n.disabled:break
		await button(v,n)
	return null
func pointer(v:SubViewport,p:Vector2,touch:bool,down:bool)->void:
	if touch:
		var e:=InputEventScreenTouch.new();e.index=0;e.position=p;e.pressed=down;v.push_input(e,true)
	else:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;e.position=p;e.global_position=p;e.pressed=down;v.push_input(e,true)
func drag(v:SubViewport,a:Vector2,b:Vector2,touch:bool)->void:
	pointer(v,a,touch,true)
	if touch:
		var e:=InputEventScreenDrag.new();e.index=0;e.position=b;e.relative=b-a;v.push_input(e,true)
	else:
		var e:=InputEventMouseMotion.new();e.button_mask=MOUSE_BUTTON_MASK_LEFT;e.position=b;e.global_position=b;e.relative=b-a;v.push_input(e,true)
	pointer(v,b,touch,false);await settle()
func at(g:Node,i:int)->Vector2:
	var c:=g.find_child("FigurineWorkSurface",true,false) as Control
	check(c!=null and c.is_visible_in_tree(),"Actual gesture canvas visible")
	if c==null:return Vector2.ZERO
	return c.get_global_transform()*c.call("hit_position",i)
func sweep(v:SubViewport,g:Node,step:int,touch:bool)->void:
	for y in [2,7,12,17,22,27]:
		if int(F.read(g.save_data).active.get("stage",-1))!=step:return
		var a:=at(g,y*Shape.GRID)
		var b:=at(g,y*Shape.GRID+Shape.GRID-1)
		await drag(v,a,b,touch)

func ui(size:Vector2i,touch:bool)->void:
	check(Save.write_save(fixture()),"Save fixture")
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g:=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond"
	g._enter_homestead("haniel");await settle()
	await button(v,await find_page(v,g,"DailyHomesteading","RoutineNextPage"))
	await button(v,node(g,"HomesteadPin_Figurines"))
	await button(v,node(g,"FigureBuildStation"))
	await button(v,node(g,"FigureDesign"))
	await button(v,node(g,"FigureSlot_head"))
	check(node(g,"FigurePart_head_wolf").disabled,"Unknown wolf locked")
	await button(v,node(g,"FigurePart_head_fox"))
	await button(v,node(g,"MarketBack"))
	await button(v,node(g,"FigureSlot_wings"))
	await button(v,node(g,"FigurePart_wings_sparrow"))
	await button(v,node(g,"MarketBack"))
	await button(v,node(g,"FigureMaterials"))
	await button(v,node(g,"FigureMaterial_stone"))
	await button(v,node(g,"MarketBack"))
	check(F.read(Save.load_save()).draft.head=="head_fox" and F.read(Save.load_save()).draft.wings=="wings_sparrow","Draft persists")
	await button(v,node(g,"FigureStart"))
	check(F.read(Save.load_save()).active.design.material=="stone","Stone reserved")
	if size.x==1280:
		var before:=Save.load_save()
		if FileAccess.file_exists(Save.BACKUP_PATH):DirAccess.remove_absolute(Save.BACKUP_PATH)
		check(DirAccess.make_dir_absolute(Save.BACKUP_PATH)==OK,"Block save")
		var p:=at(g,0);pointer(v,p,touch,true);pointer(v,p,touch,false);await settle()
		check(F.progress(F.read(g.save_data).active).is_empty() and Save.load_save()==before,"Stroke rollback")
		check(DirAccess.remove_absolute(Save.BACKUP_PATH)==OK,"Unblock save")
	await drag(v,at(g,0),at(g,Shape.GRID-1),touch)
	check(F.read(g.save_data).active.stage==0 and F.progress(F.read(g.save_data).active).size()>5,"Real drag removes a strip, not an entire stage")
	var partial:=F.progress(F.read(g.save_data).active)
	g.save_data=Save.load_save()
	g._figure_work();await settle()
	check(F.progress(F.read(g.save_data).active)==partial,"Exact removed material persists through reload")
	# Sweep the whole blank; the actual target is protected.
	await sweep(v,g,0,touch)
	check(F.read(g.save_data).active.stage==1,"Drag carves around outline")
	# Load the saved job to prove it resumes during sanding.
	g.save_data=Save.load_save();g._figure_work();await settle()
	await sweep(v,g,1,touch)
	check(F.read(g.save_data).active.stage==2,"Sanding swipes")
	await sweep(v,g,2,touch)
	check(F.read(g.save_data).active.stage==3,"Polished, name pending")
	var edit:=g.find_child("FigurineNameInput",true,false) as LineEdit
	check(edit!=null and Rect2(Vector2.ZERO,Vector2(size)).grow(2).encloses(edit.get_global_rect()),"Name field fits")
	edit.text="Test Fox";edit.text_changed.emit(edit.text)
	await button(v,node(g,"FigureComplete"))
	check(F.read(Save.load_save()).collection.size()==1 and F.read(g.save_data).collection[0].name=="Test Fox","Actual named figurine saved")
	await button(v,node(g,"FigureDisplay"))
	await button(v,node(g,"FigureDisplay_niche"))
	check(F.read(Save.load_save()).displayed.has("niche"),"Actual placement persisted")
	await button(v,node(g,"FigureDisplay_display"))
	check(F.read(Save.load_save()).displayed.has("display") and not F.read(g.save_data).displayed.has("niche"),"Move without duplication")
	await button(v,node(g,"FigureDecorCheck"))
	check(g.find_child("CaveDecorCanvas",true,false)!=null,"Existing cave renders figurine")
	check(g.interlude_engine.state.actions_left==3 and g.save_data.campaigns.love_beyond.opening_parts_completed==9,"No activity or story cost")
	v.free()
func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	await ui(Vector2i(1280,720),false)
	await ui(Vector2i(360,640),true)
	await ui(Vector2i(740,380),true)
	print("FIGURINE STUDIO failures: ",fails)
	quit(1 if fails else 0)
