extends Control
## Responsive, direct pointer surface. Tap/click or move a held finger/mouse
## across the highlighted points. No timers, and no physics input dependence.
signal spot_hit(token:int,step:int,index:int)
signal slot_hit(slot:String)
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const Work:=preload("res://scripts/core/carpentry.gd")
const ROOT:="res://assets/love_beyond/carpentry/"
const GOLD:=Color("#ffe09f")
const CREAM:=Color("#fff2d9")
var job:Dictionary={}
var decor:Dictionary={}
var selecting:=""
var show_otter:=false
var sculptures:Dictionary={}
const FigurineArt:=preload("res://scripts/core/figurine_art.gd")
var decorating:=false
var _held:=false
var _touch_index:=-1
var _last_point:=Vector2.ZERO
static var _last_touch:= -1000
var _texture_cache:Dictionary={}
var _chips:Array=[]
var _feedback_clock:=0.0
const Audio:=preload("res://scripts/core/combat_audio.gd")

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	resized.connect(queue_redraw)
	set_process(false)

func work(state:Dictionary)->void:
	decorating=false
	job=state.duplicate(true)
	queue_redraw()

func room(state:Dictionary,id:String,otter:bool,figures:Dictionary={})->void:
	decorating=true
	decor=state.duplicate(true)
	selecting=id
	show_otter=otter
	sculptures=figures.duplicate(true)
	queue_redraw()

func _tex(name:String)->Texture2D:
	if not _texture_cache.has(name):
		var path:=ROOT+name
		_texture_cache[name]=load(path) if ResourceLoader.exists(path,"Texture2D") else null
	return _texture_cache[name] as Texture2D

func art_rect()->Rect2:
	var w:=minf(size.x,size.y*16.0/9.0)
	var h:=w*9.0/16.0
	return Rect2((size-Vector2(w,h))*0.5,Vector2(w,h))

func work_rect()->Rect2:
	return Rect2(Vector2(12,34),Vector2(maxf(1,size.x-24),maxf(1,size.y-52)))

func _workpiece_rect(texture:Texture2D)->Rect2:
	var b:=work_rect()
	var back:=Rect2(b.position+Vector2(3,3),b.size-Vector2(6,6))
	if texture==null:return back
	var factor:=minf(back.size.x/texture.get_width(),back.size.y/texture.get_height())
	var shape:=texture.get_size()*factor
	return Rect2(back.get_center()-shape*.5,shape)

func _surface_points(id:String,step:int)->Array:
	# Mark actual wooden surfaces of each prop, not the surrounding empty
	# canvas. Each row remains swipe-friendly on a small touchscreen.
	var six:Array=[
		Vector2(.22,.27),Vector2(.5,.27),Vector2(.78,.27),
		Vector2(.24,.66),Vector2(.50,.66),Vector2(.86,.66)]
	match id:
		"bookshelf":six=[Vector2(.18,.24),Vector2(.5,.24),Vector2(.82,.24),Vector2(.18,.71),Vector2(.50,.71),Vector2(.82,.71)]
		"chest":six=[Vector2(.21,.31),Vector2(.50,.31),Vector2(.79,.31),Vector2(.21,.68),Vector2(.50,.68),Vector2(.79,.68)]
		"bench":six=[Vector2(.18,.25),Vector2(.50,.25),Vector2(.82,.25),Vector2(.19,.65),Vector2(.50,.65),Vector2(.86,.65)]
		"stool":six=[Vector2(.25,.23),Vector2(.52,.23),Vector2(.79,.23),Vector2(.24,.65),Vector2(.52,.65),Vector2(.82,.65)]
		"display":six=[Vector2(.23,.16),Vector2(.50,.16),Vector2(.77,.16),Vector2(.36,.63),Vector2(.50,.63),Vector2(.66,.63)]
		"practice":six=[Vector2(.25,.36),Vector2(.5,.36),Vector2(.75,.36),Vector2(.20,.56),Vector2(.50,.56),Vector2(.80,.56)]
	if step==4:return [six[0],six[2],six[1],six[3],six[5]]
	return six

