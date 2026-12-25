extends RefCounted
## A compact, saveable invisible-wall maze. Nothing reveals an interior wall
## until the trio actually touches it; the player's map only records discoveries.
const ID := "nurikabe"
const TITLE := "The Neighborhood That Goes Nowhere"
const LEVEL := 5
const REQUIRED_TREMORS := 2
const LOCATION := "folklore_nurikabe"
const CREATURE := "Nurikabe"
const REWARD_ID := "wayfarers_compass"
const REWARD_NAME := "Wayfarer's Compass"
const LORE := "In Japanese folklore the Nurikabe is a mysterious wall that appears at night and obstructs travelers. Some accounts say it vanishes if one sweeps at its base. It need not be a visible creature; our little sketch depicts the magic condensing into a wall."
const INTRO := [
	{"speaker":"Narrator","text":"A quiet residential district has become a maze. Residents can see their homes but cannot reach them. Unseen barriers block the streets, even where the pavement is perfectly clear."},
	{"speaker":"Calysta","portrait":"calysta_jacket_concerned","text":"We should help them find their way home! I'll make a map as we go."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"It's a road. How hard can it b—"},
	{"speaker":"Narrator","text":"THUNK. Clover makes forceful acquaintance with an entirely invisible wall."},
	{"speaker":"Vyrden","portrait":"vyrden_thoughtful","text":"A Nurikabe. Japanese tales describe a wall that obstructs nighttime travelers without warning. I suspect this Tremor has spread its influence across the entire neighborhood."},
	{"speaker":"Calysta","portrait":"calysta_jacket_concerned","text":"Then let's find the way around! Clover, please stop trying to fight the sidewalk."}
]
const ENDING := [
	{"speaker":"Narrator","text":"The quiet magic gathers into a little wall of mist. Following Vyrden's suggestion, Calysta gently sweeps the dust at its base. The apparition dissolves, and the neighborhood's streets become ordinary again."},
	{"speaker":"Calysta","portrait":"calysta_jacket_concerned","text":"See? Nobody had to get hurt. Look at this map! We can get everyone home now."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Speak for yourself. My nose has a different opinion."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"May peace find you. And your nose."},
	{"speaker":"Narrator","text":"A tiny brass compass rests where the mist faded. Its needle steadies even as the last strange current of magic ebbs away."}
]
const WIDTH := 5
const HEIGHT := 5
const START := 20
const EXIT := 4
const DIRS := {"north":Vector2i(0,-1),"east":Vector2i(1,0),"south":Vector2i(0,1),"west":Vector2i(-1,0)}
# Canonical undirected edges. All 25 cells are reachable and the exit cannot
# be stranded, even if a player explores all the dead ends first.
const OPEN := ["15:20","10:15","10:11","11:16","16:17","12:17","7:12","6:7","1:6","1:2","2:3","3:8","8:9","4:9","20:21","21:22","22:23","23:24","19:24","18:19","13:18","13:14","5:10","0:5","12:13","2:7"]

static func initial()->Dictionary:
	return {"position":START,"visited":[START],"walls":[],"bumps":0,"hints":0,"last_event":"start","route":""}

static func _integer(v:Variant,lo:int,hi:int)->bool:
	return (v is int or v is float) and is_finite(float(v)) and v==floor(v) and v>=lo and v<=hi

static func _point(n:int)->Vector2i:
	return Vector2i(n%WIDTH,n/WIDTH)

static func _edge(a:int,b:int)->String:
	return "%d:%d" % [mini(a,b),maxi(a,b)]

static func _neighbor(n:int,direction:String)->int:
	if not DIRS.has(direction):return -1
	var p:Vector2i=_point(n)+DIRS[direction]
	if p.x<0 or p.x>=WIDTH or p.y<0 or p.y>=HEIGHT:return -1
	return p.y*WIDTH+p.x

static func _closed_edge(key:String)->bool:
	var parts:=str(key).split(":")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():return false
	var a:=int(parts[0]);var b:=int(parts[1])
	if a<0 or b>=WIDTH*HEIGHT or a>=b or key!=_edge(a,b):return false
	var diff:=(_point(a)-_point(b)).abs()
	return diff.x+diff.y==1 and not OPEN.has(key)

static func valid(st:Dictionary)->bool:
	if st.size()!=7:return false
	if not _integer(st.get("position"),0,WIDTH*HEIGHT-1):return false
	if not _integer(st.get("bumps"),0,1000000) or not _integer(st.get("hints"),0,1000000):return false
	if str(st.get("last_event","")) not in ["start","move","bump","hint","solved"]:return false
	var route:Variant=st.get("route")
	if route not in ["","peace"]:return false
	var pos:=int(st.position)
	if (route=="peace")!=(pos==EXIT):return false
	if (st.last_event=="solved")!=(route=="peace"):return false
	var vs:Variant=st.get("visited")
	var ws:Variant=st.get("walls")
	if not vs is Array or not ws is Array or vs.size()<1 or vs.size()>WIDTH*HEIGHT or ws.size()>WIDTH*(HEIGHT-1)+HEIGHT*(WIDTH-1)-OPEN.size():return false
	var seen:Dictionary={}
	for n in vs:
		if not _integer(n,0,WIDTH*HEIGHT-1) or seen.has(int(n)):return false
		seen[int(n)]=true
	if not seen.has(pos) or not seen.has(START) or (seen.has(EXIT) and route!="peace"):return false
	# Every mapped tile must connect to the start through discovered, open ground.
	var reached:Dictionary={START:true}
	var queue:Array[int]=[START]
	while not queue.is_empty():
		var cur:int=queue.pop_front()
		for dir in DIRS:
			var n:=_neighbor(cur,dir)
			if n>=0 and seen.has(n) and not reached.has(n) and OPEN.has(_edge(cur,n)):
				reached[n]=true;queue.append(n)
	if reached.size()!=seen.size():return false
	var known:Dictionary={}
	for key in ws:
		if not key is String or not _closed_edge(key) or known.has(key):return false
		var parts:=str(key).split(":")
		if not seen.has(int(parts[0])) and not seen.has(int(parts[1])):return false
		known[key]=true
	return int(st.bumps)>=known.size()

static func apply(st:Dictionary,action:String)->bool:
	if not valid(st) or st.route!="":return false
	if action=="hint":
		st.hints=mini(1000000,int(st.hints)+1);st.last_event="hint"
		return true
	var pos:=int(st.position)
	var target:=_neighbor(pos,action)
	if target<0:return false
	var edge:=_edge(pos,target)
	if not OPEN.has(edge):
		if not st.walls.has(edge):st.walls.append(edge)
		st.bumps=mini(1000000,int(st.bumps)+1);st.last_event="bump"
		return true
	st.position=target
	if not st.visited.any(func(n):return int(n)==target):st.visited.append(target)
	st.last_event="move"
	if target==EXIT:
		st.route="peace";st.last_event="solved"
	return true

## Breadth-first hint, never a teleport or reveal-all. Useful immediately on
## returning after a save, and always sends the player along an open path.
static func next_hint(pos:int)->String:
	if pos==EXIT:return ""
	var queue:Array[int]=[pos]
	var first:Dictionary={pos:""}
	while not queue.is_empty():
		var cur:int=queue.pop_front()
		for dir in DIRS:
			var n:=_neighbor(cur,dir)
			if n<0 or first.has(n) or not OPEN.has(_edge(cur,n)):continue
			first[n]=dir if cur==pos else first[cur]
			if n==EXIT:return str(first[n])
			queue.append(n)
	return ""

static func _feedback(st:Dictionary,short:bool)->String:
	match str(st.last_event):
		"start":return "Calysta: I'll map our way. Reach the gold exit."
		"bump":
			match int(st.bumps)%4:
				1:return "THUNK. Clover: I swear that road was open."
				2:return "Calysta: Found another wall! Adding it to the map."
				3:return "Clover: I'm beginning to hate architecture."
				_:return "Vyrden: Still rather solid, I see."
		"hint":
			var direction:=next_hint(int(st.position))
			return "Vyrden: Try %s. The magic is weaker there." % direction.capitalize()
		"solved":return "Calysta: We made it!"
		_:return "Calysta: New route marked." if short else "Calysta: Let's keep our bearings. The map records our explored streets."

class MazeMap extends Control:
	var model:Dictionary={}
	func _ready()->void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw()->void:
		if model.is_empty():return
		var side:=minf(size.x,size.y)-6.0
		var cell:=side/5.0
		var offset:=(size-Vector2(side,side))/2.0
		var font:=ThemeDB.fallback_font
		var p:=Vector2i(int(model.position)%5,int(model.position)/5)
		for n in range(25):
			var xy:=Vector2(n%5,n/5)
			var pt:=offset+xy*cell
			var visited:bool=model.visited.any(func(v):return int(v)==n)
			var shade:=Color("567a9d") if visited else Color("202b3b")
			if n==4:shade=Color("8f703d")
			draw_rect(Rect2(pt+Vector2(1,1),Vector2(cell-2,cell-2)),shade)
			if n==20:
				draw_string(font,pt+Vector2(cell*.23,cell*.68),"S",HORIZONTAL_ALIGNMENT_LEFT,-1,int(cell*.47),Color("d5e5ff"))
			if n==4:
				draw_string(font,pt+Vector2(cell*.12,cell*.65),"EXIT",HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(9,int(cell*.29)),Color("fff1ab"))
			if visited and n!=20 and n!=4:
				draw_circle(pt+Vector2.ONE*cell*.5,maxf(2.1,cell*.083),Color("b3d8f2"))
		draw_rect(Rect2(offset,Vector2(side,side)),Color("8295ab"),false,2.0)
		for key in model.walls:
			var pair:=str(key).split(":")
			var a:=int(pair[0]);var b:=int(pair[1])
			var pt:=offset+Vector2(a%5,a/5)*cell
			if b-a==1:
				draw_line(pt+Vector2(cell,0),pt+Vector2(cell,cell),Color("ffad91"),3.0,true)
			else:
				draw_line(pt+Vector2(0,cell),pt+Vector2(cell,cell),Color("ffad91"),3.0,true)
		var here:=offset+Vector2(p)*cell+Vector2.ONE*cell*.5
		draw_circle(here,cell*.34,Color("1a2536"))
		draw_circle(here,cell*.27,Color("85f1cd"))
		draw_circle(here,cell*.27,Color("e5fff7"),false,1.5,true)

static func _label(parent:Control,words:String,points:int,color:Color)->Label:
	var label:=Label.new()
	label.text=words;label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func _direction(parent:Control,direction:String,pos:int,dispatch:Callable,short:bool)->Button:
	var b:=Button.new()
	b.name="Nurikabe_"+direction
	b.text={"north":"↑ North","west":"← West","east":"East →","south":"↓ South"}[direction]
	b.tooltip_text="Try going "+direction+". Unknown walls are revealed only when touched."
	b.custom_minimum_size=Vector2(0,30 if short else 44)
	b.add_theme_font_size_override("font_size",14 if short else 17)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.disabled=_neighbor(pos,direction)<0
	parent.add_child(b);b.pressed.connect(dispatch.bind(direction))
	return b

static func build(parent:VBoxContainer,st:Dictionary,dispatch:Callable,compact:bool,short:bool)->void:
	if not valid(st):return
	var pos:=int(st.position)
	# Short landscape uses a side-by-side map and controls. Portrait stacks
	# them vertically so direction targets stay thumb-friendly instead of scrolling.
	var row:BoxContainer=VBoxContainer.new() if compact and not short else HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	parent.add_child(row)
	var map:=MazeMap.new()
	map.name="NurikabeMazeMap";map.model=st.duplicate(true)
	var map_size:=126 if short else (204 if compact else 230)
	map.custom_minimum_size=Vector2(map_size,map_size)
	map.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	map.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(map)
	var controls:=VBoxContainer.new()
	controls.name="NurikabeControls";controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",3 if short else 6)
	row.add_child(controls)
	_label(controls,"Mapped: %d/25 • Walls: %d • Row %d, Col %d" % [st.visited.size(),st.walls.size(),pos/WIDTH+1,pos%WIDTH+1],13 if short else 16,Color("e8e1cf"))
	var arrows:=GridContainer.new();arrows.columns=2;arrows.name="NurikabeDirections"
	arrows.add_theme_constant_override("h_separation",5)
	arrows.add_theme_constant_override("v_separation",3 if short else 5)
	controls.add_child(arrows)
	for direction in ["north","east","west","south"]:
		_direction(arrows,direction,pos,dispatch,short)
	var hint:=Button.new();hint.name="NurikabeHint";hint.text="Ask Vyrden for a hint"
	hint.custom_minimum_size=Vector2(0,29 if short else 42)
	hint.add_theme_font_size_override("font_size",14 if short else 17)
	controls.add_child(hint);hint.pressed.connect(dispatch.bind("hint"))
	_label(controls,_feedback(st,short),13 if short else 16,Color("f3d8a5")).name="NurikabeFeedback"
	if not short:
		_label(controls,"Teal = trio • Blue = explored • Pink = invisible wall • Gold = exit",13,Color("b7cddd"))
