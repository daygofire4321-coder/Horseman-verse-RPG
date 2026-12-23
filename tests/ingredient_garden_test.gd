extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const G:=preload("res://scripts/core/ingredient_garden.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String):
	if not ok:failures+=1;push_error(note)
func fixture(stage:int=6,part:int=9)->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":part,"economy":{"gold":100},"home_projects":{"stage":stage},"household_food":{"food":10,"hunger":30},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":12}}}
	return d
func advance(d:Dictionary,days:int=1)->Dictionary:
	var c:=d.duplicate(true);c.campaigns.love_beyond.get_or_add("adventures",{})["day"]=Home.day(d)+days;return c
func core():
	var d:=fixture()
	check(G.CROPS.size()==13,"13 named ingredients")
	check(not G.shop_open(fixture(6,8)) and G.buy(fixture(6,8),"taro").is_empty(),"No Joren shop before part9")
	check(G.slots(fixture(0)).size()==1 and G.slots(fixture(4)).size()==3 and G.slots(d).size()==4,"Progressive plots")
	check(G.owned(d,"taro")==1 and G.owned(d,"ginger")==1,"Starter seeds")
	check(G.buy(fixture(0),"mango").is_empty(),"Saplings locked before orchard")
	var poor:=fixture();poor.campaigns.love_beyond.economy.gold=0
	check(G.buy(poor,"taro").is_empty() and poor.campaigns.love_beyond.economy.gold==0,"No negative gold")
	var purchased:=G.buy(d,"compost")
	check(purchased.campaigns.love_beyond.economy.gold==97 and G.owned(purchased,"compost")==1,"Atomic gold purchase")
	purchased=G.buy(purchased,"copper_can")
	check(G.buy(purchased,"copper_can").is_empty(),"No re-buying tool")
	var c:=G.plant(purchased,"bed_1","taro",0)
	check(G.owned(c,"taro")==0 and G.plant(c,"bed_1","taro",0).is_empty(),"Plant consumes one seed")
	check(G.plant(c,"tree_1","ginger",0).is_empty(),"No placing bed seed in tree plot")
	c=G.fertilize(c,"bed_1",0)
	check(G.owned(c,"compost")==0 and G.fertilize(c,"bed_1",0).is_empty(),"Compost once per harvest")
	c=G.water(c,"bed_1",0)
	check(G.water(c,"bed_1",0).is_empty() and G.harvest(c,"bed_1",0).is_empty(),"One watering each day")
	c=advance(c,4)
	check(G.plot(c,"bed_1").growth==1 and not G.ripe(G.plot(c,"bed_1")),"Skipped days pause without crop loss")
	c=G.water(c,"bed_1",4)
	c=advance(c)
	check(G.ripe(G.plot(c,"bed_1")),"Two watered dawns")
	var full:=c.duplicate(true);var full_g:=G.read(full);full_g.produce["taro"]=98;G.put(full,full_g)
	check(G.harvest(full,"bed_1",5).is_empty() and G.ripe(G.plot(full,"bed_1")),"Full ingredient basket cannot waste a ripe crop")
	c=G.harvest(c,"bed_1",5)
	check(G.count(c,"taro")==4 and G.known(c,"taro") and G.harvest(c,"bed_1",5).is_empty(),"Harvest with compost +1 and no duplicate")
	check(Food.read(c).food==10,"Named ingredients do not alter ordinary supplies")
	var s:=G.spend_ingredients(c,{"taro":2})
	check(G.count(s,"taro")==2 and G.known(s,"taro") and G.spend_ingredients(s,{"taro":3}).is_empty(),"Recipe hooks consume exact named goods")
	c=G.buy(c,"mango");c=G.plant(c,"tree_1","mango",5)
	for i in 5:
		c=G.water(c,"tree_1",Home.day(c),true);c=advance(c)
	check(G.ripe(G.plot(c,"tree_1")),"Tree matures")
	c=G.harvest(c,"tree_1",Home.day(c))
	check(G.count(c,"mango")==4 and G.plot(c,"tree_1").mature,"Tree remains after harvest")
	for i in 3:
		c=G.water(c,"tree_1",Home.day(c),true);c=advance(c)
	c=G.harvest(c,"tree_1",Home.day(c))
	check(G.count(c,"mango")==8,"Fruit regrows")
	c=G.transplant(c,"tree_1",Home.day(c))
	check(G.owned(c,"mango")==1 and G.plot(c,"tree_1").is_empty() and G.known(c,"mango"),"Return sapling preserves discovery and harvest")
	check(Save.write_save(c) and G.count(Save.load_save(),"mango")==8 and G.owned(Save.load_save(),"mango")==1 and G.known(Save.load_save(),"taro"),"Garden saves")
	print("Core crop, orchard regrowth, shop, capacity and discovery checks")
