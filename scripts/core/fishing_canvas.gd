extends Control
signal resolved(token:int,success:bool)
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const Audio:=preload("res://scripts/core/combat_audio.gd")
const Fishing:=preload("res://scripts/core/fishing.gd")
const Session:=preload("res://scripts/core/fishing_session.gd")
var job:Dictionary={}
var catch_id:=""
var session:RefCounted
var spot:="river"
var held:=false
var touch_id:=-1
var time:=0.0
var emitted:=false
var _last_phase:=""
var _reel_cue_clock:=0.0
var sprite:Texture2D
var location_texture:Texture2D
const W:=640.0
const H:=360.0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP;clip_contents=true
	var path:="res://assets/love_beyond/fishing/asmodeus_seated.png"
	if ResourceLoader.exists(path):sprite=load(path)
	var background:="res://assets/love_beyond/fishing/"+spot+"_background.webp"
	if ResourceLoader.exists(background):location_texture=load(background)
	resized.connect(queue_redraw)
func setup(which:String,j:Dictionary,last_catch:String="")->void:
	spot=which;job=j.duplicate(true);catch_id=last_catch
	if not job.is_empty():session=Session.new();session.setup(job)
func _process(delta:float)->void:
	if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):time+=delta
	if session!=null and not emitted and is_visible_in_tree():
		session.tick(delta,held)
		# The bite is an audible cue as well as a visual bobber dip.
		if session.phase != _last_phase:
			if session.phase=="bite": Audio.play_named(self,"water_splash","",1.15,-5.0)
			elif session.phase=="reel": Audio.play_named(self,"water_splash","",.92,-8.0)
			_last_phase=session.phase
		if session.phase=="reel" and held:
			_reel_cue_clock+=delta
			if _reel_cue_clock>=.28:
				_reel_cue_clock=0.0
				Audio.play_named(self,"fishing_reel","",.95,-13.0)
		if session.phase in ["caught","lost"]:
			emitted=true;call_deferred("emit_signal","resolved",int(job.token),session.phase=="caught")
	queue_redraw()
func _gui_input(e:InputEvent)->void:
	if session==null or emitted:return
	if e is InputEventScreenTouch:
		if e.pressed and touch_id<0:
			touch_id=e.index;_press()
		elif not e.pressed and e.index==touch_id:
			touch_id=-1;held=false
		accept_event()
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and touch_id<0:
		if e.pressed:_press()
		else:held=false
		accept_event()
func _input(e:InputEvent)->void:
	# Releasing off the canvas must never leave the reel held down.
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed and touch_id<0:held=false
	if e is InputEventScreenTouch and not e.pressed and e.index==touch_id:touch_id=-1;held=false
	if e is InputEventKey and e.keycode==KEY_SPACE and not e.echo and is_visible_in_tree() and session!=null:
		if e.pressed:_press()
		else:held=false
		get_viewport().set_input_as_handled()
func _press()->void:
	if session.phase in ["wait","bite"]:session.hook()
	if session.phase=="reel":held=true
func label(t:String,p:Vector2,s:int=19,color:=Color("#f5ecd4"))->void:
	var font:=ThemeDB.fallback_font
	draw_string(font,p-Vector2(font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,s).x*.5,0),t,HORIZONTAL_ALIGNMENT_LEFT,-1,s,color)
func poly(points:Array,color:Color)->void:draw_colored_polygon(PackedVector2Array(points),color)
func meter(y:float,n:float,color:Color,caption:String,band:bool=false)->void:
	draw_rect(Rect2(188,y,264,18),Color("#1c2730"))
	if band:draw_rect(Rect2(188+264*.22,y,264*.60,18),Color("#477351"))
	draw_rect(Rect2(188,y,264*clampf(n,0,100)/100.0,18),color)
	draw_rect(Rect2(188,y,264,18),Color("#ddc591"),false,1.5)
	if band:
		for limit in [.22,.82]:draw_line(Vector2(188+264*limit,y),Vector2(188+264*limit,y+18),Color("#fff0ae"),2,true)
	label(caption,Vector2(320,y-4),17)
