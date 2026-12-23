extends "res://scripts/core/carpentry_canvas.gd"
## A real two-dimensional subtractive sculpture. The outline comes from the
## exact selected parts; strokes chip only waste, then smooth the retained
## surface. The protected shape never punishes an imprecise finger.
signal sculpt_hit(token:int,step:int,indices:Array)
const Figurine:=preload("res://scripts/core/figurines.gd")
const Art:=preload("res://scripts/core/figurine_art.gd")
const Shape:=preload("res://scripts/core/figurine_shape.gd")
const GRID:=Shape.GRID
const TOOLS:=["Chisel","Rasp","Polishing cloth"]
const DARK:=Color("#382719")
var design:Dictionary={}
var sculpting:=false
var title_text:=""
var _target:Dictionary={}
var _done:Dictionary={}
var _allowed:Array[int]=[]
var _tool_position:=Vector2.ZERO
var _tool_visible:=false
var _surface_texture:Texture2D
var _outline_texture:Texture2D

func preview(value:Dictionary,label:String="")->void:
	sculpting=false
	job={}
	design=value.duplicate(true)
	title_text=label
	queue_redraw()

func sculpture(value:Dictionary)->void:
	sculpting=true
	job=value.duplicate(true)
	design=job.get("design",{}).duplicate(true)
	_target.clear()
	_done.clear()
	for id:int in Shape.target(design):_target[id]=true
	var step:=int(job.get("stage",-1))
	_allowed=Shape.allowed(design,step)
	for id:int in Figurine.progress(job):_done[id]=true
	if step==0:
		_outline_texture=Shape.outline_texture(design)
		_surface_texture=null
	elif step in [1,2]:
		var remaining:Dictionary={}
		for id:int in _allowed:
			if not _done.has(id):remaining[id]=true
		var rough:=Color(_material().darkened(.28),.50) if step==1 else Color(.16,.11,.09,.29)
		_surface_texture=Shape.surface_overlay(design,remaining,rough,step)
	queue_redraw()

func slab()->Rect2:
	var b:=work_rect().grow(-5)
	var side:=maxf(1,minf(b.size.x,b.size.y))
	return Rect2(b.get_center()-Vector2(side,side)*.5,Vector2(side,side))

func hit_position(index:int)->Vector2:
	var b:=slab()
	return b.position+Vector2(index%GRID+.5,floori(float(index)/GRID)+.5)*b.size/GRID

func cell_rect(index:int)->Rect2:
	var b:=slab()
	var gap:=b.size/GRID
	return Rect2(b.position+Vector2(index%GRID,floori(float(index)/GRID))*gap,gap)

func allowed_cells()->Array[int]:
	return _allowed.duplicate()

func _brush_radius(step:int)->float:
	return slab().size.x/GRID*[2.65,3.3,3.5][clampi(step,0,2)]

func _material()->Color:
	match str(design.get("material","wood")):
		"stone":return Color("#a0a8a7")
		"metal":return Color("#a7bed0")
	return Color("#c99357")

func _outline()->void:
	var line:=Color(1.0,.83,.42,.55)
	var sw:=maxf(1.0,slab().size.x/330.0)
	for id in _target:
		var i:=int(id)
		var r:=cell_rect(i)
		var a:=r.position
		var b:=r.end
		if i%GRID==0 or not _target.has(i-1):draw_line(a,Vector2(a.x,b.y),line,sw,true)
		if i%GRID==GRID-1 or not _target.has(i+1):draw_line(Vector2(b.x,a.y),b,line,sw,true)
		if i<GRID or not _target.has(i-GRID):draw_line(a,Vector2(b.x,a.y),line,sw,true)
		if i>=GRID*(GRID-1) or not _target.has(i+GRID):draw_line(Vector2(a.x,b.y),b,line,sw,true)

func _draw_solid()->void:
	var box:=slab()
	var color:=_material()
	draw_rect(box,color)
	# Native material shading: understated wood grain or mineral streaks.
	var is_wood:bool=design.get("material")=="wood"
	for row in range(GRID*2):
		var y:=box.position.y+1.3+(box.size.y-3.0)*row/(GRID*2.0)
		var tone:=color.darkened(.12+float(row%5)*.025) if row%3!=0 else color.lightened(.12)
		var points:=PackedVector2Array()
		for n in 13:
			var x:=box.position.x+box.size.x*n/12.0
			var wave:float=(sin(float(n)*.65+row*.27)*3.4+sin(float(n)*1.72+row*.11)*1.7) if is_wood else sin(float(n)*.85+row)*.5
			points.append(Vector2(x,clampf(y+wave,box.position.y,box.end.y)))
		draw_polyline(points,Color(tone,.45),1.8,true)
	for i in 97:
		var q:=box.position+Vector2(fmod(i*73.29,100)/100.0,fmod(i*41.83,100)/100.0)*box.size
		draw_circle(q,maxf(.5,box.size.x*.0016),Color(color.darkened(.23),.16),true)
	for i in _done:
		# Removing material exposes the actual empty workbench, rather than
		# adding a completion sticker on top of a finished illustration.
		var cell:=cell_rect(int(i)).grow(.9)
		draw_rect(cell,DARK)
		var wood:=MiniArt.texture("workbench.webp")
		if wood!=null:
			var background:=work_rect()
			var uv:=Rect2((cell.position-background.position)/background.size*wood.get_size(),cell.size/background.size*wood.get_size())
			draw_texture_rect_region(wood,cell,uv,Color(.75,.70,.65))
	_outline()
	if _outline_texture!=null:draw_texture_rect(_outline_texture,box,false)

