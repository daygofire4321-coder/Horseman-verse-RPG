extends Control
signal cook_action(token:int,kind:String,index:int)
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const Cook:=preload("res://scripts/core/cooking.gd")
const Home:=preload("res://scripts/core/homestead_life.gd")
const Audio:=preload("res://scripts/core/combat_audio.gd")
const CREAM:=Color("#f9e8c9")
const GOLD:=Color("#f5ce86")
var job:Dictionary={}
var preview_only:=false
var ingredient_icons:Dictionary={}
const Garden:=preload("res://scripts/core/ingredient_garden.gd")
var held:=false
var touch_id:=-1
var previous:=Vector2.ZERO
var from_pot:=false
var stir_travel:=0.0
var selected:=-1
var fx:=0.0
var fx_kind:=""
var fx_at:=Vector2.ZERO
var last_sound:=0
var ambient_time:=0.0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE if preview_only else Control.MOUSE_FILTER_STOP;clip_contents=true
	resized.connect(queue_redraw)
func setup(j:Dictionary)->void:
	var old_step:=int(job.get("step",-1))
	job=j.duplicate(true)
	if old_step!=int(job.get("step",-1)):held=false;touch_id=-1;from_pot=false;stir_travel=0
	queue_redraw()
func area()->Rect2:
	return Rect2(Vector2(12,32),Vector2(maxf(1,size.x-24),maxf(1,size.y-44)))
func at(p:Vector2)->Vector2:return area().position+p*area().size
func radius()->float:return minf(area().size.x,area().size.y)
func text(t:String,pos:Vector2,points:int=16,color:Color=CREAM)->void:
	var f:=ThemeDB.fallback_font
	var width:=f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if pos.y>32:
		rounded(Rect2(pos-Vector2(width*.5+5,points+2),Vector2(width+10,points+7)),Color(.12,.09,.075,.78),Color.TRANSPARENT,0,4)
	draw_string(f,pos-Vector2(width*.5,0),t,HORIZONTAL_ALIGNMENT_LEFT,-1,points,color)
func rounded(r:Rect2,color:Color,edge:Color=Color.TRANSPARENT,border:int=0,corner:int=12)->void:
	var box:=StyleBoxFlat.new();box.bg_color=color;box.border_color=edge;box.set_border_width_all(border);box.set_corner_radius_all(corner);draw_style_box(box,r)
func ellipse(center:Vector2,rx:float,ry:float,color:Color)->void:
	draw_set_transform(center,0,Vector2(1,ry/maxf(rx,.001)));draw_circle(Vector2.ZERO,rx,color);draw_set_transform(Vector2.ZERO)
