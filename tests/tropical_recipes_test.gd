extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
const Cook:=preload("res://scripts/core/cooking.gd")
const G:=preload("res://scripts/core/ingredient_garden.gd")
const Fishing:=preload("res://scripts/core/fishing.gd")
const Catalog:=preload("res://scripts/core/meal_catalog.gd")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String):
	if not ok:failures+=1;push_error(note)
func fixture(ingredients:bool=true)->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":6},"household_food":{"food":20,"hunger":95},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":12}}}
	if ingredients:
		var r:=G.read(d)
		for id in G.CROPS:r.discovered[id]=true;r.produce[id]=10
		G.put(d,r)
		var fish:=Fishing.read(d)
		for id in Fishing.FISH:fish.journal[id]=1;fish.basket[id]=2
		Fishing.put(d,fish)
	return d
func prepare(d:Dictionary,id:String)->Dictionary:
	var c:=Cook.begin(d,id)
	if c.is_empty():return {}
	var j:=Cook.job(c);var token:=int(j.token);var m:=Cook.spec(j)
	for i in m.cuts:c=Cook.action(c,token,"cut",i)
	for i in 3:
		for n in m.season[i]:c=Cook.action(c,token,"season",i)
	c=Cook.action(c,token,"season_done")
	var safety:=0
	while Cook.job(c).step==2 and safety<120:
		safety+=1;j=Cook.job(c)
		if int(j.heat)<int(m.heat[0]):c=Cook.action(c,token,"fire")
		elif int(j.heat)>int(m.heat[1]):c=Cook.action(c,token,"ice")
		else:c=Cook.action(c,token,"stir")
	for i in 2:c=Cook.action(c,token,"plate",i)
	return c
func core():
	check(Home.MEALS.size()==29,"27 named plus two original")
	var group_counts:Dictionary={}
	var all_used:Dictionary={}
	for id:String in Home.MEALS:
		var m:Dictionary=Home.MEALS[id]
		if m.group=="Pantry basics":continue
		group_counts[m.group]=int(group_counts.get(m.group,0))+1
		check(m.bonus<=2 and m.cost>=1 and m.relief<=85,"bounded "+id)
		check(not Home.recipe_known(fixture(false),id),"must discover ingredients "+id)
		var d:=fixture()
		for ingredient in m.ingredients:
			all_used[ingredient]=true
			check(G.CROPS.has(ingredient) and int(m.ingredients[ingredient])>0 and int(m.stage)>=int(G.CROPS[ingredient].stage),"all required ingredients obtainable "+id)
		var ready:=prepare(d,id)
		check(not ready.is_empty() and Cook.job(ready).step==4,"completable "+id)
		var j:=Cook.job(ready)
		check(Cook.quality(j)==100,"perfect possible "+id)
		for k in m.ingredients:check(G.count(ready,k)==10,"no ingredient spent before serve "+id)
		var dry:=ready.duplicate(true);var ledger:=G.read(dry)
		var first:String=m.ingredients.keys()[0];ledger.produce[first]=0;G.put(dry,ledger)
		check(Cook.serve(dry,int(j.token)).is_empty() and Food.read(dry).food==20,"atomic insufficient ingredient "+id)
		var served:=Cook.serve(ready,int(j.token))
		check(not served.is_empty() and Food.read(served).food==20-int(m.cost),"food once "+id)
		check(Food.read(served).hunger==maxi(0,95-int(m.relief)-10),"hunger quality "+id)
		var effect:=Catalog.benefit(id)
		var field:String={"attack":"meal_bonus","defense":"meal_defense","speed":"meal_speed","resistance":"meal_resistance","heal":"meal_healed"}[effect.kind]
		check(bool(Food.read(served).get(field,false)) if effect.kind=="heal" else int(Food.read(served).get(field,0))==int(effect.value),"actual category benefit "+id)
		for k in m.ingredients:check(G.count(served,k)==10-int(m.ingredients[k]),"exact ingredient charge "+id)
		check(not Home.can_cook(served,"root_stew") and Cook.serve(served,int(j.token)).is_empty(),"daily limit "+id)
		if m.has("fish"):check(Fishing.count(served,m.fish)==1,"Exact fish charge")
		var quick:=Home.cook(d,id,0)
		check(Food.read(quick).food==20-int(m.cost) and Food.read(quick).hunger==maxi(0,95-int(m.relief)),"quick accessibility "+id)
		check(bool(Home.read(served).cooked_recipes.get(id,false)),"recipe archive "+id)
		served.campaigns.love_beyond["adventures"]={"day":1}
		check(not Food.read(served).has("meal_id") and not Food.read(served).has(field),"buff expiration "+id)
	check(group_counts=={"Garden dishes":6,"Hunter meals":6,"Fire-roasted sides":4,"Fruit desserts":4,"Drinks & coolers":4,"Fish dishes":3},"six categories exact")
	check(all_used.size()==13,"every cultivated ingredient used")
	print("All 27 recipes: discover, cook, quality, ingredients, food, expiration, no-repeat, quick mode")
func settle(n:int=6):
	for i in n:await process_frame
func tap(v:SubViewport,g:Node,id:String):
	var b:=g.find_child(id,true,false) as Button
	check(b!=null and b.is_visible_in_tree() and not b.disabled,"Visible "+id)
	if b==null or b.disabled:return
	check(Rect2(Vector2.ZERO,Vector2(v.size)).grow(2).encloses(b.get_global_rect()),"Fits "+id)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=b.get_global_rect().get_center();e.global_position=e.position;e.pressed=down;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;v.push_input(e,true)
	await settle(3)
func ui(size:Vector2i):
	check(Save.write_save(fixture()),"fixture")
	var v:=SubViewport.new();v.size=size;root.add_child(v)
	var g=Game.instantiate();v.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("asmodeus");await settle()
	g._show_home_kitchen();await settle()
	await tap(v,g,"HomeRecipeBook")
	await tap(v,g,"HomeRecipeCategory_3")
	await tap(v,g,"HomeRecipe_mango_sorbet")
	check(g.find_child("RecipeDishPreview",true,false)!=null,"Recipe preview")
	await tap(v,g,"HomeRecipeHand")
	var j:=Cook.job(g.save_data)
	check(j.get("recipe","")=="mango_sorbet","Actual sorbet started")
	var token:=int(j.get("token",-1))
	for i in 6:await tap(v,g,"CookNextCut")
	for i in 3:
		for n in Cook.spec(j).season[i]:await tap(v,g,"CookSeason_"+str(i))
	await tap(v,g,"CookSeasonDone")
	var safety:=0
	while Cook.job(g.save_data).get("step",-1)==2 and safety<30:
		safety+=1;j=Cook.job(g.save_data)
		if int(j.heat)>int(Cook.spec(j).heat[1]):await tap(v,g,"CookBlackIce")
		elif int(j.heat)<int(Cook.spec(j).heat[0]):await tap(v,g,"CookHellfire")
		else:await tap(v,g,"CookStir")
	for i in 2:await tap(v,g,"CookPlate_"+str(i))
	check(Cook.quality(Cook.job(g.save_data))==100,"Perfect sorbet from actual UI")
	await tap(v,g,"CookServe")
	check(Home.read(Save.load_save()).meal_id=="mango_sorbet" and G.count(Save.load_save(),"mango")==8,"Sorbet persists")
	print("Actual recipe book and manual chilled dish ",size)
	v.free()
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	core()
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:await ui(size)
	print("TROPICAL RECIPE failures: ",failures)
	quit(1 if failures else 0)
