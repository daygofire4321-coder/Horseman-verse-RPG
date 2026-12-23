extends RefCounted
## Renderer joins independent authored parts at normalized connection points,
## rather than baking every combination. The same sculpture is rendered in
## previews, the work surface, the collection and the decorated cave.
const Shape:=preload("res://scripts/core/figurine_shape.gd")
const ROOT:="res://assets/love_beyond/figurines/"
static var _textures:Dictionary={}
const CACHE_LIMIT:=64

static func texture(id:String,material:String)->Texture2D:
	if id.is_empty() or not Shape.catalog().has(id):return null
	var key:=id+"/"+material
	if _textures.has(key):return _textures[key] as Texture2D
	var path:=ROOT+id+".png"
	if not ResourceLoader.exists(path,"Texture2D"):return null
	var tex:=load(path) as Texture2D
	if material in ["stone","metal"]:
		var image:=tex.get_image()
		if image!=null and not image.is_empty():
			if image.is_compressed():image.decompress()
			image.adjust_bcs(.90 if material=="stone" else 1.08,1.02 if material=="stone" else 1.40,0.0)
			tex=ImageTexture.create_from_image(image)
	if _textures.size()>=CACHE_LIMIT:_textures.erase(_textures.keys()[0])
	_textures[key]=tex
	return tex

static func volume_texture(design:Dictionary)->Texture2D:
	var bytes:=str(design.get("sprite_png",""))
	if bytes.is_empty() or bytes.length()>175000:return null
	var key:="volume/"+bytes
	if _textures.has(key):return _textures[key]
	var image:=Image.new()
	if image.load_png_from_buffer(Marshalls.base64_to_raw(bytes))!=OK or image.get_size()!=Vector2i(192,192):return null
	var tex:=ImageTexture.create_from_image(image)
	if _textures.size()>=CACHE_LIMIT:_textures.erase(_textures.keys()[0])
	_textures[key]=tex
	return tex

static func render(canvas:CanvasItem,design:Dictionary,rect:Rect2)->void:
	var side:=minf(rect.size.x,rect.size.y)
	if side<=0:return
	var area:=Rect2(rect.get_center()-Vector2(side,side)*.5,Vector2(side,side))
	var captured:=volume_texture(design)
	if captured!=null:
		canvas.draw_texture_rect(captured,area,false);return
	var material:=str(design.get("material","wood"))
	var tint:=Color("#aabcc6") if material=="stone" else (Color("#e4ecfa") if material=="metal" else Color.WHITE)
	for row:Dictionary in Shape.layout(design):
		var tex:=texture(str(row.id),material)
		var r:Rect2=row.rect
		if tex!=null:canvas.draw_texture_rect(tex,Rect2(area.position+r.position*side,r.size*side),false,tint)