func vegetable(p:Vector2,i:int,chopped:bool)->void:
	var u:=radius()*.082
	var spec:=Cook.spec(job)
	var ingredients:=Cook.ingredient_ids(job)
	var meat:bool=bool(spec.protein) and i in [2,6]
	if meat and spec.has("fish"):
		var fish:=str(spec.fish)
		if not ingredient_icons.has(fish):ingredient_icons[fish]=MiniArt.fish(fish)
		if chopped:
			ellipse(p,u*.95,u*.48,Color("#e8baa2"))
			for n in 3:draw_line(p+Vector2((n-1)*u*.48,-u*.38),p+Vector2((n-1)*u*.48,u*.38),Color("#92664c"),2,true)
		else:draw_texture_rect(ingredient_icons[fish],Rect2(p-Vector2.ONE*u,Vector2.ONE*u*2),false)
		return
	if not ingredients.is_empty() and not meat:
		var id:String=ingredients[i%ingredients.size()]
		var tint:=Color(str(Garden.CROPS[id].color))
		if chopped:
			for n in 4:
				var q:=p+Vector2((n%2-.5)*u*.75,(n/2-.5)*u*.65)
				rounded(Rect2(q-Vector2.ONE*u*.27,Vector2.ONE*u*.54),tint,tint.lightened(.35),1,4)
		else:
			if not ingredient_icons.has(id):ingredient_icons[id]=MiniArt.ingredient(id)
			var tex:Texture2D=ingredient_icons[id]
			if tex!=null:draw_texture_rect(tex,Rect2(p-Vector2.ONE*u,Vector2.ONE*u*2),false)
		return
	if meat or (job.recipe=="hearty_roast" and i in [2,6]):
		ellipse(p,u*1.15,u*.57,Color("#ad674c"))
		if chopped:
			draw_line(p-Vector2(u*.30,u*.50),p+Vector2(u*.20,u*.50),Color("#edb698"),3,true)
			draw_line(p+Vector2(u*.30,-u*.45),p+Vector2(u*.65,u*.38),Color("#edb698"),3,true)
		else:ellipse(p-Vector2(u*.43,u*.09),u*.20,u*.17,Color("#f0d7b2"))
		return
	ellipse(p+Vector2(2,u*.35),u*1.02,u*.30,Color(0,0,0,.25))
	if chopped:
		for n in 4:
			var q:=p+Vector2((n%2-.5)*u*.75,(n/2-.5)*u*.65)
			rounded(Rect2(q-Vector2.ONE*u*.27,Vector2.ONE*u*.54),[Color("#d99b49"),Color("#d7b37b"),Color("#9c663f"),Color("#b9a26b")][i%4],Color("#f0c98d"),1,4)
	else:
		match i%4:
			0:
				draw_colored_polygon(PackedVector2Array([p+Vector2(-u,-u*.27),p+Vector2(u*.70,-u*.75),p+Vector2(u*.76,u*.59),p+Vector2(-u,u*.15)]),Color("#d98a37"))
				draw_line(p+Vector2(-u*.74,-u*.22),p+Vector2(u*.52,-u*.53),Color("#f5b269"),3,true)
				for n in 3:
					var x:=u*(-.35+n*.32);draw_line(p+Vector2(x,-u*.18),p+Vector2(x+u*.08,u*.13),Color("#aa5d2b"),2,true)
					draw_line(p+Vector2(u*.66,-u*.12),p+Vector2(u*(1.06+n*.10),u*(-.6+n*.48)),Color("#6eab54"),4,true)
			1:
				ellipse(p,u*.90,u*.62,Color("#9a743f"));ellipse(p-Vector2(0,u*.08),u*.85,u*.55,Color("#c9a570"));ellipse(p-Vector2(u*.2,u*.16),u*.57,u*.26,Color("#e6c792"))
				for q in [Vector2(.35,.13),Vector2(-.44,.1),Vector2(.08,.36)]:draw_circle(p+q*u,u*.045,Color("#805b32"))
			2:
				rounded(Rect2(p-Vector2(u*.23,u*.05),Vector2(u*.47,u*.76)),Color("#ceb38a"),Color.TRANSPARENT,0,4)
				ellipse(p-Vector2(0,u*.2),u*.83,u*.48,Color("#98633d"));ellipse(p-Vector2(u*.17,u*.30),u*.52,u*.15,Color("#ca9361"))
			3:
				ellipse(p,u*.72,u*.73,Color("#a78a54"));draw_arc(p,u*.54,PI*.3,PI*1.7,18,Color("#e3c093"),2,true)