func hit_position(index:int)->Vector2:
	var b:=work_rect()
	var step:=int(job.get("step",0))
	var ps:=Work.points(step)
	if index<0 or index>=ps.size():return Vector2.ZERO
	if step>=3:
		var id:=str(job.get("id","practice"))
		var tex:=_tex(("planks" if id=="practice" else id)+".png")
		var actual:=_workpiece_rect(tex)
		var marks:=_surface_points(id,step)
		return actual.position+actual.size*marks[index]
	return b.position+b.size*ps[index]

func slot_position(id:String)->Vector2:
	var b:=art_rect()
	return b.position+b.size*Vector2(Work.ANCHORS[id])

func _label(text:String,at:Vector2,points:int=16,color:Color=CREAM)->void:
	draw_string(ThemeDB.fallback_font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)

func _center_text(text:String,at:Vector2,points:int=16,color:Color=CREAM)->void:
	var width:=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	_label(text,at-Vector2(width*0.5,0),points,color)

func _fit_texture(texture:Texture2D,rect:Rect2,modulate:=Color.WHITE)->Rect2:
	if texture==null:return Rect2()
	var scale_factor:=minf(rect.size.x/texture.get_width(),rect.size.y/texture.get_height())
	var shape:=texture.get_size()*scale_factor
	var r:=Rect2(rect.get_center()-shape*0.5,shape)
	draw_texture_rect(texture,r,false,modulate)
	return r

func feedback(index:int,step:int)->void:
	# A quiet cue and a tiny fleck burst on each accepted tool contact.
	if not is_inside_tree():return
	Audio.ensure_effects_bus()
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index(Audio.BUS)) and Time.get_ticks_msec()-_feedback_clock>45:
		_feedback_clock=Time.get_ticks_msec()
		var file:=str(["stone","grit","hammer","grit","smoke"][clampi(step,0,4)])
		var stream:=load("res://assets/love_beyond/combat_audio/"+file+".wav") as AudioStream
		if stream!=null:
			var p:=AudioStreamPlayer.new()
			p.stream=stream;p.bus=Audio.BUS;p.volume_db=-24.0
			p.pitch_scale=1.18 if step==0 else .94
			add_child(p);p.finished.connect(p.queue_free);p.play()
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):return
	var pos:=hit_position(index)
	for i in range(7):
		var angle:=float(i)*TAU/7.0
		_chips.append({"pos":pos,"vel":Vector2(cos(angle)*45.0,sin(angle)*38.0-22.0),"life":.34})
	set_process(true)

func _process(delta:float)->void:
	for chip:Dictionary in _chips:
		chip.life=float(chip.life)-delta
		chip.pos=Vector2(chip.pos)+Vector2(chip.vel)*delta
		chip.vel=Vector2(chip.vel)+Vector2(0,65)*delta
	_chips=_chips.filter(func(chip):return float(chip.life)>0)
	queue_redraw()
	if _chips.is_empty():set_process(false)

func _draw()->void:
	draw_style_box(_box(),Rect2(Vector2.ZERO,size))
	if decorating:
		_draw_room()
	else:
		_draw_work()
	for chip:Dictionary in _chips:
		var c:=Color("#edbe78");c.a=clampf(float(chip.life)/.34,0,1)
		draw_circle(chip.pos,2.5,c)

func _box()->StyleBoxFlat:
	var b:=StyleBoxFlat.new()
	b.bg_color=Color("#242338");b.border_color=Color("#ad8a55")
	b.set_corner_radius_all(10);b.set_border_width_all(2)
	return b

func _radius()->float:
	return clampf(minf(size.x,size.y)*0.075,14,28)

