extends RefCounted
## Three optional puzzle-led reports. Only explicit transactions alter the
## caller-owned Blades save. Replays use a disposable copy in the controller.
const N:=preload("res://scripts/blades/folklore_nurikabe.gd")
const D:=preload("res://scripts/blades/folklore_baobhan_sith.gd")
const F:=preload("res://scripts/blades/folklore_afanc.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const KEY:="folklore_cases"
const IDS:=["nurikabe","baobhan_sith","afanc"]
const MODULES:={"nurikabe":N,"baobhan_sith":D,"afanc":F}
const BOSSES:={"baobhan_sith":{"enemy_hp":143,"enemy_attack":10},"afanc":{"enemy_hp":166,"enemy_attack":12}}

static func module(id:String)->Script:
	return MODULES.get(id,null)

static func record(id:String)->Dictionary:
	var m:=module(id)
	if m==null:return {}
	var c:=m.get_script_constant_map()
	return {"id":id,"title":c.TITLE,"level":c.LEVEL,"required_tremors":c.REQUIRED_TREMORS,"location":c.LOCATION,"creature":c.CREATURE,"reward_id":c.REWARD_ID,"reward_name":c.REWARD_NAME,"intro":c.INTRO,"ending":c.ENDING}

static func available(data:Dictionary,id:String)->bool:
	var r:=record(id)
	return not r.is_empty() and T.actor_unlocked(data,T.VYRDEN) and A.completed(data,"tremors")>=int(r.required_tremors)

static func initial(id:String)->Dictionary:
	return {"puzzle":module(id).initial(),"won":false,"completed":false}

static func _valid_case(data:Dictionary,id:String,raw:Variant)->bool:
	if not available(data,id) or not raw is Dictionary or raw.size()!=3:return false
	if not raw.get("puzzle") is Dictionary or not raw.get("won") is bool or not raw.get("completed") is bool:return false
	if not module(id).valid(raw.puzzle):return false
	var route:Variant=raw.puzzle.get("route")
	if not route is String or route not in ["","peace","fight"]:return false
	if route=="fight" and id not in BOSSES:return false
	if raw.won and route!="fight":return false
	if raw.completed and not (route=="peace" or (route=="fight" and raw.won)):return false
	return true

static func valid_state(data:Dictionary)->bool:
	var raw:Variant=data.get(KEY,{})
	if not raw is Dictionary or raw.size()>IDS.size():return false
	for id in raw:
		if id not in IDS or not _valid_case(data,str(id),raw[id]):return false
	return true

static func state(data:Dictionary,id:String)->Dictionary:
	var raw:Variant=data.get(KEY,{})
	if id not in IDS:return {}
	if raw is Dictionary and raw.has(id) and _valid_case(data,id,raw[id]):
		return raw[id].duplicate(true)
	return {}

static func _put(data:Dictionary,id:String,s:Dictionary)->void:
	var raw:Dictionary=data.get(KEY,{}).duplicate(true)
	raw[id]=s
	data[KEY]=raw

static func accept(data:Dictionary,id:String)->bool:
	if not available(data,id) or not valid_state(data) or not state(data,id).is_empty():return false
	var s:=initial(id)
	if not _valid_case(data,id,s):return false
	_put(data,id,s)
	return true

static func act(data:Dictionary,id:String,action:String)->bool:
	if not valid_state(data):return false
	var s:=state(data,id)
	if s.is_empty() or s.completed or str(s.puzzle.route)!="":return false
	if not module(id).apply(s.puzzle,action) or not _valid_case(data,id,s):return false
	_put(data,id,s)
	return true

static func encounter(data:Dictionary,id:String)->Dictionary:
	if id not in BOSSES or not valid_state(data):return {}
	var s:=state(data,id)
	if s.is_empty() or s.puzzle.route!="fight" or s.won or s.completed:return {}
	var r:=record(id)
	r.merge(BOSSES[id],true)
	r.enemy=r.creature
	r.enemy_sprite=r.location
	r.label=r.title
	r.vault_profile="folklore_"+id
	r.folklore_id=id
	r.lineup="trio"
	r.inspected=true
	return r

static func victory(data:Dictionary,id:String)->bool:
	if encounter(data,id).is_empty():return false
	var s:=state(data,id)
	s.won=true
	_put(data,id,s)
	return true

static func finish(data:Dictionary,id:String)->bool:
	if not valid_state(data):return false
	var s:=state(data,id)
	if s.is_empty() or s.completed or not (s.puzzle.route=="peace" or s.won):return false
	s.completed=true
	_put(data,id,s)
	return true

static func reward_ids(data:Dictionary)->Array:
	var result:Array=[]
	if not valid_state(data):return result
	for id in IDS:
		if bool(state(data,id).get("completed",false)):result.append(record(id).reward_id)
	return result