func pot(p:Vector2,scale_factor:float,temperature:int=50)->void:
	var u:=radius()*scale_factor
	ellipse(p+Vector2(0,u*.60),u*1.22,u*.40,Color(0,0,0,.35))
	if not MiniArt.surface(self,Rect2(p-Vector2(u*1.5,u*.64),Vector2(u*3,u*1.45)),"cooking_pot.png"):
		rounded(Rect2(p-Vector2(u*1.05,u*.27),Vector2(u*2.1,u*.94)),Color("#424753"),Color("#786e62"),2,14)
		for s in [-1,1]:ellipse(p+Vector2(s*u*1.15,u*.08),u*.37,u*.15,Color("#606572"))
		ellipse(p,u*1.12,u*.54,Color("#aab2ba"));ellipse(p,u,u*.45,Color("#7f4929"))
	var spec:=Cook.spec(job);var style:String=spec.style;var dish_color:=Color(str(spec.color))
	ellipse(p-Vector2(0,u*.06),u*.92,u*.36,dish_color.darkened(.18))
	ellipse(p-Vector2(0,u*.085),u*.865,u*.315,dish_color)
	ellipse(p-Vector2(u*.12,u*.13),u*.66,u*.22,Color(dish_color.lightened(.15),.44))
	for i in 22:
		var angle:=float(i)*2.39996
		var r:=sqrt(float(i+1)/22.0)
		var q:=p+Vector2(cos(angle)*u*.72,sin(angle)*u*.23)*r-Vector2(0,u*.065)
		draw_circle(q,maxf(.8,u*.012*(1+i%3)),Color(dish_color.lightened(.25),.3),true)
	for i in 3:
		var q:=p+Vector2((i-1)*u*.32,-u*.13)
		draw_arc(q,u*.13,PI*1.06,PI*1.89,10,Color(dish_color.lightened(.35),.3),maxf(1,u*.012),true)
	if bool(spec.protein) or style=="roast":
		ellipse(p-Vector2(0,u*.03),u*.67,u*.29,Color("#7b3526"))
		ellipse(p-Vector2(0,u*.08),u*.59,u*.21,Color("#bb6b41"))
		for i in 4:draw_line(p+Vector2(u*(-.37+i*.24),-u*.19),p+Vector2(u*(-.48+i*.24),u*.17),Color("#663624"),2,true)
	for i in (5 if style in ["roast","grill"] else 9):
		var q:=p+Vector2(cos(i*2.4)*u*.65,sin(i*2.4)*u*.23)
		var ingredients:=Cook.ingredient_ids(job)
		var color:Color=Color(str(Garden.CROPS[ingredients[i%ingredients.size()]].color)) if not ingredients.is_empty() else [Color("#e2a74c"),Color("#ccb989"),Color("#97a95b")][i%3]
		ellipse(q+Vector2(1,u*.028),u*.103,u*.066,Color(color.darkened(.35),.65))
		var offset:=Vector2(u*.105,u*.085)
		var chunk:=PackedVector2Array([q-offset,q+Vector2(offset.x*.8,-offset.y),q+offset,q+Vector2(-offset.x*.75,offset.y*.9)])
		draw_colored_polygon(chunk,color)
		draw_line(chunk[0]+Vector2(1,1),chunk[1]+Vector2(0,1),color.lightened(.32),maxf(1,u*.015),true)
		draw_line(chunk[2],chunk[3],color.darkened(.25),maxf(1,u*.02),true)
	if Cook.cold(job):
		for i in 4:
			var q:=p+Vector2((i-1.5)*u*.35,-u*.10)
			draw_colored_polygon(PackedVector2Array([q-Vector2(u*.12,0),q-Vector2(0,u*.19),q+Vector2(u*.13,0),q+Vector2(0,u*.17)]),Color(.65,.87,.98,.8))
	elif temperature>38:
		for i in 3:
			var h:=u*(.3+.002*temperature)
			var from:=p+Vector2((i-1)*u*.45+sin(ambient_time*1.6+i)*u*.045,-u*.35-sin(ambient_time*1.2+i)*u*.05)
			draw_arc(from-Vector2(0,h*.52),h*.37,PI*.52,PI*1.61,16,Color(.99,.91,.77,.30),2,true)
