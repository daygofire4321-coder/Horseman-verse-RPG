extends RefCounted
## Cosmetic sculpting: recipe discovery is derived from genuine campaign
## progress. No new power, story flags, consumable slots or paid currency.
const Store:=preload("res://scripts/core/content_store.gd")
const Projects:=preload("res://scripts/core/household_projects.gd")
const Shape:=preload("res://scripts/core/figurine_shape.gd")
const SLOTS:=["head","body","tail","wings","horns"]
const OPTIONAL:=["tail","wings","horns"]
const MATERIALS:Dictionary={"wood":{"name":"Wood","cost":1,"currency":"timber","stage":0},
	"stone":{"name":"Stone","cost":4,"currency":"gold","stage":3},
	"metal":{"name":"Metal","cost":8,"currency":"gold","stage":5}}
const DISPLAY:= {"niche":"Cave niche","table":"Dining table","bookshelf":"Bookshelf","display":"Pedestal"}
const SHELF_SLOTS:=["bookshelf","bookshelf_2","bookshelf_3","bookshelf_4","bookshelf_5","bookshelf_6"]
const SALE_BASE:Dictionary={"wood":2,"stone":3,"metal":5}
const SALE_PREMIUM:Dictionary={"wood":6,"stone":6,"metal":9}
const STAGE_NAMES:=["Carve","Sand","Polish"]
const POINTS: Array=[
	[Vector2(.31,.42),Vector2(.47,.42),Vector2(.63,.42),Vector2(.79,.42)],
	[Vector2(.27,.36),Vector2(.49,.36),Vector2(.71,.36),Vector2(.27,.69),Vector2(.49,.69),Vector2(.71,.69)],
	[Vector2(.30,.32),Vector2(.68,.32),Vector2(.49,.50),Vector2(.30,.70),Vector2(.68,.70)]
]
static var _catalog:Dictionary={}
static func catalog()->Dictionary:
	if _catalog.is_empty():
		for p:Dictionary in Store.read_dictionary("res://data/figurines/parts.json").get("parts",[]):_catalog[p.id]=p
	return _catalog
static func parts(slot:String)->Array:
	var result:Array=[]
	for p:Dictionary in catalog().values():
		if p.slot==slot:result.append(p)
	return result
static func _love(data:Dictionary)->Dictionary:return data.get("campaigns",{}).get("love_beyond",{})
static func _hunts(data:Dictionary)->int:
	var n:=0
	for r in _love(data).get("interludes",{}).values():
		if r is Dictionary:n+=maxi(0,int(r.get("hunts",0)))
	return n
static func _adventures(data:Dictionary)->int:
	var seen:Dictionary={}
	var l:=_love(data)
	for id in l.get("field_outcomes",{}):seen[id]=true
	for id in l.get("adventures",{}).get("recent",{}):seen[id]=true
	return seen.size()
static func unlocked(data:Dictionary,id:String)->bool:
	var p:Dictionary=catalog().get(id,{})
	if p.is_empty():return false
	match str(p.unlock):
		"starter":return true
		"project":return Projects.stage(data)>=int(p.value)
		"hunt":return _hunts(data)>=int(p.value)
		"adventure":return _adventures(data)>=int(p.value)
		"animal":return _love(data).get("enemy_intel",{}).get(str(p.value[0]),false) or _hunts(data)>=int(p.value[1])
		"boss":return _love(data).get("field_outcomes",{}).get("cliffside_wyvern","")=="fight"
	return false
static func unlocked_count(data:Dictionary,slot:String="")->int:
	var n:=0
	for p:Dictionary in catalog().values():
		if (slot=="" or p.slot==slot) and unlocked(data,p.id):n+=1
	return n
static func read(data:Dictionary)->Dictionary:
	var raw:Variant=_love(data).get("figurines",{})
	var r:Dictionary=raw.duplicate(true) if raw is Dictionary else {}
	r["built"]=bool(r.get("built",false))
	r["serial"]=maxi(0,int(r.get("serial",0)))
	r["active"]=r.get("active",{}) if r.get("active",{}) is Dictionary else {}
	r["collection"]=r.get("collection",[]) if r.get("collection",[]) is Array else []
	r["displayed"]=r.get("displayed",{}) if r.get("displayed",{}) is Dictionary else {}
	var draft:Dictionary={"head":"head_rabbit","body":"body_rabbit","tail":"tail_rabbit","wings":"","horns":"","material":"wood"}
	if r.get("draft",{}) is Dictionary:draft.merge(r.get("draft",{}),true)
	r["draft"]=draft
	return r