func settle(n:int=6):
	for i in n:await process_frame
func tap(v:SubViewport,p:Vector2,touch:bool):
	for down in [true,false]:
		if touch:
			var e:=InputEventScreenTouch.new();e.position=p;e.index=0;e.pressed=down;v.push_input(e,true)
		else:
			var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.pressed=down;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;v.push_input(e,true)
		await settle(1)
	await settle()
func button(v:SubViewport,g:Node,id:String)->void:
	var b:=g.find_child(id,true,false) as Button
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Visible "+id)
	if b==null or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(b.get_global_rect()),"Fits "+id)
	await tap(v,b.get_global_rect().get_center(),false)
func ui(size:Vector2i,touch:bool):
	check(Save.write_save(fixture()),"save fixture")
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	for attempt in 12:
		var entry:=g.find_child("DailyHomesteading",true,false) as Button
		if entry!=null and entry.is_visible_in_tree():break
		await button(v,g,"RoutineNextPage")
	await button(v,g,"DailyHomesteading")
	await button(v,g,"HomesteadPin_Garden");await settle()
	check(is_instance_valid(g._garden_canvas) and g._garden_canvas.is_visible_in_tree(),"Garden visible")
	var point:Vector2=g._garden_canvas.get_global_transform()*g._garden_canvas.plot_rect(0).get_center()
	await tap(v,point,touch)
	await button(v,g,"GardenSeed_taro")
	point=g._garden_canvas.get_global_transform()*g._garden_canvas.field_rect().get_center()
	await tap(v,point,touch)
	check(G.plot(g.save_data,"bed_1").id=="taro","Actual planting")
	point=g._garden_canvas.get_global_transform()*g._garden_canvas.field_rect().get_center()
	await tap(v,point,touch)
	check(G.plot(g.save_data,"bed_1").water_day==0,"Actual watering")
	g.save_data=Save.load_save();g._ordinary_tomorrow();g._garden_plot("bed_1");await settle()
	point=g._garden_canvas.get_global_transform()*g._garden_canvas.field_rect().get_center()
	await tap(v,point,touch)
	g._ordinary_tomorrow();g._garden_plot("bed_1");await settle()
	point=g._garden_canvas.get_global_transform()*g._garden_canvas.field_rect().get_center()
	await tap(v,point,touch)
	check(G.count(Save.load_save(),"taro")==3 and G.known(g.save_data,"taro"),"Actual harvest persisted")
	g._garden_pantry();await settle()
	g._open_market("daily");await settle()
	await button(v,g,"TownGardenShop")
	check(g._market_view_key=="garden_shop","Actual town route")
	# Test real purchase action handler (Catalog view has separate pointer regression).
	var gold:int=g.save_data.campaigns.love_beyond.economy.gold
	check((g.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (gold), "Shop shows updated wallet")
	await button(v,g,"MarketBuy_taro")
	check(G.owned(Save.load_save(),"taro")==1 and g.save_data.campaigns.love_beyond.economy.gold==gold-2,"Real Joren purchase")
	check((g.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (gold-2), "Shop shows updated wallet")
	print("Garden mouse/touch and town route ",size)
	v.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:await ui(size,size.x!=1280)
	print("INGREDIENT GARDEN failures: ",failures)
	quit(1 if failures else 0)
