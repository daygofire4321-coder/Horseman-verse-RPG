extends RefCounted
## Campaign-local fishing economy. Fish can be kept for cooking, sold or
## converted to food; each fish can only be used once. No daily action spent.
const Food := preload("res://scripts/core/household_food.gd")
const DAILY_LIMIT := 5
const BASKET_LIMIT := 30
const SPOTS := {
	"pond":{"name":"Quiet Pond","stage":0,"fish":["tilapia","perch","golden_carp"]},
	"river":{"name":"Forest River","stage":0,"fish":["river_trout","catfish","silver_eel"]},
	"coast":{"name":"Cliffside Coast","stage":0,"fish":["mullet","snapper","moonfin"]}
}
const FISH := {
	"tilapia":{"name":"Tilapia","food":1,"gold":2,"difficulty":1.0,"color":"#a1b99b","rarity":"Common"},
	"perch":{"name":"Striped Perch","food":1,"gold":3,"difficulty":1.2,"color":"#dfb85f","rarity":"Uncommon"},
	"golden_carp":{"name":"Golden Carp","food":2,"gold":7,"difficulty":1.65,"color":"#f6b744","rarity":"Rare"},
	"river_trout":{"name":"River Trout","food":1,"gold":2,"difficulty":1.05,"color":"#9eb4b8","rarity":"Common"},
	"catfish":{"name":"River Catfish","food":2,"gold":4,"difficulty":1.3,"color":"#8d8899","rarity":"Uncommon"},
	"silver_eel":{"name":"Silver Eel","food":2,"gold":8,"difficulty":1.75,"color":"#afd6d7","rarity":"Rare"},
	"mullet":{"name":"Coastal Mullet","food":1,"gold":2,"difficulty":1.1,"color":"#b8c5cb","rarity":"Common"},
	"snapper":{"name":"Crimson Snapper","food":2,"gold":4,"difficulty":1.35,"color":"#e17f74","rarity":"Uncommon"},
	"moonfin":{"name":"Moonfin","food":2,"gold":9,"difficulty":1.9,"color":"#c5b1f1","rarity":"Rare"}
}
const SHOP := {"bait":{"name":"Fresh bait · 3","cost":3},"sturdy":{"name":"Sturdy rod","cost":14},"fine":{"name":"Fine reel","cost":24}}
static func love(data:Dictionary)->Dictionary:return data.get("campaigns",{}).get("love_beyond",{})
static func available(data:Dictionary)->bool:return int(love(data).get("opening_parts_completed",0))>=9
static func day(data:Dictionary)->int:return maxi(0,int(love(data).get("adventures",{}).get("day",0)))
static func read(data:Dictionary)->Dictionary:
	var raw:Dictionary=love(data).get("fishing",{})
	var r:=raw.duplicate(true)
	r["serial"]=maxi(0,int(r.get("serial",0)))
	r["bait"]=clampi(int(r.get("bait",0)),0,99)
	r["rod"]=clampi(int(r.get("rod",0)),0,2)
	r["caught_today"]=clampi(int(r.get("caught_today",0)),0,DAILY_LIMIT) if int(r.get("day",-1))==day(data) else 0
	r["day"]=day(data)
	r["basket"]=r.get("basket",{})
	r["journal"]=r.get("journal",{})
	r["job"]=r.get("job",{})
	if not r.job is Dictionary or int(r.job.get("day",-1))!=day(data) or not FISH.has(str(r.job.get("fish",""))) or not SPOTS.has(str(r.job.get("spot",""))):
		r.job={}
	else:
		var j:Dictionary=r.job
		r.job={"token":int(j.get("token",0)),"day":int(j.day),"spot":str(j.spot),"fish":str(j.fish),"rod":clampi(int(j.get("rod",0)),0,2),"bait":bool(j.get("bait",false))}
	return r
static func put(data:Dictionary,r:Dictionary)->void:data.get_or_add("campaigns",{}).get_or_add("love_beyond",{})["fishing"]=r.duplicate(true)
static func count(data:Dictionary,id:String)->int:return maxi(0,int(read(data).basket.get(id,0)))
static func known(data:Dictionary,id:String)->bool:return int(read(data).journal.get(id,0))>0
static func basket_size(r:Dictionary)->int:
	var n:=0
	for id in FISH:n+=maxi(0,int(r.basket.get(id,0)))
	return n
static func can_cast(data:Dictionary,spot:String,bait:bool)->bool:
	var r:=read(data)
	return available(data) and SPOTS.has(spot) and r.job.is_empty() and int(r.caught_today)<DAILY_LIMIT and basket_size(r)<BASKET_LIMIT and (not bait or int(r.bait)>0)
static func start(data:Dictionary,spot:String,bait:bool,roll:float=-1.0)->Dictionary:
	if not can_cast(data,spot,bait):return {}
	var c:=data.duplicate(true);var r:=read(c)
	var p:=randf() if roll<0.0 else clampf(roll,0.0,0.9999)
	var i:=2 if p<(0.13 if bait else 0.05) else (1 if p<(0.52 if bait else 0.31) else 0)
	r.serial+=1
	if bait:r.bait-=1
	r.job={"token":r.serial,"day":day(c),"spot":spot,"fish":SPOTS[spot].fish[i],"rod":r.rod,"bait":bait}
	put(c,r);return c
static func finish(data:Dictionary,token:int,success:bool)->Dictionary:
	var r:=read(data)
	if not available(data) or r.job.is_empty() or int(r.job.token)!=token:return {}
	var id:=str(r.job.fish)
	if not FISH.has(id):return {}
	if success:
		if int(r.caught_today)>=DAILY_LIMIT or basket_size(r)>=BASKET_LIMIT:return {}
		r.caught_today+=1
		r.basket[id]=int(r.basket.get(id,0))+1
		r.journal[id]=int(r.journal.get(id,0))+1
	r.job={}
	var c:=data.duplicate(true);put(c,r);return c
static func can_buy(data:Dictionary,id:String)->bool:
	if not available(data) or not SHOP.has(id):return false
	var r:=read(data)
	return int(love(data).get("economy",{}).get("gold",0))>=int(SHOP[id].cost) and (int(r.bait)<=96 if id=="bait" else (int(r.rod)==0 if id=="sturdy" else int(r.rod)==1))
static func buy(data:Dictionary,id:String)->Dictionary:
	if not can_buy(data,id):return {}
	var c:=data.duplicate(true);var r:=read(c)
	if id=="bait":r.bait+=3
	else:r.rod+=1
	var e:Dictionary=love(c).get_or_add("economy",{});e.gold=int(e.get("gold",0))-int(SHOP[id].cost)
	put(c,r);return c
static func consume(data:Dictionary,id:String,kind:String)->Dictionary:
	if not available(data) or not FISH.has(id) or count(data,id)<1 or kind not in ["food","sell","cook"]:return {}
	var c:=data.duplicate(true);var r:=read(c)
	if kind=="food":
		var pantry:=Food.read(c)
		if Food.capacity(pantry)-int(pantry.food)<int(FISH[id].food):return {}
		Food.add_food(pantry,int(FISH[id].food));Food.write(c,pantry)
	elif kind=="sell":
		var e:Dictionary=love(c).get_or_add("economy",{});e.gold=maxi(0,int(e.get("gold",0)))+int(FISH[id].gold)
	r.basket[id]=int(r.basket[id])-1
	put(c,r);return c
