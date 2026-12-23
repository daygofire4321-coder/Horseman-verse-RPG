extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Cook:=preload("res://scripts/core/cooking.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
func _initialize()->void:run.call_deferred()
func fixture(stage:int=5)->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":200},"home_projects":{"stage":stage},"household_food":{"food":10,"hunger":95},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":12}}}
	return d
func complete(data:Dictionary,id:String,perfect:bool)->Dictionary:
	var d:=Cook.begin(data,id);assert(not d.is_empty())
	var j:=Cook.job(d);var token:=int(j.token)
	for i in int(Cook.spec(j).cuts):
		d=Cook.action(d,token,"cut",i)
		assert(Cook.action(d,token,"cut",i).is_empty())
	if perfect:
		for i in 3:
			for n in Cook.spec(j).season[i]:d=Cook.action(d,token,"season",i)
	else:
		for i in 3:
			for n in 5:d=Cook.action(d,token,"season",i)
	d=Cook.action(d,token,"season_done")
	while int(Cook.job(d).step)==2:
		j=Cook.job(d)
		if perfect:
			while int(j.heat)<int(Cook.spec(j).heat[0]):d=Cook.action(d,token,"fire");j=Cook.job(d)
			while int(j.heat)>int(Cook.spec(j).heat[1]):d=Cook.action(d,token,"ice");j=Cook.job(d)
		d=Cook.action(d,token,"stir")
	for i in 2:d=Cook.action(d,token,"plate",i)
	assert(Cook.job(d).step==4)
	assert(Food.read(d).food==Food.read(data).food)
	return d
func core():
	assert(Cook.begin(fixture(0),"hearty_roast").is_empty())
	for id in ["root_stew","hearty_roast"]:
		var d:=fixture();var prepared:=complete(d,id,true)
		var j:=Cook.job(prepared)
		assert(Cook.quality(j)==100 and Cook.rating(j)=="Perfect")
		var served:=Cook.serve(prepared,int(j.token))
		assert(Food.read(served).food==10-int(Home.MEALS[id].cost))
		assert(Food.read(served).hunger==maxi(0,95-int(Home.MEALS[id].relief)-10))
		assert(Home.read(served).meal_quality==100 and Cook.job(served).is_empty())
		assert(Cook.serve(served,int(j.token)).is_empty() and Home.cook(served,id,0).is_empty())
		var failed:=complete(d,id,false);var rustic:=Cook.job(failed)
		assert(Cook.quality(rustic)<50)
		var v:=Cook.serve(failed,int(rustic.token))
		assert(Food.read(v).hunger==maxi(0,95-int(Home.MEALS[id].relief)+10))
		assert(Food.read(v).food==Food.read(served).food)
		var drained:=prepared.duplicate(true);Food.write(drained,{"food":0,"hunger":95})
		assert(Cook.serve(drained,int(j.token)).is_empty() and Cook.job(drained).step==4)
		var cancel:=Cook.cancel(prepared,int(j.token));assert(Food.read(cancel).food==10 and Cook.job(cancel).is_empty())
		var stale:=prepared.duplicate(true);stale.campaigns.love_beyond["adventures"]={"day":1}
		assert(Cook.job(stale).is_empty() and Cook.serve(stale,int(j.token)).is_empty())
		var quick:=Home.cook(prepared,id,0);assert(Cook.job(quick).is_empty() and not Home.read(quick).has("meal_quality"))
	print("Core recipes, perfect/rustic balance, no costs before serve, duplicate/stale protection passed")
func settle(n:int=5):
	for i in n:await process_frame
func point(v:SubViewport,p:Vector2,pressed:bool,touch:bool):
	if touch:
		var event:=InputEventScreenTouch.new();event.position=p;event.index=0;event.pressed=pressed;v.push_input(event,true)
	else:
		var event:=InputEventMouseButton.new();event.position=p;event.global_position=p;event.pressed=pressed;event.button_index=MOUSE_BUTTON_LEFT;event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;v.push_input(event,true)