func bowl(p:Vector2,filled:bool)->void:
	var u:=radius()*.16
	var spec:=Cook.spec(job);var style:String=spec.style;var color:=Color(str(spec.color))
	if style in ["tea","cooler"]:
		if MiniArt.surface(self,Rect2(p-Vector2(u*.74,u*.69),Vector2(u*1.48,u*1.40)),"wooden_cup.png"):
			if filled:ellipse(p-Vector2(u*.13,u*.32),u*.38,u*.18,color)
		else:
			rounded(Rect2(p-Vector2(u*.60,u*.70),Vector2(u*1.20,u*1.40)),Color("#bbac91"),Color("#e8d8bb"),2,12)
			rounded(Rect2(p-Vector2(u*.48,u*.47),Vector2(u*.96,u*1.07)),color if filled else Color("#36313a"),Color.TRANSPARENT,0,9)
		if filled and style=="cooler":
			for i in 3:draw_circle(p+Vector2((i-1)*u*.22,-u*.28),u*.11,Color(.8,.92,1,.75))
		return
	ellipse(p+Vector2(0,u*.30),u,u*.44,Color(0,0,0,.27))
	if not MiniArt.surface(self,Rect2(p-Vector2(u*1.13,u*.61),Vector2(u*2.26,u*1.35)),"serving_bowl.png"):
		ellipse(p,u,u*.53,Color("#d1b284"));ellipse(p,u*.85,u*.40,Color("#8a6441") if filled else Color("#ece2ca"))
	if filled:
		ellipse(p,u*.77,u*.33,color)
		if style=="chilled":
			for i in [-1,0,1]:ellipse(p+Vector2(i*u*.35,-u*.18),u*.34,u*.29,color.lightened(.18))
		elif bool(spec.protein) or style=="roast":
			ellipse(p,u*.53,u*.26,Color("#8e4933"))
			for i in 3:draw_line(p+Vector2(u*(-.27+i*.22),-u*.18),p+Vector2(u*(-.37+i*.22),u*.18),Color("#e5a477"),2,true)
		for i in (3 if style in ["roast","grill","chilled"] else 6):
			var ids:=Cook.ingredient_ids(job)
			var tint:Color=Color(str(Garden.CROPS[ids[i%ids.size()]].color)) if not ids.is_empty() else [Color("#db9e46"),Color("#a4a95f"),Color("#d2b57b")][i%3]
			draw_circle(p+Vector2(cos(i*2.4)*u*.56,sin(i*2.4)*u*.20),u*.10,tint)