static func put(data:Dictionary,r:Dictionary)->void:
	data.get_or_add("campaigns",{}).get_or_add("love_beyond",{})["figurines"]=r.duplicate(true)
static func _spend(c:Dictionary,currency:String,amount:int)->bool:
	if amount<0:return false
	var l:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
	if currency=="timber":
		if int(Projects.status(c).timber)<amount:return false
		var h:Dictionary=l.get_or_add("home_projects",{})
		h["timber_spent"]=maxi(0,int(h.get("timber_spent",0)))+amount
	elif currency=="gold":
		var e:Dictionary=l.get_or_add("economy",{})
		if int(e.get("gold",0))<amount:return false
		e["gold"]=int(e.get("gold",0))-amount
	else:return false
	return true
static func _refund(c:Dictionary,currency:String,amount:int)->void:
	var l:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{})
	if currency=="timber":
		var h:Dictionary=l.get_or_add("home_projects",{})
		h["timber_spent"]=maxi(0,int(h.get("timber_spent",0))-amount)
	elif currency=="gold":
		var e:Dictionary=l.get_or_add("economy",{})
		e["gold"]=maxi(0,int(e.get("gold",0)))+amount
static func can_build(data:Dictionary)->bool:
	return not read(data).built and Projects.stage(data)>=1 and int(Projects.status(data).timber)>=2 and int(Projects.status(data).gold)>=8
static func build(data:Dictionary)->Dictionary:
	if not can_build(data):return {}
	var c:=data.duplicate(true)
	if not _spend(c,"timber",2) or not _spend(c,"gold",8):return {}
	var r:=read(c);r.built=true;put(c,r)
	return c
static func material_unlocked(data:Dictionary,id:String)->bool:
	return MATERIALS.has(id) and Projects.stage(data)>=int(MATERIALS[id].stage)
static func _valid_part(data:Dictionary,slot:String,id:String)->bool:
	if id=="":return OPTIONAL.has(slot)
	return catalog().has(id) and catalog()[id].slot==slot and unlocked(data,id)
static func choose(data:Dictionary,slot:String,id:String)->Dictionary:
	var r:=read(data)
	if not r.built or not r.active.is_empty():return {}
	if slot=="material":
		if not material_unlocked(data,id):return {}
	elif not SLOTS.has(slot) or not _valid_part(data,slot,id):return {}
	var c:=data.duplicate(true)
	r.draft[slot]=id;put(c,r);return c
static func randomize_draft(data:Dictionary)->Dictionary:
	var r:=read(data)
	if not r.built or not r.active.is_empty():return {}
	var rng:=RandomNumberGenerator.new();rng.randomize()
	for slot:String in SLOTS:
		var choices:Array=[""] if OPTIONAL.has(slot) else []
		for p:Dictionary in parts(slot):
			if unlocked(data,p.id):choices.append(p.id)
		if not choices.is_empty():r.draft[slot]=choices[rng.randi_range(0,choices.size()-1)]
	var c:=data.duplicate(true);put(c,r);return c
static func can_begin(data:Dictionary)->bool:
	var r:=read(data)
	if not r.built or not r.active.is_empty():return false
	for slot:String in SLOTS:
		if not _valid_part(data,slot,str(r.draft.get(slot,""))):return false
	var mat:=str(r.draft.material)
	if not material_unlocked(data,mat):return false
	var spec:Dictionary=MATERIALS[mat]
	return int(Projects.status(data).get(spec.currency,0))>=int(spec.cost)
static func begin(data:Dictionary)->Dictionary:
	if not can_begin(data):return {}
	var c:=data.duplicate(true)
	var r:=read(c);var spec:Dictionary=MATERIALS[r.draft.material]
	if not _spend(c,str(spec.currency),int(spec.cost)):return {}
	r.serial+=1
	r.active={"token":r.serial,"design":r.draft.duplicate(true),"stage":0,"hits":[],"cells":[],"currency":spec.currency,"reserved":spec.cost}
	put(c,r);return c