func _draw()->void:
	var scale_factor:=minf(size.x/W,size.y/H)
	if scale_factor<=0:return
	draw_set_transform((size-Vector2(W,H)*scale_factor)*.5,0,Vector2.ONE*scale_factor)
	if location_texture!=null:
		draw_texture_rect(location_texture,Rect2(0,0,W,H),false)
		for i in 9:
			var x:=249+fmod(i*71.0+time*(4+i%3),360)
			var y:=168+float(i%5)*19
			draw_line(Vector2(x,y),Vector2(x+14+i%3*8,y),Color("#d3efeb",.15+sin(time*1.3+i)*.06),1.4,true)
	else:
		draw_rect(Rect2(0,0,W,H),Color("#c7d9cb") if spot!="coast" else Color("#b6d8e0"))
		for i in 5:
			var x:=120.0+i*145
			draw_circle(Vector2(x,45+sin(i*2.0)*13),27,Color("#f0e6c2"))
		poly([Vector2(0,140),Vector2(85,75),Vector2(160,115),Vector2(250,45),Vector2(340,111),Vector2(420,62),Vector2(560,119),Vector2(640,64),Vector2(640,250),Vector2(0,250)],Color("#8da89e"))
		if spot!="coast":
			for i in 11:
				var x:=float(i)*66-13;var y:=130+sin(i*6.0)*15
				draw_rect(Rect2(x-4,y-54,8,65),Color("#5d6451"))
				for k in 3:poly([Vector2(x-35+k*3,y-10-k*18),Vector2(x,y-80-k*10),Vector2(x+35-k*3,y-10-k*18)],Color("#567e66").lightened(k*.06))
		draw_rect(Rect2(0,148,W,212),Color("#478a99") if spot=="coast" else Color("#4f9292"))
		for i in 22:
			var x:=fmod(i*97.0+time*(6+i%3),690)-40;var y:=158+float(i%9)*22
			draw_line(Vector2(x,y),Vector2(x+35+i%4*11,y),Color("#bad8d2",.50),2,true)
		poly([Vector2(0,169),Vector2(87,169),Vector2(110,192),Vector2(184,209),Vector2(230,270),Vector2(0,360)],Color("#a49a72"))
		poly([Vector2(0,167),Vector2(87,165),Vector2(125,185),Vector2(184,204),Vector2(194,216),Vector2(130,204),Vector2(0,215)],Color("#739354"))
		for i in 8:
			var gx:=15.0+i*21;var gy:=210+sin(i*.9)*8
			draw_line(Vector2(gx,gy),Vector2(gx-6+sin(time*1.8+i)*3,gy-18),Color("#4e774c"),3,true)
	draw_rect(Rect2(0,267,W,93),Color("#14252e",.85))
	var phase:String=session.phase if session!=null else "idle"
	var bob:=sin(time*2.5)*1.6
	var twitch:=sin(time*(6.0 if phase=="reel" else 2.1))*5
	draw_arc(Vector2(71,223),35,.45,2.8,20,Color("#3a273b"),6,true)
	draw_line(Vector2(39,238),Vector2(29+twitch,229),Color("#5d3343"),5,true)
	if sprite!=null:
		draw_texture_rect(sprite,Rect2(16,81+bob,190,174),false)
	else:
		# Only a safe fallback if an imported asset is missing.
		draw_circle(Vector2(92,152+bob),32,Color("#362b42"))
		draw_circle(Vector2(106,157+bob),21,Color("#f1c5aa"))
		draw_rect(Rect2(85,177,43,54),Color("#312737"))
		draw_line(Vector2(99,218),Vector2(153,234),Color("#272633"),16,true)
	var hand:=Vector2(162,168+bob)
	var tip:=Vector2(296,89+sin(time*2.7)*3+(17 if phase=="reel" and held else 0))
	draw_line(hand,tip,Color("#63402b"),5,true)
	draw_line(hand,hand.lerp(tip,.45),Color("#d6ad70"),2,true)
	var fl:=Vector2(467+(sin(time*3.8)*18 if phase=="reel" else 0),202+sin(time*3)*2)
	if phase!="idle":
		draw_polyline(PackedVector2Array([tip,tip.lerp(fl,.45)+Vector2(0,14),fl]),Color("#f4e5ca"),1.6,true)
		draw_circle(fl,6,Color("#efebe0"));draw_rect(Rect2(fl-Vector2(4,8),Vector2(8,7)),Color("#dc5845"))
		for j in (3 if phase=="bite" else 2):
			var r:=8+fmod(time*18+j*11,28)
			draw_arc(fl, r, 0, TAU, 28,Color("#d3efeb",.55),2,true)
	if phase=="reel":
		var size_pulse:=sin(time*6.0)
		if size_pulse>.45:
			for i in 5:
				var off:=Vector2((i-2)*6,-absf(sin(time*6.0+i))*18)
				draw_circle(fl+off,2.2,Color("#e3f9ee",.75))
	if phase=="bite":label("BITE!",fl-Vector2(0,23),28,Color("#ffe3a0"))
	if phase=="reel":
		meter(287,session.tension,Color("#d3ad5f"),"LINE TENSION · HOLD / RELEASE",true)
		meter(332,session.progress,Color("#84c8a6"),"REEL PROGRESS")
	elif phase=="wait":label("Wait for the bobber to dip…",Vector2(320,324),23)
	elif phase=="bite":label("TAP NOW!",Vector2(320,324),23,Color("#ffe3a0"))
	else:
		if Fishing.FISH.has(catch_id):
			draw_rect(Rect2(392,63,222,181),Color(.08,.12,.13,.88))
			draw_rect(Rect2(392,63,222,181),Color("#f2d397"),false,2,true)
			var fish:=MiniArt.fish(catch_id)
			if fish!=null:draw_texture_rect(fish,Rect2(439,67,128,128),false)
			label(str(Fishing.FISH[catch_id].name),Vector2(503,212),20,Color("#f8dda4"))
			label(str(Fishing.FISH[catch_id].rarity)+" · Caught!",Vector2(503,235),15,Color("#e6e8df"))
			label("Stored in the catch basket.",Vector2(320,324),21)
		else:label("The water is quiet.",Vector2(320,324),21)
	draw_set_transform(Vector2.ZERO)