func _draw_work()->void:
	if job.is_empty():return
	var step:=clampi(int(job.get("step",0)),0,4)
	var hits:Array=job.get("hits",[])
	var b:=work_rect()
	var progress:="%s · %d/%d" % [Work.STEP_NAMES[step],hits.size(),Work.points(step).size()]
	_center_text(progress,Vector2(size.x/2,23),clampi(int(size.x/27),14,20),GOLD)
	var back:=Rect2(b.position+Vector2(3,3),b.size-Vector2(6,6))
	draw_rect(back,Color("#543719"))
	MiniArt.surface(self,back,"workbench.webp",Color(.85,.80,.73))
	var id:=str(job.get("id","practice"))
	if step<=1:
		# Wide warm wooden workpiece; the actual saw and ruler illustration
		# sits behind the tactile marks rather than using an invisible hitbox.
		for i in range(6):
			var y:=back.position.y+back.size.y*(i+1)/7.0
			draw_line(Vector2(back.position.x+6,y),Vector2(back.end.x-6,y+sin(i)*3),Color("#b27c44"),2,true)
		_fit_texture(_tex("planks.png"),Rect2(back.position,back.size),Color(1,1,1,.94))
	elif step==2:
		_fit_texture(_tex("frame.png"),back,Color(1,1,1,.98))
	else:
		_fit_texture(_tex(("planks" if id=="practice" else id)+".png"),back,Color("#bc8b60") if step==4 and job.get("finish")=="oil" else Color.WHITE)
	var ps:=Work.points(step)
	if step==1:
		draw_dashed_line(hit_position(0),hit_position(ps.size()-1),GOLD,3,8,true)
	elif step==0:
		var y:=hit_position(0).y+_radius()+9
		draw_line(Vector2(b.position.x+4,y),Vector2(b.end.x-4,y),GOLD,2)
		for i in range(11):
			var x:=b.position.x+4+(b.size.x-8)*i/10.0
			draw_line(Vector2(x,y),Vector2(x,y-7 if i%2==0 else y-4),GOLD,1.5)
	for i in range(ps.size()):
		var pos:=hit_position(i);var done:=hits.has(i);var radius:=_radius()
		draw_circle(pos,radius,Color(0.13,.45,.26,.80) if done else Color(.12,.09,.08,.84))
		draw_arc(pos,radius,0,TAU,32,Color("#b9f6c0") if done else GOLD,2.5,true)
		if not done:draw_arc(pos,radius+3,0,TAU,32,Color(GOLD,.26),1,true)
		_center_text("✓" if done else str(i+1),pos+Vector2(0,5),17)
	if step==4 and not Work.FINISHES.has(job.get("finish","")):
		draw_rect(back,Color(0.08,0.06,0.05,.7))
		_center_text("Choose oil or wax",back.get_center()+Vector2(0,5),17,GOLD)

