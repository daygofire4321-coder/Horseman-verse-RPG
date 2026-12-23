extends RefCounted
## The same normalized layout drives the finished sculpture and its
## actual alpha-derived carving outline. No guessed or generic creature mask.
const Store:=preload("res://scripts/core/content_store.gd")
const ROOT:="res://assets/love_beyond/figurines/"
const GRID:=28
static var _parts:Dictionary={}
static var _sources:Dictionary={}
static var _masks:Dictionary={}

static func catalog()->Dictionary:
	if _parts.is_empty():
		for p:Dictionary in Store.read_dictionary("res://data/figurines/parts.json").get("parts",[]):_parts[p.id]=p
	return _parts

static func source(id:String)->Image:
	if not catalog().has(id):return null
	if _sources.has(id):return _sources[id] as Image
	var path:=ROOT+id+".png"
	if not ResourceLoader.exists(path,"Texture2D"):return null
	var tex:=load(path) as Texture2D
	var im:=tex.get_image()
	if im==null or im.is_empty():return null
	if im.is_compressed():im.decompress()
	if _sources.size()>=32:_sources.erase(_sources.keys()[0])
	_sources[id]=im
	return im

static func _vec(v:Variant,fallback:Vector2)->Vector2:
	return Vector2(float(v[0]),float(v[1])) if v is Array and v.size()==2 else fallback
static func _rect(id:String,anchor:Vector2,attach:Vector2,limit:Vector2)->Rect2:
	var im:=source(id)
	if im==null:return Rect2()
	var size:=Vector2(im.get_size())*minf(limit.x/im.get_width(),limit.y/im.get_height())
	return Rect2(anchor-size*attach,size)
static func _at(r:Rect2,p:Vector2)->Vector2:return r.position+r.size*p

static func layout(design:Dictionary)->Array:
	var body_id:=str(design.get("body",""));var head_id:=str(design.get("head",""))
	if source(body_id)==null or source(head_id)==null:return []
	var info:Dictionary=catalog()[body_id]
	var brect:=_rect(body_id,Vector2(.47,.86),Vector2(.5,1),Vector2(.50,.48))
	var neck:=_at(brect,_vec(info.get("neck",[]),Vector2(.22,.05)))+Vector2(0,brect.size.y*.035)
	var hinfo:Dictionary=catalog()[head_id]
	var hrect:=_rect(head_id,neck,_vec(hinfo.get("attach",[]),Vector2(.6,.97)),Vector2(.31,.31))
	var result:Array=[]
	var tail_id:=str(design.get("tail",""))
	if source(tail_id)!=null:
		var target:=_at(brect,_vec(info.get("tail",[]),Vector2(.87,.5)))-Vector2(brect.size.x*.03,0)
		var width:=.18 if tail_id in ["tail_rabbit","tail_bear","tail_lynx","tail_goat","tail_deer"] else .36
		result.append({"id":tail_id,"rect":_rect(tail_id,target,_vec(catalog()[tail_id].get("attach",[]),Vector2(.07,.7)),Vector2(width,.40))})
	var wing_id:=str(design.get("wings",""))
	if source(wing_id)!=null:
		result.append({"id":wing_id,"rect":_rect(wing_id,_at(brect,_vec(info.get("wing",[]),Vector2(.55,.4))),
			_vec(catalog()[wing_id].get("attach",[]),Vector2(.07,.87)),Vector2(.40,.45))})
	result.append({"id":body_id,"rect":brect})
	var horn_id:=str(design.get("horns",""))
	if source(horn_id)!=null:
		result.append({"id":horn_id,"rect":_rect(horn_id,_at(hrect,_vec(hinfo.get("horn_anchor",[]),Vector2(.61,.20))),
			_vec(catalog()[horn_id].get("attach",[]),Vector2(.53,.94)),Vector2(.27,.21))})
	result.append({"id":head_id,"rect":hrect})
	# Every combination fits inside the work block, including tall antlers.
	var bounds:=brect
	for row:Dictionary in result:bounds=bounds.merge(row.rect)
	var factor:=minf(.84/bounds.size.x,.82/bounds.size.y)
	var extent:=bounds.size*factor
	var origin:=Vector2(.5-extent.x*.5,.91-extent.y)
	for row:Dictionary in result:
		var old:Rect2=row.rect
		row.rect=Rect2(origin+(old.position-bounds.position)*factor,old.size*factor)
	return result