func _draw()->void:
	rounded(Rect2(Vector2.ZERO,size),Color("#262533"),Color("#bc985f"),2,10)
	if job.is_empty():return
	var a:=area();rounded(a,Color("#4b3022"),Color("#86613d"),1,10)
	if not MiniArt.surface(self,a,"kitchen_table.webp",Color(.83,.78,.72)):
		for i in range(9):
			var y:=a.position.y+a.size.y*float(i)/9
			draw_line(Vector2(a.position.x,y),Vector2(a.end.x,y),Color(.23,.13,.09,.45),2)
	var step:int=job.step;var rule:=Cook.spec(job)
	text(str(Home.MEALS[job.recipe].name)+(" · Preview" if preview_only else " · "+Cook.step_name(job)),Vector2(size.x*.5,23),16,GOLD)
	if step==0:
		var board:=Rect2(at(Vector2(.06,.12)),a.size*Vector2(.88,.76))
		if not MiniArt.surface(self,board,"cutting_board.png"):
			rounded(board,Color("#b4895a"),Color("#e0b885"),2,18)
			for i in range(6):draw_line(board.position+Vector2(10,board.size.y*(i+.5)/6),board.position+Vector2(board.size.x-10,board.size.y*(i+.5)/6),Color(.42,.25,.12,.27),1,true)
		var pts:=Cook.cut_positions(job)
		for i in pts.size():
			var p:=at(pts[i])
			vegetable(p,i,job.cuts.has(i))
			if not job.cuts.has(i):draw_arc(p,radius()*.093,0,TAU,30,GOLD,2,true)
		text("Swipe through the ingredients",at(Vector2(.5,.97)),14)
		if held:
			# Knife follows the real stroke, not a decorative automatic move.
			var q:=previous+Vector2(radius()*.055,-radius()*.055);var u:=radius()*.13
			draw_colored_polygon(PackedVector2Array([previous,q+Vector2(u*.24,-u*.48),q+Vector2(u*.52,-u*.12),previous+Vector2(u*.05,u*.14)]),Color("#d9dce0"))
			draw_line(q+Vector2(u*.36,-u*.30),q+Vector2(u*.84,-u*.78),Color("#835130"),maxf(5,u*.15),true)
	elif step==1:
		var positions:=Cook.season_positions()
		for i in 3:
			var p:=at(positions[i]);var u:=radius()*.13
			rounded(Rect2(p-Vector2(u*.57,u*.6),Vector2(u*1.14,u*1.29)),[Color("#e3ddd1"),Color("#799451"),Color("#b66b44")][i],Color("#f0d8ad"),2,12)
			rounded(Rect2(p-Vector2(u*.65,u*.77),Vector2(u*1.30,u*.26)),Color("#bd9b65"),Color("#e6cb9e"),1,5)
			text(Cook.season_names(job)[i],p+Vector2(0,u*1.08),15)
			text("%d / %d" % [job.season[i],rule.season[i]],p+Vector2(0,u*1.55),16,GOLD)
		text("Tap a jar to add a pinch",at(Vector2(.5,.93)),14)
	elif step==2:
		pot(at(Vector2(.50,.43)),.24,int(job.heat))
		var bar:=Rect2(at(Vector2(.13,.81)),a.size*Vector2(.74,.07));rounded(bar,Color("#22212a"),Color("#cdb084"),1,6)
		draw_rect(Rect2(bar.position+Vector2(bar.size.x*float(rule.heat[0])/100,0),Vector2(bar.size.x*float(rule.heat[1]-rule.heat[0])/100,bar.size.y)),Color("#578254"))
		draw_line(bar.position+Vector2(bar.size.x*float(job.heat)/100,-4),bar.position+Vector2(bar.size.x*float(job.heat)/100,bar.size.y+4),GOLD,4)
		text(("Temperature %d · target %d–%d" if Cook.cold(job) else "Heat %d · target %d–%d") % [job.heat,rule.heat[0],rule.heat[1]],at(Vector2(.5,.96)),14)
		text(("%d / %d mixes" if Cook.cold(job) else "%d / %d stirs") % [job.heat_scores.size(),rule.stirs],at(Vector2(.5,.12)),15,GOLD)
		if held:
			var u:=radius()*.10
			draw_line(previous,previous+Vector2(u*.75,-u*.75),Color("#a97546"),maxf(4,u*.17),true)
			ellipse(previous,u*.31,u*.20,Color("#d2a56e"))
	else:
		pot(at(Vector2(.50,.28)),.15,50)
		for i in 2:bowl(at(Cook.bowl_positions()[i]),job.plated.has(i))
		text("Asmodeus",at(Vector2(.27,.97)),14);text("Haniel",at(Vector2(.73,.97)),14)
		if step==3 and held and from_pot:
			draw_line(at(Vector2(.50,.28)),previous,Color("#e7c982"),2,true);draw_circle(previous,radius()*.035,Color("#c69964"))
	if fx>0:
		var color:=Color("#ff7b2c") if fx_kind=="fire" else Color("#52c8f2") if fx_kind=="ice" else GOLD
		for i in 9:
			var angle:=i*TAU/9
			var p:=fx_at+Vector2(cos(angle),sin(angle))*radius()*.16*(1-fx)
			if fx_kind=="ice":
				var u:=radius()*.028*fx
				draw_colored_polygon(PackedVector2Array([p+Vector2(0,-u*1.6),p+Vector2(u,0),p+Vector2(0,u*1.5),p-Vector2(u,0)]),Color(color,fx))
			elif fx_kind=="fire":
				var u:=radius()*.036*fx
				draw_colored_polygon(PackedVector2Array([p-Vector2(u,0),p+Vector2(-u*.3,-u*1.9),p+Vector2(u*.7,-u*.55),p+Vector2(u,u*.65),p+Vector2(0,u)]),Color(color,fx))
			else:draw_circle(p,2.0+3.0*fx,Color(color,fx))
