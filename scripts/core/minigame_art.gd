extends RefCounted
## All workshop illustrations are decorative. Draw geometry and hitboxes remain
## defined by the minigame, independently of asset dimensions or import state.
const ROOT:="res://assets/love_beyond/minigames/"
static var cache:Dictionary={}
static func texture(file:String)->Texture2D:
	var path:=ROOT+file
	if not cache.has(path):
		cache[path]=load(path) if ResourceLoader.exists(path,"Texture2D") else null
	return cache[path] as Texture2D
static func ingredient(id:String)->Texture2D:
	var tex:=texture("ingredient_"+id+".png")
	if tex!=null:return tex
	var path:="res://assets/love_beyond/garden/"+id+".svg"
	return load(path) if ResourceLoader.exists(path,"Texture2D") else null
static func surface(canvas:CanvasItem,r:Rect2,file:String,tint:=Color.WHITE)->bool:
	var tex:=texture(file)
	if tex==null:return false
	canvas.draw_texture_rect(tex,r,false,tint)
	return true

static func fish(id:String)->Texture2D:
	var tex:=texture("fish_"+id+".png")
	if tex!=null:return tex
	var path:="res://assets/love_beyond/fishing/"+id+".svg"
	return load(path) if ResourceLoader.exists(path,"Texture2D") else null