static func points(step:int)->Array:return POINTS[step] if step>=0 and step<POINTS.size() else []
static func _group(allowed:Array[int],step:int,index:int)->Array[int]:
	var total:=points(step).size()
	var result:Array[int]=[]
	if total<=0 or index<0 or index>=total:return result
	var start:=floori(float(index*allowed.size())/total)
	var end:=floori(float((index+1)*allowed.size())/total)
	result.assign(allowed.slice(start,end))
	return result

static func progress(job:Dictionary)->Array[int]:
	var step:=int(job.get("stage",-1))
	var allowed:=Shape.allowed(job.get("design",{}),step)
	var valid:Dictionary={}
	for id:int in allowed:valid[id]=true
	var done:Dictionary={}
	for raw in job.get("cells",[]):
		var id:=int(raw)
		if valid.has(id):done[id]=true
	# Convert saved legacy numbered marks into evenly sized surface passes.
	# No lost progress or another material charge when loading an old job.
	for raw in job.get("hits",[]):
		for id:int in _group(allowed,step,int(raw)):done[id]=true
	var result:Array[int]=[]
	for id:int in allowed:
		if done.has(id):result.append(id)
	return result

static func sculpt_cells(data:Dictionary,token:int,step:int,ids:Array)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or int(j.get("token",-1))!=token or int(j.get("stage",-1))!=step:return {}
	var allowed:=Shape.allowed(j.design,step)
	if allowed.is_empty():return {}
	var valid:Dictionary={}
	for id:int in allowed:valid[id]=true
	var done:=progress(j);var before:=done.size()
	var hits:Dictionary={}
	for id:int in done:hits[id]=true
	for raw in ids:
		var id:=int(raw)
		if valid.has(id) and not hits.has(id):
			done.append(id);hits[id]=true
	if before==done.size():return {}
	var c:=data.duplicate(true)
	j["cells"]=done;j["hits"]=[]
	if done.size()==allowed.size():
		j.stage=step+1;j.cells=[];j.hits=[]
	put(c,r);return c

# The accessible Tool Pass action and older automated clients use a
# deterministic section of the same surface, not a separate reward path.
static func sculpt(data:Dictionary,token:int,step:int,index:int)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or int(j.get("token",-1))!=token or int(j.get("stage",-1))!=step:return {}
	return sculpt_cells(data,token,step,_group(Shape.allowed(j.design,step),step,index))

static func cancel(data:Dictionary,token:int)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or int(j.get("token",-1))!=token:return {}
	var c:=data.duplicate(true)
	var spec:Dictionary=MATERIALS.get(j.get("design",{}).get("material",""),{})
	if not spec.is_empty():_refund(c,str(spec.currency),clampi(int(j.get("reserved",0)),0,int(spec.cost)))
	r.active={};put(c,r);return c
static func complete(data:Dictionary,token:int,title:String)->Dictionary:
	var r:=read(data);var j:Dictionary=r.active
	if j.is_empty() or j.get("token",-1)!=token or int(j.get("stage",-1))!=3:return {}
	var c:=data.duplicate(true)
	var name:=title.strip_edges().left(30)
	if name.is_empty():name="Figurine %d" % token
	if r.collection.any(func(f):return int(f.get("id",-1))==token):return {}
	r.collection.append({"id":token,"name":name,"design":j.design.duplicate(true)})
	r.active={};put(c,r);return c
static func find(data:Dictionary,id:int)->Dictionary:
	for f:Dictionary in read(data).collection:
		if int(f.id)==id:return f
	return {}
static func can_display(data:Dictionary,location:String)->bool:
	if not DISPLAY.has(location) and not SHELF_SLOTS.has(location):return false
	var furniture:="bookshelf" if SHELF_SLOTS.has(location) else location
	return location=="niche" or _love(data).get("carpentry",{}).get("owned",{}).has(furniture)