func tap(v:SubViewport,g:Node,id:String):
	var b:=g.find_child(id,true,false) as Button
	assert(b!=null and b.is_visible_in_tree() and not b.disabled,id)
	assert(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(b.get_global_rect()),id)
	var p:=b.get_global_rect().get_center();point(v,p,true,false);point(v,p,false,false);await settle()
func drag(v:SubViewport,a:Vector2,b:Vector2,touch:bool):
	point(v,a,true,touch)
	if touch:
		var e:=InputEventScreenDrag.new();e.index=0;e.position=b;e.relative=b-a;v.push_input(e,true)
	else:
		var e:=InputEventMouseMotion.new();e.position=b;e.global_position=b;e.relative=b-a;e.button_mask=MOUSE_BUTTON_MASK_LEFT;v.push_input(e,true)
	point(v,b,false,touch);await settle()
func player(v:SubViewport,size:Vector2i,touch:bool):
	assert(Save.write_save(fixture()))
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	g._show_home_kitchen();await settle()
	for attempt in 10:
		var b:=g.find_child("HomeHandCook_root_stew",true,false) as Button
		if b!=null and b.is_visible_in_tree():break
		await tap(v,g,"CampaignPageNext")
	await tap(v,g,"HomeHandCook_root_stew")
	await settle()
	var canvas:Control=g._cooking_canvas
	assert(canvas.is_visible_in_tree())
	var pts:=Cook.cut_positions(Cook.job(g.save_data))
	var from:Vector2=canvas.get_global_transform()*canvas.at(pts[0]);var to:Vector2=canvas.get_global_transform()*canvas.at(pts[3])
	await drag(v,from,to,touch)
	assert(Cook.job(g.save_data).cuts.size()>=4)
	# Reopen exact mid-action.
	g.save_data=Save.load_save();g._home_cooking_view();await settle()
	assert(Cook.job(g.save_data).cuts.size()>=4)
	canvas=g._cooking_canvas
	from=canvas.get_global_transform()*canvas.at(pts[4]);to=canvas.get_global_transform()*canvas.at(pts[5])
	await drag(v,from,to,touch)
	assert(Cook.job(g.save_data).step==1)
	for i in 3:
		for n in Cook.spec(Cook.job(g.save_data)).season[i]:
			canvas=g._cooking_canvas
			var at_pos:Vector2=canvas.get_global_transform()*canvas.at(Cook.season_positions()[i])
			point(v,at_pos,true,touch);point(v,at_pos,false,touch);await settle()
	await tap(v,g,"CookSeasonDone")
	assert(Cook.job(g.save_data).step==2)
	while Cook.job(g.save_data).step==2:
		var j:=Cook.job(g.save_data)
		if int(j.heat)<int(Cook.spec(j).heat[0]):await tap(v,g,"CookHellfire")
		elif int(j.heat)>int(Cook.spec(j).heat[1]):await tap(v,g,"CookBlackIce")
		else:await tap(v,g,"CookStir")
	assert(Cook.job(g.save_data).step==3)
	for i in 2:
		canvas=g._cooking_canvas
		from=canvas.get_global_transform()*canvas.at(Vector2(.5,.28))
		to=canvas.get_global_transform()*canvas.at(Cook.bowl_positions()[i])
		await drag(v,from,to,touch)
	assert(Cook.job(g.save_data).step==4 and Cook.quality(Cook.job(g.save_data))==100)
	var actions:int=g.interlude_engine.state.actions_left
	await tap(v,g,"CookServe")
	assert(Food.read(Save.load_save()).food==8 and Home.read(g.save_data).meal_quality==100 and g.interlude_engine.state.actions_left==actions)
	print("Complete gesture meal ",size," touch=",touch)
	g.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:
		var v:=SubViewport.new();v.size=size;root.add_child(v)
		await player(v,size,size.x!=1280);v.free()
	print("COOKING PASS")
	quit(0)
