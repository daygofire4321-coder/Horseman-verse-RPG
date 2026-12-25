extends RefCounted
## The Last Dance. Caller owns transactional persistence; this module mutates only
## the case's puzzle state. Each step is saved, while the clock itself is local UI.
const ID:="baobhan_sith"
const TITLE:="The Last Dance"
const LEVEL:=6
const REQUIRED_TREMORS:=4
const LOCATION:="folklore_baobhan_sith"
const CREATURE:="Baobhan Sith"
const REWARD_ID:="silver_dance_brooch"
const REWARD_NAME:="Silver Dance Brooch"
const LORE:="Highland tales describe the baobhan sith as women in green who lure unsuspecting travelers to dance, then drain their blood. Some stories say deer hooves hide beneath their long dresses. Here, a tremor has twisted a nightclub's rhythm into a compulsion."
const INTRO:=[
	{"speaker":"Narrator","text":"The nightclub closed hours ago, yet its lights still pulse. Inside, exhausted patrons keep dancing to a rhythm no speaker is playing."},
	{"speaker":"Calysta","portrait":"calysta_jacket_concerned","text":"They're trying to leave! Look at their feet. They keep dragging them back onto the floor."},
	{"speaker":"Vyrden","portrait":"vyrden_thoughtful","text":"A baobhan sith, from the legends of the Scottish Highlands. Tales describe a woman in green who draws travelers into a dance and feeds upon their blood. Note the hoof beneath her hem."},
	{"speaker":"Clover","portrait":"clover_dragon_tired","text":"Great. Even the nightclub has a bloodsucking dress code."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"The spell repeats in eight beats. Interrupt its cadence and the dancers may regain control. Observe the timing, not the lights."},
	{"speaker":"Calysta","portrait":"calysta_jacket_determined","text":"Then let's give them a chance to catch their breath. Clover, follow my lead!"},
	{"speaker":"Clover","portrait":"clover_dragon_angry","text":"I swear to God, if either of you takes a picture..."}
]
const ENDING:=[
	{"speaker":"Narrator","text":"The final unnatural pulse fades. The liberated patrons sit down, laughing shakily as the club's ordinary lights return."},
	{"speaker":"Calysta","portrait":"calysta_jacket_confident","text":"Everyone's okay! And nobody has to dance another step."},
	{"speaker":"Vyrden","portrait":"vyrden_serene","text":"The last remnant of the enchantment rests in this silver brooch. It is quite harmless now. A fitting reminder of our work."},
	{"speaker":"Clover","portrait":"clover_dragon_neutral","text":"Nobody. Not one word."},
	{"speaker":"Calysta","portrait":"calysta_jacket_teasing","text":"I think you had pretty good rhythm!"},
	{"speaker":"Clover","portrait":"clover_dragon_angry","text":"I SAID NOT ONE WORD."}
]
const TOTAL:=8
const TARGET:=6
const PATTERN:=[0,2,1,3,2,0,3,1]
const SYMBOLS:=["←","↑","↓","→"]
const MODES:=["standard","slow","untimed"]
static func initial()->Dictionary:
	return {"mode":"","beat":0,"hits":0,"last":"","route":""}

static func _whole(value:Variant,lo:int,hi:int)->bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=lo and value<=hi

static func valid(st:Dictionary)->bool:
	if not st.get("mode") is String or str(st.mode) not in ["","standard","slow","untimed"]:return false
	if not _whole(st.get("beat"),0,TOTAL) or not _whole(st.get("hits"),0,int(st.beat)):return false
	if not st.get("last") is String or str(st.last) not in ["","hit","miss"]:return false
	if not st.get("route") is String or str(st.route) not in ["","peace","fight"]:return false
	if st.mode=="" and (int(st.beat)!=0 or int(st.hits)!=0 or st.last!=""):return false
	if int(st.beat)==0 and st.last!="":return false
	if int(st.beat)>0 and st.last=="":return false
	if st.last=="hit" and int(st.hits)<1:return false
	if st.last=="miss" and int(st.hits)==int(st.beat):return false
	if st.route!="" and (st.mode=="" or int(st.beat)!=TOTAL or int(st.hits)<TARGET):return false
	return true

static func apply(st:Dictionary,action:String)->bool:
	if not valid(st) or st.route!="":return false
	if action=="retry":
		if st.mode=="":return false
		st.assign(initial());return true
	if action.begins_with("start:"):
		var mode:=action.substr(6)
		if st.mode!="" or mode not in MODES:return false
		st.mode=mode;return true
	if action.begins_with("beat:"):
		if st.mode=="" or int(st.beat)>=TOTAL:return false
		var parts:=action.split(":")
		if parts.size()!=3 or not parts[1].is_valid_int() or int(parts[1])!=int(st.beat) or parts[2] not in ["hit","miss"]:return false
		st.beat=int(st.beat)+1
		if parts[2]=="hit":st.hits=int(st.hits)+1
		st.last=parts[2]
		return true
	if action in ["peace","fight"] and int(st.beat)==TOTAL and int(st.hits)>=TARGET:
		st.route=action;return true
	return false