static func display(data:Dictionary,location:String,id:int)->Dictionary:
	if not can_display(data,location) or (id>=0 and find(data,id).is_empty()):return {}
	var r:=read(data)
	for spot in r.displayed.keys():
		if id>=0 and int(r.displayed[spot])==id:r.displayed.erase(spot)
	if id<0:r.displayed.erase(location)
	else:r.displayed[location]=id
	var c:=data.duplicate(true);put(c,r);return c


static func displayed_location(data:Dictionary,id:int)->String:
	var r:=read(data)
	for location in r.displayed:
		if int(r.displayed[location])==id:return str(location)
	return ""

static func grade(score:int)->String:
	return "Masterwork" if score>=95 else "Fine" if score>=80 else "Good" if score>=60 else "Rough" if score>=40 else "Amateur"

static func price(f:Dictionary)->int:
	if f.is_empty():return 0
	var material:String=str(f.get("design",{}).get("material",""))
	if not SALE_BASE.has(material):return 0
	# Earlier 2D sculptures are ungraded; a middle-value sale preserves
	# their usefulness without pretending the player earned a score.
	var score:=clampi(int(f.get("quality",65)),0,100)
	return int(SALE_BASE[material])+roundi(float(SALE_PREMIUM[material])*score/100.0)

static func sell(data:Dictionary,id:int)->Dictionary:
	var f:=find(data,id);var value:=price(f)
	if value<=0 or not displayed_location(data,id).is_empty():return {}
	var c:=data.duplicate(true);var r:=read(c)
	for i in r.collection.size():
		if int(r.collection[i].get("id",-1))==id:
			r.collection.remove_at(i)
			var economy:Dictionary=c.get_or_add("campaigns",{}).get_or_add("love_beyond",{}).get_or_add("economy",{})
			economy["gold"]=maxi(0,int(economy.get("gold",0)))+value
			put(c,r);return c
	return {}

static func complete_volume(data:Dictionary,title:String,material:String,picks:Array,score:int,png:String,preset:int=-1)->Dictionary:
	var r:=read(data)
	if not r.built or not r.active.is_empty() or not material_unlocked(data,material):return {}
	if score<0 or score>100 or png.length()>175000 or png.is_empty():return {}
	if preset<-1 or preset>2 or (preset==-1 and picks.size()!=5) or (preset>=0 and not picks.is_empty()):return {}
	for i in picks.size():
		if not (picks[i] is int or picks[i] is float) or int(picks[i])<(-1 if i>=2 else 0) or int(picks[i])>=[20,18,8,6,8][i]:return {}
	if preset==-1:
		for i in 5:
			if int(picks[i])>=0 and not volume_allowed(data,i,int(picks[i])):return {}
	if png.length()%4!=0:return {}
	var png_bytes:=Marshalls.base64_to_raw(png)
	if png_bytes.size()<24 or png_bytes[0]!=137 or png_bytes[1]!=80 or png_bytes[2]!=78 or png_bytes[3]!=71:return {}
	var image:=Image.new()
	if image.load_png_from_buffer(png_bytes)!=OK or image.get_size()!=Vector2i(192,192):return {}
	var spec:Dictionary=MATERIALS[material]
	var c:=data.duplicate(true)
	if not _spend(c,str(spec.currency),int(spec.cost)):return {}
	r.serial+=1
	var name:=title.strip_edges().left(30)
	if name.is_empty():name="Figurine %d" % r.serial
	r.collection.append({"id":r.serial,"name":name,"quality":score,"design":{"material":material,"volume_parts":picks.duplicate(),"volume_preset":preset,"sprite_png":png}})
	r.erase("volume_draft")
	put(c,r);return c


static func volume_allowed(data:Dictionary,category:int,index:int)->bool:
	if category<0 or category>=5 or index<0 or index>=[20,18,8,6,8][category]:return false
	# Basic woodland forms at the workbench; more patterns earned through
	# existing homestead and genuine discovery milestones.
	if (category==0 and index==19) or (category==3 and index==4):
		return _love(data).get("field_outcomes",{}).get("cliffside_wyvern","")=="fight"
	var starter:int=[5,5,2,1,2][category]
	if index<starter:return true
	var remaining:float=float(index-starter+1)/float([20,18,8,6,8][category]-starter)
	var tier:=ceili(remaining*5.0)
	return Projects.stage(data)>=tier+1 or _hunts(data)+_adventures(data)>=tier*3
