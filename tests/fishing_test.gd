extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Fishing:=preload("res://scripts/core/fishing.gd")
const Session:=preload("res://scripts/core/fishing_session.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String):
	if not ok:failures+=1;push_error(note)
func fixture()->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":6},"household_food":{"food":10,"hunger":30},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":12}}}
	return d
func core()->void:
	var d:=fixture()
	check(not Fishing.available(Save.new_save()),"Locked before homestead")
	d=Fishing.buy(d,"bait");d=Fishing.buy(d,"sturdy");d=Fishing.buy(d,"fine")
	check(Fishing.read(d).bait==3 and Fishing.read(d).rod==2 and d.campaigns.love_beyond.economy.gold==59,"Atomic bait purchase and rod upgrades")
	check(Fishing.buy(d,"fine").is_empty(),"No duplicate rod")
	for spot:String in Fishing.SPOTS:
		for roll:float in [.99,.25,.01]:
			var c:=Fishing.start(d,spot,true,roll)
			var j:Dictionary=Fishing.read(c).job
			check(Fishing.read(c).bait==2 and Fishing.start(c,spot,true).is_empty(),"One active cast")
			var session:=Session.new();var basic_job:=j.duplicate(true);basic_job.rod=0;session.setup(basic_job)
			while session.phase=="wait":session.tick(.05,false)
			check(session.phase=="bite","Bite after wait")
			session.hook()
			var elapsed:=0.0
			var held:=true
			while session.phase=="reel" and elapsed<40:
				if session.tension>73:held=false
				elif session.tension<30:held=true
				session.tick(.05,held);elapsed+=.05
			check(session.phase=="caught","All fish winnable: "+str(j.fish))
			c=Fishing.finish(c,int(j.token),true)
			check(Fishing.count(c,j.fish)==1 and Fishing.known(c,j.fish),"Catch stored")
			check(Fishing.finish(c,int(j.token),true).is_empty() and Food.read(c).food==10,"No duplicate or implicit food")
			var sell:=Fishing.consume(c,j.fish,"sell");var prep:=Fishing.consume(c,j.fish,"food")
			check(Fishing.count(sell,j.fish)==0 and Fishing.known(sell,j.fish),"Sell preserves journal")
			check(Food.read(prep).food==10+int(Fishing.FISH[j.fish].food) and Fishing.consume(prep,j.fish,"food").is_empty(),"Food exact once")
	var c:=d
	for i in Fishing.DAILY_LIMIT:
		c=Fishing.start(c,"river",false,.99)
		c=Fishing.finish(c,int(Fishing.read(c).job.token),true)
	check(not Fishing.can_cast(c,"river",false),"No infinite catches per dawn")
	c.campaigns.love_beyond["adventures"]={"day":1}
	check(Fishing.can_cast(c,"river",false),"Reset daily limit")
	var stalled:=Session.new();stalled.setup({"fish":"moonfin","rod":0,"token":1})
	stalled.hook();check(stalled.phase=="lost","Early hook can fail")
	stalled=Session.new();stalled.setup({"fish":"moonfin","rod":0,"token":1})
	while stalled.phase=="wait":stalled.tick(.05,false)
	stalled.hook()
	for i in 150:stalled.tick(.05,true)
	check(stalled.phase=="lost","Holding nonstop breaks line")
	check(Save.write_save(c) and Fishing.count(Save.load_save(),"river_trout")==Fishing.DAILY_LIMIT,"Fish save roundtrip")
	var active:=Fishing.start(c,"river",true,.01)
	check(Save.write_save(active) and Fishing.read(Save.load_save()).job==Fishing.read(active).job,"Active baited cast resumes same fish")
	var ended:=Fishing.finish(active,int(Fishing.read(active).job.token),false)
	check(Fishing.read(ended).job.is_empty() and int(Fishing.read(ended).caught_today)==0 and Fishing.read(ended).bait==2,"Lost cast consumes only its bait")

func settle(n:int=6):
	for i in n:await process_frame
func pointer(v:SubViewport,p:Vector2,down:bool,touch:bool):
	if touch:
		var e:=InputEventScreenTouch.new();e.position=p;e.index=0;e.pressed=down;v.push_input(e,true)
	else:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.pressed=down;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;v.push_input(e,true)
	await settle(1)