static func target(design:Dictionary)->Array[int]:
	var key:=""
	for slot in ["head","body","tail","wings","horns"]:key+=str(design.get(slot,""))+"|"
	if _masks.has(key):
		var copy:Array[int]=[];copy.assign(_masks[key]);return copy
	var plan:=layout(design)
	var cells:Array[int]=[]
	if plan.is_empty():return cells
	for row:Dictionary in plan:row["image"]=source(str(row.id))
	# Nine samples per grid cell keep whiskers, crests and tapered wing tips
	# while preserving the underlying material when the chisel passes over.
	for y in range(GRID):
		for x in range(GRID):
			var cell:=Rect2(Vector2(x,y)/GRID,Vector2.ONE/GRID)
			var inside:=false
			for row:Dictionary in plan:
				var r:Rect2=row.rect
				if not r.intersects(cell):continue
				var im:Image=row.image
				for sy in [0.14,0.5,0.86]:
					for sx in [0.14,0.5,0.86]:
						var p:=cell.position+cell.size*Vector2(sx,sy)
						if not r.has_point(p):continue
						var uv:Vector2=(p-r.position)/r.size
						var px:=clampi(int(uv.x*im.get_width()),0,im.get_width()-1)
						var py:=clampi(int(uv.y*im.get_height()),0,im.get_height()-1)
						if im.get_pixel(px,py).a>.18:
							inside=true;break
					if inside:break
				if inside:break
			if inside:cells.append(y*GRID+x)
	if _masks.size()>=24:_masks.erase(_masks.keys()[0])
	_masks[key]=cells.duplicate()
	return cells

static func allowed(design:Dictionary,step:int)->Array[int]:
	var figure:=target(design)
	if step in [1,2]:return figure
	var result:Array[int]=[]
	if step!=0 or figure.is_empty():return result
	var keep:Dictionary={}
	for id:int in figure:keep[id]=true
	for i in range(GRID*GRID):
		if not keep.has(i):result.append(i)
	return result

const SURFACE_SIZE:=224 # 8 samples per each of the 28 carving cells.
static var _alpha_maps:Dictionary={}
static var _outline_textures:Dictionary={}

static func _key(design:Dictionary)->String:
	return "|".join([str(design.get("head","")),str(design.get("body","")),str(design.get("tail","")),str(design.get("wings","")),str(design.get("horns",""))])

static func alpha_map(design:Dictionary)->Image:
	var key:=_key(design)
	if _alpha_maps.has(key):return _alpha_maps[key] as Image
	var output:=Image.create_empty(SURFACE_SIZE,SURFACE_SIZE,false,Image.FORMAT_RGBA8)
	output.fill(Color(0,0,0,0))
	for row:Dictionary in layout(design):
		var im:=source(str(row.id)).duplicate() as Image
		im.convert(Image.FORMAT_RGBA8)
		var r:Rect2=row.rect
		var at:=Vector2i(roundi(r.position.x*SURFACE_SIZE),roundi(r.position.y*SURFACE_SIZE))
		var extent:=Vector2i(maxi(1,roundi(r.size.x*SURFACE_SIZE)),maxi(1,roundi(r.size.y*SURFACE_SIZE)))
		im.resize(extent.x,extent.y,Image.INTERPOLATE_BILINEAR)
		output.blend_rect(im,Rect2i(Vector2i.ZERO,extent),at)
	if _alpha_maps.size()>=12:_alpha_maps.erase(_alpha_maps.keys()[0])
	_alpha_maps[key]=output
	return output

static func outline_texture(design:Dictionary)->Texture2D:
	var key:=_key(design)
	if _outline_textures.has(key):return _outline_textures[key] as Texture2D
	var alpha:=alpha_map(design)
	var outline:=Image.create_empty(SURFACE_SIZE,SURFACE_SIZE,false,Image.FORMAT_RGBA8)
	outline.fill(Color(0,0,0,0))
	for y in range(1,SURFACE_SIZE-1):
		for x in range(1,SURFACE_SIZE-1):
			if alpha.get_pixel(x,y).a<.18:continue
			if alpha.get_pixel(x-1,y).a<.18 or alpha.get_pixel(x+1,y).a<.18 or alpha.get_pixel(x,y-1).a<.18 or alpha.get_pixel(x,y+1).a<.18:
				outline.set_pixel(x,y,Color("#fff4cc"))
				outline.set_pixel(x-1,y,Color(.99,.92,.70,.7))
				outline.set_pixel(x,y-1,Color(.99,.92,.70,.7))
	var texture:=ImageTexture.create_from_image(outline)
	if _outline_textures.size()>=12:_outline_textures.erase(_outline_textures.keys()[0])
	_outline_textures[key]=texture
	return texture

static func surface_overlay(design:Dictionary,remaining:Dictionary,rough:Color,step:int)->Texture2D:
	var alpha:=alpha_map(design)
	var output:=Image.create_empty(SURFACE_SIZE,SURFACE_SIZE,false,Image.FORMAT_RGBA8)
	output.fill(Color(0,0,0,0))
	for key in remaining:
		var cell:=int(key)
		var x0:=(cell%GRID)*8
		var y0:=floori(float(cell)/GRID)*8
		for y in range(y0,y0+8):
			for x in range(x0,x0+8):
				var a:=alpha.get_pixel(x,y).a
				if a<.04:continue
				var color:=rough
				if step==1 and (x+y*2)%11<2:color=color.lightened(.24)
				color.a=rough.a*a
				output.set_pixel(x,y,color)
	return ImageTexture.create_from_image(output)
