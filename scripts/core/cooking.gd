extends RefCounted
## Hands-on recipes use the existing food ledger. A work-in-progress is free
## until both bowls are served; each ordinary dawn permits just one meal.
const Home:=preload("res://scripts/core/homestead_life.gd")
const Food:=preload("res://scripts/core/household_food.gd")
const STEPS:=["Chop","Season","Cook","Plate","Serve"]
const RECIPE:Dictionary=Home.MEALS
const SEASON_NAMES:=["Salt","Herbs","Spice"]
static func job(data:Dictionary)->Dictionary:
	var r:=Home.read(data)
	var j:Variant=r.get("cooking_job",{})
	if not j is Dictionary or j.is_empty() or int(j.get("day",-1))!=Home.day(data) or int(r.meal_day)==Home.day(data) or not RECIPE.has(str(j.get("recipe",""))):return {}
	return j.duplicate(true)
static func can_begin(data:Dictionary,id:String)->bool:
	if not RECIPE.has(id):return false
	return Home.can_cook(data,id) and job(data).is_empty()
static func begin(data:Dictionary,id:String)->Dictionary:
	if not can_begin(data,id):return {}
	var c:=data.duplicate(true);var r:=Home.read(c)
	r["cook_serial"]=maxi(0,int(r.get("cook_serial",0)))+1
	r["cooking_job"]={"token":r.cook_serial,"recipe":id,"day":Home.day(c),"step":0,"cuts":[],"season":[0,0,0],"heat":35 if bool(RECIPE[id].cold) else 30,"heat_scores":[],"plated":[]}
	Home.put(c,r);return c
static func spec(j:Dictionary)->Dictionary:return RECIPE.get(j.get("recipe",""),{})
static func season_names(j:Dictionary)->Array:
	var style:String=str(spec(j).get("style",""))
	return ["Sweetness","Aroma","Tang"] if style in ["chilled","cooler","dessert","tea"] else SEASON_NAMES
static func cold(j:Dictionary)->bool:return bool(spec(j).get("cold",false))
static func step_name(j:Dictionary)->String:
	var step:=clampi(int(j.get("step",0)),0,4)
	if step==2:
		if cold(j):return "Chill"
		if str(spec(j).get("style",""))=="grill":return "Grill"
		if str(spec(j).get("style",""))=="roast":return "Roast"
	return STEPS[step]
static func ingredient_ids(j:Dictionary)->Array:
	var ids:Array=[]
	for id in spec(j).get("ingredients",{}):
		for n in int(spec(j).ingredients[id]):ids.append(id)
	return ids
static func cut_positions(j:Dictionary)->Array[Vector2]:
	var result:Array[Vector2]=[];var count:int=int(spec(j).get("cuts",6))
	for i in count:result.append(Vector2(.17+.22*(i%4),.36+.30*(i/4)))
	return result
static func season_positions()->Array[Vector2]:return [Vector2(.24,.44),Vector2(.50,.44),Vector2(.76,.44)]
static func bowl_positions()->Array[Vector2]:return [Vector2(.27,.74),Vector2(.73,.74)]
static func quality(j:Dictionary)->int:
	var rule:=spec(j)
	if rule.is_empty():return 0
	var season_error:=0
	for i in 3:season_error+=absi(int(j.season[i])-int(rule.season[i]))
	var seasoning:=clampi(40-season_error*7,0,40)
	var total:=0
	for score in j.heat_scores:total+=int(score)
	var heat:=roundi(60.0*float(total)/maxi(1,int(rule.stirs)*100))
	return clampi(seasoning+heat,0,100)
static func relief(j:Dictionary)->int:
	var score:=quality(j)
	return -10 if score<50 else (10 if score>=90 else 0)
static func rating(j:Dictionary)->String:
	var score:=quality(j)
	return "Perfect" if score>=90 else "Good" if score>=65 else "Fair" if score>=50 else "Rustic"
static func action(data:Dictionary,token:int,kind:String,index:int=-1)->Dictionary:
	var j:=job(data)
	if j.is_empty() or int(j.token)!=token:return {}
	var rule:=spec(j);var step:=int(j.step)
	match kind:
		"cut":
			if step!=0 or index<0 or index>=int(rule.cuts) or j.cuts.has(index):return {}
			j.cuts.append(index)
			if j.cuts.size()==int(rule.cuts):j.step=1
		"season":
			if step!=1 or index<0 or index>2 or int(j.season[index])>=5:return {}
			j.season[index]=int(j.season[index])+1
		"unseason":
			if step!=1 or index<0 or index>2 or int(j.season[index])<=0:return {}
			j.season[index]=int(j.season[index])-1
		"season_done":
			if step!=1:return {}
			j.step=2
		"fire","ice":
			if step!=2:return {}
			var next:=clampi(int(j.heat)+(18 if kind=="fire" else -18),0,100)
			if next==int(j.heat):return {}
			j.heat=next
		"stir":
			if step!=2:return {}
			var low:int=rule.heat[0];var high:int=rule.heat[1];var t:=int(j.heat)
			var distance:=maxi(0,maxi(low-t,t-high))
			j.heat_scores.append(clampi(100-distance*4,0,100))
			j.heat=clampi(t+(8 if cold(j) else -10),0,100)
			if j.heat_scores.size()>=int(rule.stirs):j.step=3
		"plate":
			if step!=3 or index<0 or index>1 or j.plated.has(index):return {}
			j.plated.append(index)
			if j.plated.size()==2:j.step=4
		_:return {}
	var c:=data.duplicate(true);var r:=Home.read(c);r["cooking_job"]=j;Home.put(c,r);return c
static func cancel(data:Dictionary,token:int)->Dictionary:
	var j:=job(data)
	if j.is_empty() or int(j.token)!=token:return {}
	var c:=data.duplicate(true);var r:=Home.read(c);r.erase("cooking_job");Home.put(c,r);return c
static func serve(data:Dictionary,token:int)->Dictionary:
	var j:=job(data)
	if j.is_empty() or int(j.token)!=token or int(j.step)!=4:return {}
	var c:=Home.cook(data,str(j.recipe),int(j.day))
	if c.is_empty():return {}
	var r:=Home.read(c);r.erase("cooking_job");r["meal_quality"]=quality(j);r["meal_rating"]=rating(j);r["hand_cooked"]=maxi(0,int(r.get("hand_cooked",0)))+1
	Home.put(c,r)
	# Same cost, same established battle bonus. Precision affects satiety only.
	# Derive from the original ledger to avoid clamping twice at zero hunger.
	var pantry:=Food.read(c);var before:=Food.read(data)
	pantry.hunger=maxi(0,int(before.hunger)-int(Home.MEALS[j.recipe].relief)-relief(j))
	Food.write(c,pantry);return c
