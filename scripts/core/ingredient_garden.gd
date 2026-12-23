extends RefCounted
## Optional named ingredient garden. Separate from the ordinary shared food
## harvest, and never required to progress the story or feed either lead.
const Home:=preload("res://scripts/core/homestead_life.gd")
const CAP:=99
const CROPS:Dictionary={
	"taro":{"name":"Taro","kind":"bed","cost":2,"days":2,"yield":3,"stage":0,"color":"#9474a4"},
	"sweet_potato":{"name":"Sweet potato","kind":"bed","cost":3,"days":2,"yield":3,"stage":0,"color":"#bd7540"},
	"ginger":{"name":"Ginger","kind":"bed","cost":3,"days":3,"yield":3,"stage":0,"color":"#cda578"},
	"lemongrass":{"name":"Lemongrass","kind":"bed","cost":2,"days":2,"yield":4,"stage":0,"color":"#a9c875"},
	"turmeric":{"name":"Turmeric","kind":"bed","cost":4,"days":3,"yield":3,"stage":2,"color":"#e9ac35"},
	"pineapple":{"name":"Pineapple","kind":"bed","cost":5,"days":4,"yield":2,"stage":2,"color":"#e1b844"},
	"black_pepper":{"name":"Black pepper","kind":"bed","cost":4,"days":3,"yield":3,"stage":3,"color":"#7b6b4a"},
	"plantain":{"name":"Plantain","kind":"bed","cost":5,"days":4,"yield":4,"stage":3,"color":"#c9cf70"},
	"mango":{"name":"Mango","kind":"tree","cost":10,"days":5,"regrow":3,"yield":4,"stage":4,"color":"#e9ad4f"},
	"coconut":{"name":"Coconut","kind":"tree","cost":12,"days":6,"regrow":4,"yield":3,"stage":4,"color":"#90643c"},
	"guava":{"name":"Guava","kind":"tree","cost":8,"days":4,"regrow":3,"yield":4,"stage":4,"color":"#8fbe67"},
	"papaya":{"name":"Papaya","kind":"tree","cost":9,"days":4,"regrow":3,"yield":3,"stage":5,"color":"#e68d47"},
	"breadfruit":{"name":"Breadfruit","kind":"tree","cost":11,"days":5,"regrow":4,"yield":5,"stage":5,"color":"#97b353"}
}
const SUPPLIES:Dictionary={"compost":{"name":"Compost","cost":3},"copper_can":{"name":"Copper watering can","cost":8}}
static func shop_open(data:Dictionary)->bool:
	return int(Home.love(data).get("opening_parts_completed",0))>=9
static func slots(data:Dictionary)->Array[String]:
	var result:Array[String]=["bed_1"]
	if Home.stage(data)>=4:result.append("bed_2");result.append("tree_1")
	if Home.stage(data)>=6:result.append("tree_2")
	return result
static func slot_name(slot:String)->String:
	return ("Ingredient bed " if slot.begins_with("bed") else "Orchard plot ")+slot.get_slice("_",1)
static func kind(slot:String)->String:return "bed" if slot.begins_with("bed") else "tree"
static func goal(p:Dictionary)->int:
	var spec:Dictionary=CROPS.get(str(p.get("id","")),{})
	return int(spec.get("regrow",spec.get("days",1))) if p.get("mature",false) else int(spec.get("days",1))
static func read(data:Dictionary)->Dictionary:
	var raw:Variant=Home.love(data).get("ingredient_garden",{})
	var r:Dictionary=raw.duplicate(true) if raw is Dictionary else {}
	# Starter packet issued exactly once on the first persisted mutation.
	if not r.has("seeds"):r["seeds"]={"taro":1,"ginger":1,"lemongrass":1}
	if not r.get("seeds") is Dictionary:r["seeds"]={}
	for k in ["produce","plots","discovered"]:
		if not r.get(k,{}) is Dictionary:r[k]={}
		r[k]=r.get(k,{})
	r["compost"]=clampi(int(r.get("compost",0)),0,CAP)
	r["copper_can"]=bool(r.get("copper_can",false))
	var now:=Home.day(data)
	for slot in r.plots.keys():
		var p:Variant=r.plots[slot]
		if not p is Dictionary or not CROPS.has(str(p.get("id",""))):continue
		var water:=int(p.get("water_day",-1));var credited:=int(p.get("credited",-1))
		# A watered crop advances once on the next dawn, even if the
		# garden was not opened. Skipped days neither grow nor spoil it.
		if water>=0 and water<now and water>credited:
			p["growth"]=mini(goal(p),maxi(0,int(p.get("growth",0)))+1)
			p["credited"]=water
	return r
static func put(data:Dictionary,r:Dictionary)->void:
	data.get_or_add("campaigns",{}).get_or_add("love_beyond",{})["ingredient_garden"]=r.duplicate(true)
static func unlocked(data:Dictionary,id:String)->bool:
	return CROPS.has(id) and Home.stage(data)>=int(CROPS[id].stage)
static func price(id:String)->int:
	return int(CROPS[id].cost) if CROPS.has(id) else int(SUPPLIES.get(id,{}).get("cost",0))
static func owned(data:Dictionary,id:String)->int:
	var r:=read(data)
	if id=="compost":return int(r.compost)
	if id=="copper_can":return 1 if r.copper_can else 0
	return clampi(int(r.seeds.get(id,0)),0,CAP)
