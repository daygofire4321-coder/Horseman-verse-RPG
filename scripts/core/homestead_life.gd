extends RefCounted
## Optional daily life. All times are the same campaign-scoped dawn as field
## outings and the wyvern; changing playable lead never ages crops or meals.
const Food := preload("res://scripts/core/household_food.gd")
const GROW_DAYS := 2
const Fishing := preload("res://scripts/core/fishing.gd")
const MealCatalog:=preload("res://scripts/core/meal_catalog.gd")
const MEALS:=MealCatalog.MEALS
const MOMENTS := [
	{"id":"workshop","stage":1,"title":"A place for everything","text":"Haniel (signing): The tools belong here.\nAsmodeus: I knew that.\nShe takes a hammer from his pocket."},
	{"id":"first_patch","stage":2,"title":"Something growing","text":"Asmodeus: Toren said I need to be patient.\nHaniel (signing): That should be a lovely change for you."},
	{"id":"workbench","stage":3,"title":"A seat for two","text":"Haniel tests the bench before beckoning Asmodeus over.\nAsmodeus: Not even a wobble. Alric's going to be jealous."},
	{"id":"expanded","stage":4,"title":"A second bed","text":"Asmodeus: We might actually feed ourselves without insulting another boar.\nHaniel (signing): You were the one who named it."},
	{"id":"pantry","stage":5,"title":"A real table","text":"Haniel arranges two bowls on the table.\nAsmodeus: It's strange to have something worth coming home to.\nShe reaches across to take his hand."},
	{"id":"nook","stage":6,"title":"A quieter evening","text":"The lantern flickers as Haniel folds a blanket over Asmodeus's shoulders.\nAsmodeus: I wasn't cold.\nHe doesn't move the blanket."},
	{"id":"roost","stage":7,"title":"Room for one more","text":"Haniel points at the new shelter and signs a command. {wyvern} settles there proudly.\nAsmodeus: Now there is a roof for the beast before there's one for me."},
	{"id":"harvest","harvest":true,"title":"The first real harvest","text":"Asmodeus holds up a crooked carrot.\nHaniel (signing): It's perfect.\nHe tries not to look quite so proud."},
	{"id":"cooking","meal":true,"title":"Not a disaster","text":"Asmodeus tastes the stew. 'Well, it hasn't tried to kill me.'\nHaniel (signing): A ringing endorsement.\nThey finish the pot together."}
]

static func love(data: Dictionary) -> Dictionary:
	return data.get("campaigns",{}).get("love_beyond",{})
static func stage(data: Dictionary) -> int:
	return maxi(0,int(love(data).get("home_projects",{}).get("stage",0)))
static func day(data: Dictionary) -> int:
	return maxi(0,int(love(data).get("adventures",{}).get("day",0)))
static func read(data: Dictionary) -> Dictionary:
	var raw: Variant = love(data).get("homestead_life",{})
	var r: Dictionary = raw.duplicate(true) if raw is Dictionary else {}
	var slots: Array = r.get("plots",[]) if r.get("plots",[]) is Array else []
	var plot_count := 2 if stage(data)>=4 else 1
	var plots: Array = []
	for i in range(plot_count):
		var planted := int(slots[i]) if i<slots.size() else -1
		plots.append(maxi(-1,planted))
	r["plots"]=plots
	r["harvests"]=maxi(0,int(r.get("harvests",0)))
	r["meal_day"]=int(r.get("meal_day",-1))
	r["meal_id"]=str(r.get("meal_id",""))
	r["cooked"]=maxi(0,int(r.get("cooked",0)))
	r["seen"]=r.get("seen",[]) if r.get("seen",[]) is Array else []
	return r
static func put(data: Dictionary,r: Dictionary)->void:
	data.get_or_add("campaigns",{}).get_or_add("love_beyond",{})["homestead_life"]=r.duplicate(true)

static func garden(data: Dictionary) -> Dictionary:
	var r:=read(data)
	var now:=day(data)
	var ready: Array=[]
	var empty: Array=[]
	var captions: Array[String]=[]
	var amount:=5 if stage(data)>=2 else 4
	var next_dawn:=GROW_DAYS
	for i in range(r.plots.size()):
		var planted:=int(r.plots[i])
		if planted<0:
			empty.append(i)
			captions.append("Bed %d: empty" % (i+1))
		elif now>=planted+GROW_DAYS:
			ready.append(i)
			captions.append("Bed %d: ripe (%d food)" % [i+1,amount])
		else:
			next_dawn=mini(next_dawn,planted+GROW_DAYS-now)
			captions.append("Bed %d: %d dawns left" % [i+1,planted+GROW_DAYS-now])
	var pantry:=Food.read(data)
	var room:=Food.capacity(pantry)-int(pantry.food)
	var kind:="harvest" if not ready.is_empty() and room>=amount else ("plant" if not empty.is_empty() else "wait")
	return {"kind":kind,"plot":ready[0] if kind=="harvest" else (empty[0] if kind=="plant" else -1),
		"yield":amount, "summary":" · ".join(captions),"room":room,"ripe":not ready.is_empty(),"next_dawn":next_dawn,
		"notice":"Make room for the harvest." if not ready.is_empty() and room<amount else "Let crops grow for two dawns."}

