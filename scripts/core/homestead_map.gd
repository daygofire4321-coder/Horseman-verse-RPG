extends Control
## Clickable map over the real progression artwork. Markers are cosmetic
## navigation only; existing minigame callbacks still enforce all unlocks.
const GOLD:=Color("#f4d69a")
const INK:=Color("#18202d")
var art:Texture2D
var entries:Array=[]
var pins:Array[Button]=[]
var image_rect:=Rect2()
func configure(texture:Texture2D,routes:Array)->void:
	art=texture
	entries=routes.duplicate()
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	for i in entries.size():
		var entry:Dictionary=entries[i]
		var b:=Button.new()
		b.name="HomesteadPin_"+str(entry.id)
		b.tooltip_text=str(entry.label)+" — "+str(entry.get("hint",""))
		b.focus_mode=Control.FOCUS_ALL
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_color_override("font_color",GOLD)
		b.add_theme_color_override("font_hover_color",Color.WHITE)
		b.add_theme_color_override("font_pressed_color",Color.WHITE)
		b.add_theme_stylebox_override("normal",_skin(Color(INK,.91),GOLD))
		b.add_theme_stylebox_override("hover",_skin(Color("#344252"),Color.WHITE))
		b.add_theme_stylebox_override("pressed",_skin(Color("#705237"),GOLD))
		b.disabled=bool(entry.get("disabled",false))
		var action:Callable=entry.get("action",Callable())
		if action.is_valid():b.pressed.connect(action)
		add_child(b);pins.append(b)
	resized.connect(_fit)
	_fit()
func _skin(color:Color,edge:Color)->StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=color;box.border_color=edge;box.set_border_width_all(2)
	box.set_corner_radius_all(10);box.shadow_color=Color(0,0,0,.45);box.shadow_size=4
	box.content_margin_left=4;box.content_margin_right=4;box.content_margin_top=3;box.content_margin_bottom=3
	return box
func _fit()->void:
	var width:=minf(size.x,size.y*16.0/9.0)
	var extent:=Vector2(width,width*9.0/16.0)
	image_rect=Rect2((size-extent)*.5,extent)
	var wide:=width>=420
	for i in pins.size():
		var b:=pins[i]
		var entry:Dictionary=entries[i]
		var text:=str(i+1)+(" "+str(entry.short) if wide else "")
		b.text=text
		b.add_theme_font_size_override("font_size",(15 if width>=620 else 12) if wide else 14)
		var span:=Vector2(clampf(width*.175,74,144) if wide else clampf(width*.105,28,38),clampf(width*.065,30,44))
		# No labels overlap on narrow displays: numbered pins pair with the
		# numbered destination list. Coordinates are stable across art stages.
		var center:=image_rect.position+Vector2(entry.anchor)*image_rect.size
		b.size=span
		b.position=(center-span*.5).clamp(image_rect.position,image_rect.end-span)
	queue_redraw()
func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	if art!=null:draw_texture_rect(art,image_rect,false)
	draw_rect(image_rect,GOLD,false,2)