func _draw_surface(step:int)->void:
	var box:=slab()
	Art.render(self,design,box)
	# Only the actual alpha silhouette is tinted. No square sanding tiles
	# float outside claws, wings, horns or the gaps between separate parts.
	if _surface_texture!=null:draw_texture_rect(_surface_texture,box,false)

func _draw_tool(step:int)->void:
	if not _tool_visible:return
	var p:=_tool_position
	var radius:=_brush_radius(step)
	draw_arc(p,radius,0,TAU,36,Color("#fff2bb"),1.7,true)
	draw_circle(p,3,Color("#ffe5a0"))
	# Small vector cursor silhouettes of ordinary workshop implements,
	# anchored at the precise point of contact.
	var q:=p+Vector2(radius*.65,-radius*.55)
	if step==0:
		draw_line(q,q+Vector2(18,-18),Color("#bcc3ce"),7,true)
		draw_line(q+Vector2(15,-15),q+Vector2(33,-33),Color("#a97740"),11,true)
		draw_line(q+Vector2(-2,2),q+Vector2(3,6),Color("#ebebdc"),3,true)
	elif step==1:
		draw_line(q,q+Vector2(25,-23),Color("#c0bfc0"),12,true)
		for i in range(5):
			var at:=q+Vector2(i*4,-i*4)
			draw_line(at-Vector2(3,3),at+Vector2(3,3),Color("#7e8184"),1.6,true)
		draw_line(q+Vector2(24,-24),q+Vector2(34,-34),Color("#986b3d"),10,true)
	else:
		var poly:=PackedVector2Array([q-Vector2(3,3),q+Vector2(15,-17),q+Vector2(34,-4),q+Vector2(13,15)])
		draw_colored_polygon(poly,Color("#e6d7b8"))
		draw_polyline(PackedVector2Array([poly[0],poly[1],poly[2],poly[3],poly[0]]),Color("#b4a488"),1.5,true)
		draw_line(q+Vector2(3,2),q+Vector2(23,-7),Color("#c5b18d"),2,true)

func _draw()->void:
	draw_style_box(_box(),Rect2(Vector2.ZERO,size))
	var b:=work_rect()
	draw_rect(b,DARK)
	MiniArt.surface(self,b,"workbench.webp",Color(.75,.70,.65))
	if sculpting and int(job.get("stage",-1)) in [0,1,2]:
		var step:=int(job.stage)
		var percent:=floori(float(_done.size()*100)/maxi(1,_allowed.size()))
		_center_text("%s · %d%%" % [TOOLS[step],percent],Vector2(size.x*.5,23),16,GOLD)
		if step==0:_draw_solid()
		else:_draw_surface(step)
		_draw_tool(step)
	else:
		var pos:=b.get_center()
		draw_set_transform(Vector2(pos.x,b.end.y-b.size.y*.11),0,Vector2(1,.20))
		draw_circle(Vector2.ZERO,minf(b.size.x,b.size.y)*.33,Color(0,0,0,.27))
		draw_set_transform(Vector2.ZERO)
		Art.render(self,design,b)
		var words:=title_text if not title_text.is_empty() else str(Figurine.MATERIALS.get(design.get("material","wood"),{}).get("name",""))
		_center_text(words,Vector2(size.x*.5,23),16,GOLD)
	for chip:Dictionary in _chips:
		var tint:=Color("#edbe78");tint.a=clampf(float(chip.life)/.34,0,1)
		draw_circle(chip.pos,2.5,tint)

func _gui_input(event:InputEvent)->void:
	if sculpting and (event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventScreenDrag):
		_tool_position=event.position
		_tool_visible=true
		queue_redraw()
	super._gui_input(event)

func _hit_segment(a:Vector2,b:Vector2)->void:
	if not sculpting:return
	var token:=int(job.get("token",-1));var step:=int(job.get("stage",-1))
	if token<0 or step<0 or step>=3:return
	var indices:Array[int]=[]
	var radius:=_brush_radius(step)
	for i:int in _allowed:
		if _done.has(i):continue
		var p:=hit_position(i)
		var nearest:=a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(p,a,b)
		if p.distance_to(nearest)<=radius:indices.append(i)
	if not indices.is_empty():sculpt_hit.emit(token,step,indices)