func feedback(kind:String)->void:
	fx_kind=kind;fx=1;fx_at=previous if kind in ["cut","season","plate"] else at(Vector2(.5,.42))
	if Time.get_ticks_msec()-last_sound>75:
		last_sound=Time.get_ticks_msec()
		Audio.ensure_effects_bus()
		var file:="grit" if kind=="cut" else "smoke" if kind=="fire" else "stone" if kind=="ice" else "hammer"
		var stream:=load("res://assets/love_beyond/combat_audio/"+file+".wav") as AudioStream
		if stream!=null:
			var audio:=AudioStreamPlayer.new();audio.stream=stream;audio.volume_db=-26;audio.bus=Audio.BUS;add_child(audio);audio.finished.connect(audio.queue_free);audio.play()
	queue_redraw()
func _process(delta:float)->void:
	if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)) and not job.is_empty() and int(job.step)==2:
		ambient_time+=delta;queue_redraw()
	if fx>0:fx=maxf(0,fx-delta*3.2);queue_redraw()
func _perform(kind:String,index:int=-1)->void:
	if not job.is_empty():cook_action.emit(int(job.token),kind,index)
func _press(p:Vector2)->void:
	if job.is_empty():return
	held=true;previous=p;stir_travel=0
	match int(job.step):
		0:_sweep(p,p)
		1:
			for i in 3:
				if p.distance_to(at(Cook.season_positions()[i]))<radius()*.16:_perform("season",i);break
		2:
			if p.distance_to(at(Vector2(.5,.43)))<radius()*.26:_perform("stir")
		3:from_pot=p.distance_to(at(Vector2(.5,.28)))<radius()*.25
	queue_redraw()
func _move(p:Vector2)->void:
	if not held:return
	if int(job.get("step",-1))==0:_sweep(previous,p)
	elif int(job.get("step",-1))==2 and p.distance_to(at(Vector2(.5,.43)))<radius()*.28:
		stir_travel+=p.distance_to(previous)
		if stir_travel>=radius()*.38:stir_travel=0;_perform("stir")
	previous=p;queue_redraw()
func _release(p:Vector2)->void:
	if held and from_pot and int(job.get("step",-1))==3:
		for i in 2:
			if p.distance_to(at(Cook.bowl_positions()[i]))<radius()*.22:_perform("plate",i);break
	held=false;from_pot=false;queue_redraw()
func _sweep(a:Vector2,b:Vector2)->void:
	if int(job.get("step",-1))!=0:return
	var points:=Cook.cut_positions(job)
	for i in points.size():
		if int(job.get("step",-1))!=0:break
		var p:=at(points[i]);var near:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(p,a,b)
		if near.distance_to(p)<=radius()*.095 and not job.cuts.has(i):_perform("cut",i)
func _gui_input(event:InputEvent)->void:
	if preview_only:return
	if event is InputEventScreenTouch:
		if event.pressed and touch_id==-1:touch_id=event.index;_press(event.position)
		elif not event.pressed and touch_id==event.index:_release(event.position);touch_id=-1
		accept_event()
	elif event is InputEventScreenDrag and touch_id==event.index:_move(event.position);accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and touch_id==-1:
		if event.pressed:_press(event.position)
		else:_release(event.position)
		accept_event()
	elif event is InputEventMouseMotion and held and touch_id==-1:_move(event.position);accept_event()
