extends Control
const Audio:=preload("res://scripts/core/combat_audio.gd")
signal plot_selected(slot:String)
signal garden_action(slot:String,day:int,kind:String,item:String)
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const G:=preload("res://scripts/core/ingredient_garden.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Gold:=Color("#f4d49a")
const Cream:=Color("#f6ecd3")
var state:Dictionary={}
var mode:="overview"
var slot:=""
var seed:=""
var action:=""
var pressed:=-1
var pulse:=0.0
var last_action:=""
var icons:Dictionary={}
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP;clip_contents=true;resized.connect(queue_redraw)
func setup(data:Dictionary,which:String,plot_id:String="",seed_id:String="",tool:String="")->void:
	state=data.duplicate(true);mode=which;slot=plot_id;seed=seed_id;action=tool;queue_redraw()
func _box(r:Rect2,c:Color,edge:=Color.TRANSPARENT,width:int=0,radius:int=10)->void:
	var b:=StyleBoxFlat.new();b.bg_color=c;b.border_color=edge;b.set_border_width_all(width);b.set_corner_radius_all(radius);draw_style_box(b,r)
func _label(t:String,p:Vector2,sz:int=15,color:Color=Cream)->void:
	var font:=ThemeDB.fallback_font
	var width:=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if p.y>32:_box(Rect2(p-Vector2(width*.5+4,sz+2),Vector2(width+8,sz+6)),Color(.12,.10,.075,.78),Color.TRANSPARENT,0,4)
	draw_string(font,p-Vector2(width*.5,0),t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,color)
func _icon(id:String)->Texture2D:
	if not icons.has(id):
		icons[id]=MiniArt.ingredient(id)
	return icons[id]
func _crop(id:String,p:Vector2,s:float)->void:
	var tex:=_icon(id)
	if tex!=null:draw_texture_rect(tex,Rect2(p-Vector2.ONE*s*.5,Vector2.ONE*s),false)
func field_rect()->Rect2:return Rect2(Vector2(12,34),Vector2(maxf(1,size.x-24),maxf(1,size.y-46)))
func plot_rect(index:int)->Rect2:
	var r:=field_rect()
	var extent:=(r.size-Vector2(10,10))*.5
	return Rect2(r.position+Vector2(index%2,index/2)*(extent+Vector2(10,10)),extent)
func _soil(r:Rect2,watered:bool)->void:
	_box(r,Color("#765237"),Color("#ba9264"),2,12)
	var inset:=r.grow(-4);_box(inset,Color("#4c392a") if watered else Color("#886443"),Color("#c29764"),1,8)
	if not MiniArt.surface(self,inset,"garden_bed.webp",Color(.64,.65,.61) if watered else Color.WHITE):
		for i in range(6):
			var y:=inset.position.y+inset.size.y*(i+.5)/6
			draw_line(Vector2(inset.position.x+5,y),Vector2(inset.end.x-5,y),Color(0.20,.12,.07,.26),2,true)
func _plant(r:Rect2,p:Dictionary,tree:bool)->void:
	if p.is_empty():return
	var id:=str(p.id);var good:=G.ripe(p);var g:=float(p.growth)/maxi(1,G.goal(p))
	var diameter:=minf(r.size.x,r.size.y)
	var base:=r.position+r.size*Vector2(.5,.79)
	var plant_size:=diameter*(.28+.38*g)
	if p.get("mature",false):plant_size=diameter*.66
	var kind:="seedling" if g<.18 and not p.get("mature",false) else ("palm" if id in ["coconut","papaya","plantain"] else "tree" if tree else "pineapple" if id=="pineapple" else "herbs" if id in ["ginger","lemongrass","turmeric"] else "leafy")
	var texture:=MiniArt.texture("plant_"+kind+".png")
	if texture!=null:
		var extent:=texture.get_size()*minf(plant_size/texture.get_width(),plant_size/texture.get_height())
		var center:=base-Vector2(0,extent.y*.5)
		draw_set_transform(base,0,Vector2(1,.26))
		draw_circle(Vector2.ZERO,extent.x*.38,Color(0,0,0,.23))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(texture,Rect2(center-extent*.5,extent),false)
	else:
		if tree:
			var top:=base-Vector2(0,plant_size*.67)
			var trunk_width:=maxf(3,plant_size*.09)
			draw_colored_polygon(PackedVector2Array([base-Vector2(trunk_width,0),base+Vector2(trunk_width,0),top+Vector2(trunk_width*.42,0),top-Vector2(trunk_width*.42,0)]),Color("#896040"))
			draw_line(base-Vector2(trunk_width*.35,0),top-Vector2(trunk_width*.2,0),Color("#bd9367"),maxf(1,trunk_width*.28),true)
			if id in ["coconut","papaya"]:
				for i in range(7):
					var angle:=float(i)*TAU/7
					var dir:=Vector2(cos(angle),sin(angle)*.55)
					var tip:=top+dir*plant_size*.64+Vector2(0,plant_size*.10)
					var mid:=top.lerp(tip,.55)-Vector2(0,plant_size*.12)
					var cross:=Vector2(-dir.y,dir.x).normalized()*plant_size*.12
					draw_colored_polygon(PackedVector2Array([top,mid-cross,tip,mid+cross]),[Color("#527c42"),Color("#739e4d"),Color("#93ba62")][i%3])
					draw_line(top,mid,Color("#b3d184"),1,true);draw_line(mid,tip,Color("#b3d184"),1,true)
			else:
				for i in range(5):
					var branch:=top+Vector2(cos(i*TAU/5),sin(i*TAU/5)*.75)*plant_size*.29
					draw_line(base-Vector2(0,plant_size*.37),branch,Color("#93704e"),maxf(2,trunk_width*.47),true)
				for i in 15:
					var angle:=float(i)*TAU/15
					var distance:=plant_size*(.12+.24*float(i%4)/3.0)
					var q:=top+Vector2(cos(angle),sin(angle)*.82)*distance
					var leaf_size:=plant_size*(.17+.07*float(i%3)/2.0)
					draw_set_transform(q,angle,Vector2(1,.76))
					draw_circle(Vector2.ZERO,leaf_size,[Color("#426d39"),Color("#547f44"),Color("#70984d"),Color("#8bb263")][i%4])
					draw_set_transform(Vector2.ZERO)
					draw_arc(q,leaf_size*.78,PI*.9,PI*1.55,14,Color(.72,.84,.46,.30),1,true)
		else:
			for i in 3:
				var q:=base+Vector2((i-1)*plant_size*.42,0)
				draw_line(q,q-Vector2(0,plant_size*.54),Color("#9cba70"),maxf(2,plant_size*.055),true)
				for side in [-1,1]:
					var leaf_center:=q+Vector2(side*plant_size*.14,-plant_size*.38)
					draw_colored_polygon(PackedVector2Array([q-Vector2(0,plant_size*.32),leaf_center+Vector2(side*plant_size*.13,-plant_size*.09),leaf_center+Vector2(0,plant_size*.09)]),Color("#82a65f"))
	if good:
		for i in (3 if tree else 2):
			var q:=base+Vector2((i-(1 if tree else .5))*plant_size*.32,-plant_size*(.60+(.10 if i==1 else 0)) if tree else -plant_size*.20)
			_crop(id,q,plant_size*(.29 if tree else .49))
func _draw()->void:
	_box(Rect2(Vector2.ZERO,size),Color("#252a27"),Color("#c4a369"),2,10)
	if state.is_empty():return
	var field:=field_rect();var now:=Home.day(state)
	_label("Ingredient garden · Dawn "+str(now+1) if mode!="pantry" else "Harvest basket",Vector2(size.x*.5,23),16,Gold)
	if mode=="overview":
		var keys:=["bed_1","bed_2","tree_1","tree_2"]
		for i in 4:
			var key:String=keys[i];var r:=plot_rect(i);var p:=G.plot(state,key);var available:=G.slots(state).has(key)
			_soil(r,int(p.get("water_day",-1))==now)
			if not available:
				_box(r,Color(.10,.12,.10,.65),Gold,1,10)
				_label("Locked · home upgrade",r.get_center(),clampi(int(r.size.x/12),10,14),Gold)
			else:
				_plant(r,p,key.begins_with("tree"))
				_label(str(G.slot_name(key)),r.position+Vector2(r.size.x*.5,22),clampi(int(r.size.x/12),10,15),Gold)
				var caption:="Empty" if p.is_empty() else str(G.CROPS[p.id].name)+" · "+("Ripe" if G.ripe(p) else str(int(p.growth))+"/"+str(G.goal(p)))
				_label(caption,r.end-Vector2(r.size.x*.5,8),clampi(int(r.size.x/12),10,15),Cream)
	elif mode=="pantry":
		MiniArt.surface(self,field,"kitchen_table.webp",Color(.6,.58,.53))
		var ids:Array=G.CROPS.keys().filter(func(k):return G.count(state,k)>0)
		if ids.is_empty():_label("Nothing harvested yet",field.get_center(),16,Gold)
		else:
			var columns:=4 if field.size.x>300 else 3
			var rows:=ceili(float(ids.size())/columns)
			var ext:=field.size/Vector2(columns,rows)
			for i in ids.size():
				var p:=field.position+Vector2(i%columns+.5,i/columns+.5)*ext
				_crop(ids[i],p-Vector2(0,5),minf(ext.x*.55,ext.y*.60))
				_label(str(G.CROPS[ids[i]].name)+" ×"+str(G.count(state,ids[i])),p+Vector2(0,ext.y*.36),clampi(int(ext.x/8),9,14))
	else:
		var p:=G.plot(state,slot);var r:=field.grow(-4)
		_soil(r,int(p.get("water_day",-1))==now)
		_plant(r,p,slot.begins_with("tree"))
		if p.is_empty() and not seed.is_empty():
			_crop(seed,r.get_center()-Vector2(0,r.size.y*.09),minf(r.size.x,r.size.y)*.28)
		var words:="Tap soil to plant" if action=="plant" else "Swipe or tap to water" if action=="water" else "Tap to fertilize" if action=="fertilize" else "Tap ripe crop to harvest" if action=="harvest" else "Choose a tool or seed"
		_label(words,r.position+Vector2(r.size.x*.5,24),16,Gold)
		if not p.is_empty():
			_label(str(G.CROPS[p.id].name)+" · "+str(int(p.growth))+"/"+str(G.goal(p)),r.end-Vector2(r.size.x*.5,12),16,Gold)
		if pulse>0:
			for i in 9:
				var q:=r.get_center()+Vector2(cos(i*TAU/9),sin(i*TAU/9))*minf(r.size.x,r.size.y)*.22*(1-pulse)
				draw_circle(q,3+pulse*5,Color(Color("#94d8fe") if last_action=="water" else Gold,pulse))
func feedback(kind:String)->void:
	last_action=kind;pulse=1.0;queue_redraw()
	# feedback() is called only after the actual garden action saves.
	var cue := str({"water":"water_splash","plant":"soil","fertilize":"soil","harvest":"garden_harvest"}.get(kind,""))
	if not cue.is_empty(): Audio.play_named(self,cue,"",1.0,-7.0)
func _process(delta:float)->void:
	if pulse>0:pulse=maxf(0,pulse-delta*2);queue_redraw()
func _activate(p:Vector2)->void:
	if not field_rect().has_point(p):return
	if mode=="overview":
		for i in 4:
			var key:String=["bed_1","bed_2","tree_1","tree_2"][i]
			if plot_rect(i).has_point(p) and G.slots(state).has(key):plot_selected.emit(key);return
	elif mode=="plot" and not action.is_empty():garden_action.emit(slot,Home.day(state),action,seed)
func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		if event.pressed and pressed==-1:pressed=event.index
		elif not event.pressed and pressed==event.index:pressed=-1;_activate(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and pressed==-1:pressed=-2
		elif not event.pressed and pressed==-2:pressed=-1;_activate(event.position)
		accept_event()
