extends RefCounted
## Game-exclusive Welsh lake-monster investigation. Controls edit only the caller's
## transaction snapshot. A bad sluice arrangement is reversible, never a fail state.
const ID:="afanc"
const TITLE:="Dam Trouble"
const LEVEL:=7
const REQUIRED_TREMORS:=5
const LOCATION:="folklore_afanc"
const CREATURE:="Afanc"
const REWARD_ID:="afanc_riverstone"
const REWARD_NAME:="Floodkeeper's Riverstone"
const LORE:="Welsh folklore tells of the Afanc, a lake monster associated with dangerous waters. Its appearance varies between accounts: some compare it to a beaver or crocodile, while others describe a more monstrous creature. The enormous beaver we encountered is this tremor's particular manifestation."
const INTRO:=[
	{"speaker":"Narrator","text":"A whole street has become a shallow river. Residents are safely on higher ground, but the flood has not receded. The sound of something chewing echoes from the canal."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Please don't tell me there's a giant beaver down there."},
	{"speaker":"Vyrden","portrait":"vyrden_thoughtful","text":"The Welsh tell stories of the Afanc, a creature of lakes and troubled waters. Its appearance varies. This one resembles a rather sizeable beaver."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"OH MY GOSH! LOOK AT ITS LITTLE EARS!"},
	{"speaker":"Clover","portrait":"clover_dragon_angry","text":"Its 'little ears' are the size of your head."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"It has blocked the canal's normal path. There is a deeper lake next to the flood channel. We might encourage it to move, if we can redirect the water."},
	{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"Let's get the water out of the neighborhood before anyone's house gets ruined."}
]
const ENDING:=[
	{"speaker":"Narrator","text":"The lake finally carries the excess water. Branches float away from the street, and the Afanc's dam no longer threatens the houses."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Everyone's safe! And it really IS cute."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"That's a natural disaster with teeth."},
	{"speaker":"Vyrden","portrait":"vyrden_amused","text":"A creature may be both formidable and quite endearing, Clover."},
	{"speaker":"Narrator","text":"A grateful resident offers a polished riverstone recovered when the water receded. The stone still shimmers with the current's magic."}
]
const CLUES:=[
	{"title":"Inspect the upstream gauge","text":"Vyrden: Full inlet releases 6 units of water; reduced releases 3. Keep enough flow to draw the Afanc away."},
	{"title":"Follow the flooded street","text":"Clover: The town sluice is leaking 2 units into the street when open. Shut it before you send any more water down here."},
	{"title":"Examine the lake spillway","text":"Calysta: The open spillway can carry 4 units into the lake, but shut it only carries 1! Three units of fresh water should lure our new friend."}
]

static func initial()->Dictionary:
	return {"clues":[],"inlet_full":true,"town_open":true,"lake_open":false,"route":""}

static func flow(st:Dictionary)->Dictionary:
	var incoming:=6 if bool(st.get("inlet_full",true)) else 3
	var town:=mini(2,incoming) if bool(st.get("town_open",true)) else 0
	var capacity:=4 if bool(st.get("lake_open",false)) else 1
	var lake:=mini(incoming-town,capacity)
	var overflow:=incoming-town-lake
	return {"incoming":incoming,"town":town,"lake":lake,"overflow":overflow,"street":town+overflow,"solved":town+overflow==0 and lake>=3}

static func valid(st:Dictionary)->bool:
	if not st.get("clues") is Array or st.clues.size()>CLUES.size():return false
	var unique:Array=[]
	for i in st.clues:
		if not (i is int or i is float) or not is_finite(float(i)) or i!=floor(i) or i<0 or i>=CLUES.size() or int(i) in unique:return false
		unique.append(int(i))
	for key in ["inlet_full","town_open","lake_open"]:
		if not st.get(key) is bool:return false
	if not st.get("route") is String or st.route not in ["","peace","fight"]:return false
	if st.route!="" and st.clues.size()!=CLUES.size():return false
	if st.route=="peace" and not bool(flow(st).solved):return false
	if st.clues.size()!=CLUES.size() and (not st.inlet_full or not st.town_open or st.lake_open):return false
	return true

static func _has_clue(st:Dictionary,index:int)->bool:
	for saved in st.clues:
		if int(saved)==index:return true
	return false

static func apply(st:Dictionary,action:String)->bool:
	if not valid(st) or st.route!="":return false
	if action.begins_with("clue:"):
		var raw:=action.substr(5)
		if not raw.is_valid_int():return false
		var index:=int(raw)
		if index<0 or index>=CLUES.size() or raw!=str(index) or _has_clue(st,index):return false
		st.clues.append(index)
		return true
	if st.clues.size()!=CLUES.size():return false
	match action:
		"inlet":st.inlet_full=not st.inlet_full
		"town":st.town_open=not st.town_open
		"lake":st.lake_open=not st.lake_open
		"reset":
			var fresh:=initial()
			if st.inlet_full and st.town_open and not st.lake_open:return false
			for key in ["inlet_full","town_open","lake_open"]:st[key]=fresh[key]
		"peace":
			if not bool(flow(st).solved):return false
			st.route="peace"
		"fight":
			st.route="fight"
		_:return false
	return true

static func _label(parent:Node,words:String,sz:int,color:Color=Color("#e9e8e8"))->Label:
	var node:=Label.new()
	node.text=words
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.add_theme_font_size_override("font_size",sz)
	node.add_theme_color_override("font_color",color)
	parent.add_child(node)
	return node

static func _button(parent:Node,key:String,caption:String,dispatch:Callable,action:String,sz:int,short:bool)->Button:
	var node:=Button.new()
	node.name="BladesAfanc"+key
	node.text=caption
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	node.custom_minimum_size.y=31 if short else 42
	node.add_theme_font_size_override("font_size",sz)
	node.pressed.connect(func():dispatch.call(action))
	parent.add_child(node)
	return node

static func build(parent:VBoxContainer,st:Dictionary,dispatch:Callable,compact:bool,short:bool)->void:
	if not valid(st) or st.route!="":return
	var sz:=13 if short else (15 if compact else 17)
	if st.clues.size()<CLUES.size():
		_label(parent,"Investigate the canal • %d/3 clues" % st.clues.size(),sz+1,Color("#e4dba0"))
		for i in CLUES.size():
			var seen:bool=_has_clue(st,i)
			var btn:=_button(parent,"Clue_"+str(i),("✓ " if seen else "")+str(CLUES[i].title),dispatch,"clue:"+str(i),sz,short)
			btn.disabled=seen
			if seen:_label(parent,str(CLUES[i].text),sz-1,Color("#b6dce2"))
		return
	var f:=flow(st)
	_label(parent,"Redirect the water • Street: 0   Lake: at least 3",sz+1,Color("#e4dba0"))
	# A simple hydraulic model with visible quantities. Every toggle updates flow,
	# including excess which spills back into the street.
	var status:=_label(parent,"INLET %d   →   STREET %d   /   LAKE %d\nSpillover: %d   •   Lake capacity: %d" % [f.incoming,f.street,f.lake,f.overflow,4 if st.lake_open else 1],sz,Color("#8cdbba") if f.solved else Color("#c8e1ef"))
	status.name="BladesAfancFlow"
	var grid:=GridContainer.new()
	grid.columns=1 if parent.get_viewport_rect().size.x<520 else 3
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	var inlet:=_button(grid,"Inlet","Inlet: "+("Full (6)" if st.inlet_full else "Reduced (3)"),dispatch,"inlet",sz,short)
	inlet.tooltip_text="Adjust the upstream flow between six and three units."
	var town:=_button(grid,"Town","Town: "+("Open (2)" if st.town_open else "Closed (0)"),dispatch,"town",sz,short)
	town.tooltip_text="Shut the sluice to prevent water reaching the homes."
	var lake:=_button(grid,"Lake","Lake: "+("Open (4)" if st.lake_open else "Shut (1)"),dispatch,"lake",sz,short)
	lake.tooltip_text="Open the deeper lake's spillway to carry more water."
	var choices:=HBoxContainer.new()
	parent.add_child(choices)
	if bool(f.solved):
		_label(parent,"Calysta: A quiet lake and floating branches! Come on, little guy!",sz-1,Color("#8cdbba"))
		_button(choices,"Peace","Lure it peacefully",dispatch,"peace",sz,short)
	else:
		_label(parent,"Vyrden: Any excess over the spillway’s capacity floods the street. Keep the lake flowing steadily.",sz-1,Color("#b6dce2"))
		_button(choices,"Reset","Reset sluices",dispatch,"reset",sz,short)
	_button(choices,"Fight","Confront the Afanc",dispatch,"fight",sz,short)