func button(v:SubViewport,g:Node,id:String):
	var b:=g.find_child(id,true,false) as Button
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Visible "+id)
	if b==null or not b.is_visible_in_tree() or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(b.get_global_rect()),"Fits "+id)
	for down in [true,false]:await pointer(v,b.get_global_rect().get_center(),down,false)
	await settle()
func ui(size:Vector2i,touch:bool):
	check(Save.write_save(fixture()),"fixture")
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	var actions:int=g.interlude_engine.state.actions_left
	for i in 12:
		var entry:=g.find_child("DailyHomesteading",true,false) as Button
		if entry!=null and entry.is_visible_in_tree():break
		await button(v,g,"RoutineNextPage")
	await button(v,g,"DailyHomesteading")
	await button(v,g,"HomesteadPin_Fishing")
	await button(v,g,"FishSpot_river")
	await button(v,g,"FishCast")
	var canvas:Control=g._fish_canvas
	check(is_instance_valid(canvas) and canvas.is_visible_in_tree(),"Actual fishing control")
	check(canvas.sprite!=null,"Art imported")
	canvas.session.elapsed=canvas.session.wait_time
	canvas.session.tick(.05,false)
	var center:Vector2=canvas.get_global_rect().get_center()
	await pointer(v,center,true,touch)
	check(canvas.session.phase=="reel" and canvas.held,"Actual hook and hold")
	await pointer(v,center,false,touch)
	check(not canvas.held,"Release")
	var held:=false;var time:=0.0
	while canvas.session.phase=="reel" and time<39.0:
		if canvas.session.tension>73:held=false
		elif canvas.session.tension<30:held=true
		canvas.session.tick(.05,held);time+=.05
	check(canvas.session.phase=="caught","Catch via tension")
	var id:String=Fishing.read(g.save_data).job.fish
	await settle(12)
	check(Fishing.count(Save.load_save(),id)==1 and g.interlude_engine.state.actions_left==actions,"Catch persisted no daily action")
	g._fishing_menu();await settle()
	await button(v,g,"FishBasket")
	var page:=Fishing.FISH.keys().find(id)/3
	for i in page:await button(v,g,"FishNext")
	await button(v,g,"FishPrep_"+id)
	check(Food.read(Save.load_save()).food==10+int(Fishing.FISH[id].food),"Actual prepare button")
	g._open_market("daily");await settle()
	# Town destination may be paged on narrow viewports.
	for i in 4:
		var b:=g.find_child("TownFishingShop",true,false) as Button
		if b!=null and b.is_visible_in_tree():break
		var next:=g.find_child("TownNext",true,false) as Button
		if next==null:break
		await button(v,g,"TownNext")
	await button(v,g,"TownFishingShop")
	var gold_before:int=g.save_data.campaigns.love_beyond.economy.gold
	check((g.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (gold_before), "Shop shows updated wallet")
	await button(v,g,"MarketBuy_bait")
	check(Fishing.read(Save.load_save()).bait==3,"Actual bait purchase")
	var gold_after:int=g.save_data.campaigns.love_beyond.economy.gold
	check((g.find_child("MarketGoldBalance",true,false) as Label).text == "Gold: %d" % (gold_after), "Shop shows updated wallet")
	if size.x==1280:
		var f:=Fishing.read(g.save_data);f.basket["tilapia"]=1;f.journal["tilapia"]=1;Fishing.put(g.save_data,f)
		check(Save.write_save(g.save_data),"Stock sale fixture")
		g._market_sell_menu();await settle()
		var cat:=g.find_child("MarketCategory_Freshfish",true,false) as Button
		if cat!=null:await button(v,g,"MarketCategory_Freshfish")
		await button(v,g,"MarketSelect_fish_catch_tilapia")
		var before:int=g.save_data.campaigns.love_beyond.economy.gold
		await button(v,g,"MarketSell_fish_catch_tilapia")
		check(Fishing.count(Save.load_save(),"tilapia")==0 and Fishing.known(Save.load_save(),"tilapia") and int(Save.load_save().campaigns.love_beyond.economy.gold)==before+2,"Actual fish sale atomic")
	print("Fishing pointer and saves ",size)
	v.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:await ui(size,size.x!=1280)
	print("FISHING failures: ",failures);quit(1 if failures else 0)