func _draw_room()->void:
	var back:=art_rect()
	var bg:=_tex("cave.webp")
	if bg!=null:draw_texture_rect(bg,back,false)
	var owned:Dictionary=decor.get("owned",{})
	var placed:Dictionary=decor.get("placed",{})
	# Back wall first; foreground center last. Four nonoverlapping display zones.
	for slot in ["back","left","right","center"]:
		var id:=str(placed.get(slot,""))
		if id.is_empty() or not owned.has(id):continue
		var tex:=_tex(id+".png")
		if tex==null:continue
		var foot:=slot_position(slot)
		var max_w:=back.size.x*(.22 if slot!="center" else .27)
		var max_h:=back.size.y*(.36 if id=="bookshelf" else .28)
		if id=="stool":max_h*=.75
		if id=="display":max_h*=.85
		var scale_factor:=minf(max_w/tex.get_width(),max_h/tex.get_height())
		var shape:=tex.get_size()*scale_factor
		var box:=Rect2(foot-Vector2(shape.x*.5,shape.y),shape)
		draw_set_transform(foot,0,Vector2(1,.26))
		draw_circle(Vector2.ZERO,shape.x*.42,Color(0,0,0,.22))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(tex,box,false,Color("#bd9670") if owned[id]=="oil" else Color.WHITE)
		if id=="bookshelf":
			# Two miniatures per shelf, three levels. Existing saves' old
			# single bookshelf slot becomes the first position.
			var slots:=["bookshelf","bookshelf_2","bookshelf_3","bookshelf_4","bookshelf_5","bookshelf_6"]
			for i in slots.size():
				if not sculptures.has(slots[i]):continue
				var cell_size:=minf(shape.x*.29,shape.y*.21)
				var center:=box.position+shape*Vector2(.34+.34*(i%2),[.34,.59,.85][i/2])
				FigurineArt.render(self,sculptures[slots[i]].design,Rect2(center-Vector2(cell_size*.5,cell_size),Vector2.ONE*cell_size))
		elif sculptures.has(id):
			var design:Dictionary=sculptures[id].get("design",{})
			var figure_size:=minf(shape.x*.64,back.size.y*.17)
			FigurineArt.render(self,design,Rect2(Vector2(foot.x-figure_size*.5,box.position.y-figure_size*.80),Vector2(figure_size,figure_size)))
		elif id=="display" and show_otter:
			var statue:=_tex("otter.png")
			if statue!=null:
				var statue_size:=Vector2(shape.x*.72,shape.y*.70)
				_fit_texture(statue,Rect2(Vector2(foot.x-statue_size.x*.5,box.position.y-statue_size.y*.80),statue_size))
	if sculptures.has("niche"):
		var figure_size:=back.size.y*.15
		FigurineArt.render(self,sculptures.niche.design,Rect2(back.position+back.size*Vector2(.50,.24),Vector2(figure_size,figure_size)))
	for slot: String in Work.SLOTS:
		var pos:=slot_position(slot)
		var radius:=clampf(back.size.x*.035,13,24)
		draw_circle(pos,radius,Color(.11,.08,.07,.85))
		draw_arc(pos,radius,0,TAU,32,GOLD,2,true)
		_center_text("+" if selecting!="" else "−",pos+Vector2(0,5),18)
		_center_text(str(Work.SLOTS[slot]),pos+Vector2(0,radius+13),clampi(int(back.size.x/42),10,14),CREAM)

func _hit_segment(a:Vector2,b:Vector2)->void:
	if decorating:
		var best:=""
		var distance:=INF
		for slot:String in Work.SLOTS:
			var d:=b.distance_to(slot_position(slot))
			if d<distance:distance=d;best=slot
		if distance<=maxf(22,art_rect().size.x*.07):slot_hit.emit(best)
		return
	var token:=int(job.get("token",-1));var step:=int(job.get("step",-1))
	if token<0 or (step==4 and not Work.FINISHES.has(job.get("finish",""))):return
	for i in range(Work.points(step).size()):
		if job.get("hits",[]).has(i):continue
		var p:=hit_position(i)
		var nearest:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(p,a,b)
		if p.distance_to(nearest)<=_radius()+8:
			spot_hit.emit(token,step,i)
			# A completed stage replaces this screen. Never submit a stale hit.
			if not is_inside_tree() or int(job.get("step",-1))!=step:break

func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		_last_touch=Time.get_ticks_msec()
		if event.pressed and _touch_index<0:
			_touch_index=event.index
			_last_point=event.position
			_hit_segment(event.position,event.position)
		elif not event.pressed and event.index==_touch_index:
			_touch_index=-1
		accept_event()
	elif event is InputEventScreenDrag and event.index==_touch_index:
		_last_touch=Time.get_ticks_msec()
		if not decorating:_hit_segment(_last_point,event.position)
		_last_point=event.position
		accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if _touch_index>=0 or Time.get_ticks_msec()-_last_touch<160:return
		_held=event.pressed
		if _held:
			_last_point=event.position
			_hit_segment(event.position,event.position)
		accept_event()
	elif event is InputEventMouseMotion and _held and not decorating:
		if _touch_index>=0:return
		_hit_segment(_last_point,event.position)
		_last_point=event.position
		accept_event()
