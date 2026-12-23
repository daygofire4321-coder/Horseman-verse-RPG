extends RefCounted
## Optional furniture, separate from stats, story, training and inventory.
const Home:=preload("res://scripts/core/household_projects.gd")
const RECIPES:Dictionary={
	"table":{"name":"Dining Table","cost":2},
	"bench":{"name":"Long Bench","cost":1},
	"bookshelf":{"name":"Bookshelf","cost":2},
	"chest":{"name":"Storage Chest","cost":2},
	"stool":{"name":"Woven Stool","cost":1},
	"display":{"name":"Display Pedestal","cost":1},
	"practice":{"name":"Scrap Wood Practice","cost":0}
}
const STEP_NAMES:=["Measure","Saw","Assemble","Sand","Finish"]
const INSTRUCTIONS:=[
	"Tap the ruler marks to measure the boards.",
	"Drag the saw along the marked cut, or tap each mark.",
	"Tap each joint to fit the pieces together.",
	"Swipe across the rough patches, or tap each one until smooth.",
	"Brush across the surfaces to apply your chosen finish."
]
const FINISHES:Dictionary={"wax":"Clear wax","oil":"Warm oil"}
const SLOTS:Dictionary={"left":"Left nook","back":"Back wall","center":"Center","right":"Right nook"}
const ANCHORS:Dictionary={"left":Vector2(.19,.76),"back":Vector2(.43,.64),"center":Vector2(.61,.86),"right":Vector2(.84,.75)}
const POINTS: Array=[
	[Vector2(.18,.47),Vector2(.50,.47),Vector2(.82,.47)],
	[Vector2(.14,.55),Vector2(.38,.55),Vector2(.62,.55),Vector2(.86,.55)],
	[Vector2(.25,.27),Vector2(.75,.27),Vector2(.25,.74),Vector2(.75,.74)],
	[Vector2(.22,.30),Vector2(.50,.30),Vector2(.78,.30),Vector2(.22,.70),Vector2(.50,.70),Vector2(.78,.70)],
	[Vector2(.21,.30),Vector2(.79,.30),Vector2(.50,.49),Vector2(.21,.71),Vector2(.79,.71)]
]
static func points(step:int)->Array:
	return POINTS[step] if step>=0 and step<POINTS.size() else []
static func read(data:Dictionary)->Dictionary:
	var raw:Variant=data.get("campaigns",{}).get("love_beyond",{}).get("carpentry",{})
	var r:Dictionary=raw.duplicate(true) if raw is Dictionary else {}
	if not r.get("owned",{}) is Dictionary:r["owned"]={}
	if not r.get("placed",{}) is Dictionary:r["placed"]={}
	if not r.get("active",{}) is Dictionary:r["active"]={}
	r["owned"]=r.get("owned",{})
	r["placed"]=r.get("placed",{})
	r["active"]=r.get("active",{})
	r["serial"]=maxi(0,int(r.get("serial",0)))
	return r
static func put(data:Dictionary,r:Dictionary)->void:
	data.get_or_add("campaigns",{}).get_or_add("love_beyond",{})["carpentry"]=r.duplicate(true)
static func can_start(data:Dictionary,id:String)->bool:
	var r:=read(data)
	return RECIPES.has(id) and r.active.is_empty() and not r.owned.has(id) and int(Home.status(data).timber)>=int(RECIPES[id].cost)
static func begin(data:Dictionary,id:String)->Dictionary:
	if not can_start(data,id):return {}
	var c:=data.duplicate(true)
	var r:=read(c)
	r.serial+=1
	r.active={"id":id,"token":r.serial,"step":0,"hits":[],"finish":"","reserved":int(RECIPES[id].cost)}
	var h:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("home_projects",{})
	h["timber_spent"]=maxi(0,int(h.get("timber_spent",0)))+int(r.active.reserved)
	put(c,r)
	return c
static func finish_choice(data:Dictionary,token:int,id:String)->Dictionary:
	var r:=read(data)
	if not FINISHES.has(id) or r.active.get("token",-1)!=token or r.active.get("step")!=4 or not r.active.get("hits",[]).is_empty():return {}
	var c:=data.duplicate(true)
	r.active.finish=id
	put(c,r)
	return c
static func mark(data:Dictionary,token:int,step:int,index:int)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or int(j.get("token",-1))!=token or int(j.get("step",-1))!=step or index<0 or index>=points(step).size():return {}
	if j.get("hits",[]).has(index) or (step==4 and not FINISHES.has(j.get("finish",""))):return {}
	var c:=data.duplicate(true)
	j.hits.append(index)
	if j.hits.size()==points(step).size():
		if step<4:
			j.step=step+1
			j.hits=[]
		else:
			var id:=str(j.id)
			if id!="practice":
				if r.owned.has(id):return {}
				r.owned[id]=str(j.finish)
			r["last_completed"]=id
			r.active={}
	put(c,r)
	return c
static func cancel(data:Dictionary,token:int)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or int(j.get("token",-1))!=token:return {}
	var c:=data.duplicate(true)
	var h:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("home_projects",{})
	var held:=mini(maxi(0,int(j.get("reserved",0))),int(RECIPES.get(str(j.get("id","")),{}).get("cost",0)))
	h["timber_spent"]=maxi(0,int(h.get("timber_spent",0))-held)
	r.active={}
	put(c,r)
	return c
static func place(data:Dictionary,id:String,slot:String)->Dictionary:
	var r:=read(data)
	if not SLOTS.has(slot) or (not id.is_empty() and not r.owned.has(id)):return {}
	var c:=data.duplicate(true)
	if id.is_empty():
		r.placed.erase(slot)
	else:
		# Moving removes the original placement; replacing stores the old item.
		for old in r.placed.keys():
			if r.placed[old]==id:r.placed.erase(old)
		r.placed[slot]=id
	put(c,r)
	return c