static func can_buy(data:Dictionary,id:String)->bool:
	if not shop_open(data) or price(id)<=0:return false
	if CROPS.has(id) and not unlocked(data,id):return false
	if id=="copper_can" and owned(data,id)>0:return false
	return owned(data,id)<CAP and int(Home.love(data).get("economy",{}).get("gold",0))>=price(id)
static func buy(data:Dictionary,id:String)->Dictionary:
	if not can_buy(data,id):return {}
	var c:=data.duplicate(true);var r:=read(c);var e:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("economy",{})
	e.gold=int(e.gold)-price(id)
	match id:
		"compost":r.compost=int(r.compost)+1
		"copper_can":r.copper_can=true
		_:r.seeds[id]=owned(c,id)+1
	put(c,r);return c
static func plot(data:Dictionary,slot:String)->Dictionary:
	var value:Variant=read(data).plots.get(slot,{})
	return value.duplicate(true) if value is Dictionary else {}
static func ripe(p:Dictionary)->bool:return not p.is_empty() and int(p.get("growth",0))>=goal(p)
static func status(data:Dictionary,slot:String)->String:
	var p:=plot(data,slot)
	if p.is_empty():return "Empty"
	if ripe(p):return "%s · Ready to harvest" % CROPS[p.id].name
	return "%s · %d/%d dawns · %s" % [CROPS[p.id].name,int(p.growth),goal(p),"Watered" if int(p.water_day)==Home.day(data) else "Needs water"]
static func plant(data:Dictionary,slot:String,id:String,day:int)->Dictionary:
	if not shop_open(data) or day!=Home.day(data) or not slots(data).has(slot) or not unlocked(data,id) or kind(slot)!=CROPS[id].kind:return {}
	var r:=read(data)
	if not plot(data,slot).is_empty() or owned(data,id)<=0:return {}
	var c:=data.duplicate(true);r.seeds[id]=int(r.seeds[id])-1
	r.plots[slot]={"id":id,"growth":0,"water_day":-1,"credited":-1,"mature":false,"fertilized":false}
	put(c,r);return c
static func can_water(data:Dictionary,slot:String)->bool:
	var p:=plot(data,slot)
	return slots(data).has(slot) and not p.is_empty() and not ripe(p) and int(p.water_day)!=Home.day(data)
static func water(data:Dictionary,slot:String,day:int,all:bool=false)->Dictionary:
	if not shop_open(data) or day!=Home.day(data):return {}
	var r:=read(data)
	if all and not r.copper_can:return {}
	var changed:=false
	for key in (slots(data) if all else [slot]):
		if can_water(data,key):
			r.plots[key].water_day=day;changed=true
	if not changed:return {}
	var c:=data.duplicate(true);put(c,r);return c
static func fertilize(data:Dictionary,slot:String,day:int)->Dictionary:
	if not shop_open(data) or day!=Home.day(data) or not slots(data).has(slot):return {}
	var r:=read(data);var p:=plot(data,slot)
	if p.is_empty() or ripe(p) or p.get("fertilized",false) or int(r.compost)<=0:return {}
	r.compost-=1;r.plots[slot].fertilized=true
	var c:=data.duplicate(true);put(c,r);return c
static func harvest(data:Dictionary,slot:String,day:int)->Dictionary:
	if not shop_open(data) or day!=Home.day(data) or not slots(data).has(slot):return {}
	var r:=read(data);var p:=plot(data,slot)
	if not ripe(p):return {}
	var id:=str(p.id);var amount:=int(CROPS[id]["yield"])+(1 if p.get("fertilized",false) else 0)
	if int(r.produce.get(id,0))+amount>CAP:return {}
	r.produce[id]=maxi(0,int(r.produce.get(id,0)))+amount;r.discovered[id]=true
	if kind(slot)=="tree":
		r.plots[slot]={"id":id,"growth":0,"water_day":-1,"credited":day-1,"mature":true,"fertilized":false}
	else:r.plots.erase(slot)
	var c:=data.duplicate(true);put(c,r);return c
static func known(data:Dictionary,id:String)->bool:return bool(read(data).discovered.get(id,false))
static func count(data:Dictionary,id:String)->int:return clampi(int(read(data).produce.get(id,0)),0,CAP)
static func has_known(data:Dictionary,required:Array)->bool:
	for id in required:
		if not known(data,str(id)):return false
	return true
static func has_ingredients(data:Dictionary,required:Dictionary)->bool:
	for id in required:
		if not CROPS.has(id) or int(required[id])<=0 or count(data,id)<int(required[id]):return false
	return not required.is_empty()
static func spend_ingredients(data:Dictionary,required:Dictionary)->Dictionary:
	if not has_ingredients(data,required):return {}
	var c:=data.duplicate(true);var r:=read(c)
	for id in required:r.produce[id]=int(r.produce[id])-int(required[id])
	put(c,r);return c

static func transplant(data:Dictionary,slot:String,day:int)->Dictionary:
	if not shop_open(data) or day!=Home.day(data) or not slots(data).has(slot) or kind(slot)!="tree":return {}
	var r:=read(data);var p:=plot(data,slot)
	if p.is_empty() or owned(data,str(p.id))>=CAP:return {}
	r.seeds[p.id]=owned(data,str(p.id))+1;r.plots.erase(slot)
	var c:=data.duplicate(true);put(c,r);return c
