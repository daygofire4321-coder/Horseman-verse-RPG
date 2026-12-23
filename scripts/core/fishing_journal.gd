extends Control
const MiniArt:=preload("res://scripts/core/minigame_art.gd")
const Fishing:=preload("res://scripts/core/fishing.gd")
var data:Dictionary={}
var page:=0
func setup(state:Dictionary,index:int)->void:data=state;page=index;queue_redraw()
func _ready()->void:mouse_filter=Control.MOUSE_FILTER_IGNORE;resized.connect(queue_redraw)
func _draw()->void:
	var r:=Fishing.read(data)
	var ids:=Fishing.FISH.keys()
	var row:=size.y/3.0
	for i in 3:
		var id:String=ids[page*3+i];var f:Dictionary=Fishing.FISH[id]
		var y:=row*i;var known:=Fishing.known(data,id)
		draw_rect(Rect2(2,y+3,size.x-4,maxf(1,row-6)),Color("#233b3e"))
		MiniArt.surface(self,Rect2(2,y+3,size.x-4,maxf(1,row-6)),"workbench.webp",Color(.45,.42,.38))
		draw_rect(Rect2(2,y+3,size.x-4,maxf(1,row-6)),Color("#bf9562"),false,1)
		var side:=minf(row-8,size.x*.36)
		var t:Texture2D=MiniArt.fish(id)
		draw_texture_rect(t,Rect2(6,y+(row-side)*.5,side,side),false,Color.WHITE if known else Color(0.1,0.13,0.14,1))
		var font:=ThemeDB.fallback_font;var fs:=clampi(int(row*.19),12,22)
		var x:=side+12
		draw_string(font,Vector2(x,y+row*.39),str(f.name) if known else "Undiscovered",HORIZONTAL_ALIGNMENT_LEFT,maxf(1,size.x-x-5),fs,Color("#f6dc9e"))
		draw_string(font,Vector2(x,y+row*.76),("%d held · %d caught" % [Fishing.count(data,id),int(r.journal.get(id,0))]) if known else str(f.rarity),HORIZONTAL_ALIGNMENT_LEFT,maxf(1,size.x-x-5),maxi(10,fs-3),Color("#d6e2dc"))
