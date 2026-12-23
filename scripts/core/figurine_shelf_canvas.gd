extends Control
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const Art:=preload("res://scripts/core/figurine_art.gd")
const F:=preload("res://scripts/core/figurines.gd")
const SHELF:=preload("res://assets/love_beyond/carpentry/bookshelf.png")
var figures:Dictionary={}
var highlighted:=-1
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func setup(value:Dictionary,selected:int)->void:
	figures=value.duplicate(true);highlighted=selected;queue_redraw()
func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#30251c"))
	MiniArt.surface(self,Rect2(Vector2.ZERO,size),"sculpting_nook.webp",Color(.75,.72,.67))
	var available:=size-Vector2(24,24)
	var f:=minf(available.x/SHELF.get_width(),available.y/SHELF.get_height())
	var shape:=SHELF.get_size()*maxf(.1,f)
	var box:=Rect2((size-shape)*.5,shape)
	draw_texture_rect(SHELF,box,false)
	for i in F.SHELF_SLOTS.size():
		var figure:Dictionary=figures.get(F.SHELF_SLOTS[i],{})
		var center:=box.position+shape*Vector2(.34+.34*(i%2),[.34,.59,.85][i/2])
		var side:=minf(shape.x*.29,shape.y*.21)
		if not figure.is_empty():
			Art.render(self,figure.design,Rect2(center-Vector2(side*.5,side),Vector2.ONE*side))
			if int(figure.id)==highlighted:draw_arc(center-Vector2(0,side*.45),side*.48,0,TAU,32,Color("#f9d789"),2,true)
		var label_pos:=center+Vector2(-side*.44,-side*.06)
		draw_circle(label_pos,9,Color("#302116"))
		draw_string(ThemeDB.fallback_font,label_pos+Vector2(-3.5,4.5),str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#fbe5ad"))