static func _label(parent:Container,value:String,size:int,color:=Color("#f3edf4"))->Label:
	var l:=Label.new();l.text=value;l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l);return l

static func _button(parent:Container,key:String,caption:String,callback:Callable,short:bool)->Button:
	var b:=Button.new();b.name=key;b.text=caption;b.custom_minimum_size.y=34 if short else 43
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.add_theme_font_size_override("font_size",15 if short else 18)
	parent.add_child(b);b.pressed.connect(callback);return b

static func build(parent:VBoxContainer,st:Dictionary,dispatch:Callable,compact:bool,short:bool)->void:
	if not valid(st):return
	var size:=13 if short else (15 if compact else 18)
	if st.mode=="":
		_label(parent,"Break the spell: match at least 6 of 8 dance beats.",size)
		_label(parent,"Tap the indicated direction when NOW appears. Slow and untimed modes yield the same reward.",size,Color("#bdc4df"))
		var row:=HBoxContainer.new();parent.add_child(row)
		_button(row,"DanceStartStandard","Normal",dispatch.bind("start:standard"),short)
		_button(row,"DanceStartSlow","Slow",dispatch.bind("start:slow"),short)
		_button(row,"DanceStartUntimed","Untimed",dispatch.bind("start:untimed"),short)
		return
	var beat:=int(st.beat);var hits:=int(st.hits)
	if beat==TOTAL:
		_label(parent,"Dance complete • %d/%d matched" % [hits,TOTAL],size+2,Color("#f4c76c"))
		if hits<TARGET:
			_label(parent,"Calysta: We almost broke the spell! Let's try that again.",size)
			_button(parent,"DanceRetry","Try again • No penalty",dispatch.bind("retry"),short)
		else:
			_label(parent,"The dancers stumble free. The enchantress is exposed and the exit is clear.",size)
			_button(parent,"DancePeace","Escort everyone out peacefully",dispatch.bind("peace"),short)
			_button(parent,"DanceFight","Challenge the fairy (optional boss)",dispatch.bind("fight"),short)
		return
	var last:="Ready" if st.last=="" else ("Nice!" if st.last=="hit" else "Missed — keep going!")
	_label(parent,"Beat %d/%d • %d matched • %s" % [beat+1,TOTAL,hits,last],size,Color("#f4c76c"))
	var cue_index:int=PATTERN[beat]
	var cue:=_label(parent,"Follow: "+SYMBOLS[cue_index],size+5)
	cue.name="DanceCue"
	var timing:=_label(parent,"Choose the matching arrow." if st.mode=="untimed" else "WAIT • Watch the beat",size)
	timing.name="DanceTiming"
	var start_ms:=Time.get_ticks_msec()
	var slow:bool=st.mode=="slow"
	var untimed:bool=st.mode=="untimed"
	var open_ms:=1050 if slow else 650
	var close_ms:=2200 if slow else 1250
	var end_ms:=2850 if slow else 1750
	var consumed:=[false]
	var progress:ProgressBar
	if not untimed:
		progress=ProgressBar.new();progress.name="DanceBeatTrack"
		progress.max_value=end_ms;progress.show_percentage=false
		progress.custom_minimum_size.y=12 if short else 18;parent.add_child(progress)
	var row:=HBoxContainer.new();parent.add_child(row)
	for i in SYMBOLS.size():
		var tap:=func():
			if consumed[0]:return
			consumed[0]=true
			var elapsed:=Time.get_ticks_msec()-start_ms
			var match_timing:=untimed or (elapsed>=open_ms and elapsed<=close_ms)
			dispatch.call("beat:%d:%s" % [beat,"hit" if i==cue_index and match_timing else "miss"])
		var b:=_button(row,"DanceArrow"+str(i),str(SYMBOLS[i]),tap,short)
		b.add_theme_font_size_override("font_size",20 if short else 26)
	if not untimed:
		var timer:=Timer.new();timer.name="DanceBeatTimer";timer.wait_time=.025
		parent.add_child(timer)
		timer.timeout.connect(func():
			if consumed[0]:return
			var elapsed:=Time.get_ticks_msec()-start_ms
			progress.value=mini(elapsed,end_ms)
			if elapsed>=end_ms:
				consumed[0]=true;timer.stop();dispatch.call("beat:%d:miss" % beat)
			elif elapsed>=open_ms and elapsed<=close_ms:
				timing.text="NOW • "+SYMBOLS[cue_index]
				timing.add_theme_color_override("font_color",Color("#92e6af"))
			elif elapsed>close_ms:
				timing.text="LATE • Next beat soon"
				timing.add_theme_color_override("font_color",Color("#ecb2ad"))
		)
		timer.start()
	_button(parent,"DanceReset","Restart / timing options",dispatch.bind("retry"),short)