static func tend(data: Dictionary, expected_kind: String, expected_plot: int, expected_day: int)->Dictionary:
	var g:=garden(data)
	if expected_day!=day(data) or expected_kind!=g.kind or expected_plot!=g.plot or g.kind=="wait": return {}
	var candidate:=data.duplicate(true)
	var r:=read(candidate)
	if g.kind=="plant":
		r.plots[expected_plot]=day(candidate)
	else:
		var pantry:=Food.read(candidate)
		if Food.add_food(pantry,int(g["yield"]))!=int(g["yield"]):return {}
		Food.write(candidate,pantry)
		r.plots[expected_plot]=-1
		r.harvests+=1
	put(candidate,r)
	return candidate

static func recipe_known(data:Dictionary,id:String)->bool:
	if not MEALS.has(id) or stage(data)<int(MEALS[id].stage):return false
	var fish:=str(MEALS[id].get("fish",""))
	if not fish.is_empty() and not Fishing.known(data,fish):return false
	var discovered:Dictionary=love(data).get("ingredient_garden",{}).get("discovered",{})
	for ingredient in MEALS[id].ingredients:
		if not bool(discovered.get(ingredient,false)):return false
	return true

static func recipe_supplied(data:Dictionary,id:String)->bool:
	if not recipe_known(data,id):return false
	var recipe:Dictionary=MEALS[id]
	var fish:=str(recipe.get("fish",""))
	if not fish.is_empty() and Fishing.count(data,fish)<1:return false
	if int(Food.read(data).food)<int(recipe.cost):return false
	var produce:Dictionary=love(data).get("ingredient_garden",{}).get("produce",{})
	for ingredient in recipe.ingredients:
		if int(produce.get(ingredient,0))<int(recipe.ingredients[ingredient]):return false
	return true

static func can_cook(data:Dictionary,id:String)->bool:
	return recipe_supplied(data,id) and int(read(data).meal_day)!=day(data)

static func cook(data: Dictionary,id: String,expected_day: int)->Dictionary:
	if day(data)!=expected_day or not can_cook(data,id):return {}
	var candidate:=data.duplicate(true)
	var fish:=str(MEALS[id].get("fish",""))
	if not fish.is_empty():
		candidate=Fishing.consume(candidate,fish,"cook")
		if candidate.is_empty():return {}
	var r:=read(candidate);var recipe:Dictionary=MEALS[id]
	var pantry:=Food.read(candidate)
	if not Food.spend_food(pantry,int(recipe.cost)):return {}
	if not recipe.ingredients.is_empty():
		var garden:Dictionary=love(candidate).get("ingredient_garden",{})
		var produce:Dictionary=garden.get("produce",{})
		for ingredient in recipe.ingredients:
			produce[ingredient]=int(produce[ingredient])-int(recipe.ingredients[ingredient])
		garden["produce"]=produce;love(candidate)["ingredient_garden"]=garden
	pantry.hunger=maxi(0,int(pantry.hunger)-int(recipe.relief))
	Food.write(candidate,pantry)
	r.meal_day=day(candidate)
	r.meal_id=id
	r.erase("cooking_job");r.erase("meal_quality");r.erase("meal_rating")
	r.cooked+=1
	var cooked_recipes:Dictionary=r.get("cooked_recipes",{})
	cooked_recipes[id]=true;r["cooked_recipes"]=cooked_recipes
	put(candidate,r)
	var effect:=MealCatalog.benefit(id)
	if effect.kind=="heal":_heal_couple(candidate,int(effect.value))
	return candidate

static func _heal_couple(data:Dictionary,amount:int)->void:
	# Restore the two protagonists exactly once when eating dessert.
	# Wounded reserves and story/training fights are unaffected; KO is not revived.
	var l:=love(data)
	var progress:Dictionary=l.get_or_add("progression",{})
	var routines:Dictionary=l.get_or_add("interludes",{})
	for id in ["asmodeus","haniel"]:
		var sheet:Dictionary=progress.get(id,{})
		var routine:Dictionary=routines.get("homestead_"+id,{})
		if not sheet.has("hp") and not routine.has("hp"):continue
		var maximum:=maxi(1,int(sheet.get("max_hp",routine.get("max_hp",100))))
		var hp:=clampi(int(sheet.get("hp",routine.get("hp",maximum))),0,maximum)
		if hp==0:continue
		var after:=mini(maximum,hp+amount)
		sheet["hp"]=after;sheet["max_hp"]=maximum;progress[id]=sheet
		if not routine.is_empty():
			routine["hp"]=after;routine["max_hp"]=maximum;routines["homestead_"+id]=routine

static func moments(data: Dictionary)->Array:
	var r:=read(data)
	var found: Array=[]
	for m: Dictionary in MOMENTS:
		if m.has("stage") and stage(data)<int(m.stage):continue
		if m.get("harvest",false) and int(r.harvests)<1:continue
		if m.get("meal",false) and int(r.cooked)<1:continue
		var row:=m.duplicate(true)
		row["seen"]=r.seen.has(m.id)
		row["text"]=str(row.text).replace("{wyvern}",str(love(data).get("wyvern_companion",{}).get("name","Bramble")))
		found.append(row)
	return found
