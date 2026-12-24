extends Control
## Decorative, non-interactive stage atmosphere. No text pacing, input,
## campaign or save effects. Still mode does not instantiate particles.
var time:=0.0
var accumulator:=0.0
var intensity:=0.0
var tint:=Color.WHITE
var drift_up:=true
static func ambient_style(page:Dictionary)->Dictionary:
	var location:=str(page.get("location","")).to_lower()
	var art:=str(page.get("art","")).to_lower()
	var context:=location+" "+art
	if context.contains("ruin") or context.contains("rubble") or context.contains("collapse") or context.contains("crimson") or context.contains("comet"):
		return {"intensity":.48,"color":Color("#ecad9e"),"up":true}
	if context.contains("glass") or context.contains("avalon") or context.contains("dream") or context.contains("castle") or context.contains("fae"):
		return {"intensity":.38,"color":Color("#d9c0ff"),"up":true}
	if bool(page.get("art_has_lead",false)) and (context.contains("clash") or context.contains("battle") or context.contains("duel") or context.contains("combat")):
		return {"intensity":.38,"color":Color("#f3d3a9"),"up":true}
	return {"intensity":0.0,"color":Color.WHITE,"up":false}

func configure(style:Dictionary)->void:
	intensity=float(style.get("intensity",0))
	tint=style.get("color",Color.WHITE)
	drift_up=bool(style.get("up",true))
	name="BladesStoryAtmosphere"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(intensity>0 and not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)))
func _process(delta:float)->void:
	time+=delta;accumulator+=delta
	if accumulator>=1.0/24.0:
		accumulator=0;queue_redraw()
func _draw()->void:
	if intensity<=0 or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)) or size.x<20 or size.y<20:return
	# Faint, deterministic motes drawn only behind the dialogue panel.
	var area_scale:=clampf(minf(size.x,size.y)/430.0,.5,1.45)
	for i in range(13):
		var seed:=float(i)*2.399
		var x:=fposmod(float(i)*.618+sin(time*.16+seed)*.035,1.0)*size.x
		var y_fraction:=fposmod(float(i)*.237+time*(.018+.007*sin(seed))*(-1 if drift_up else 1),1.0)
		var strength:=intensity*(.25+.34*absf(sin(time*.8+seed)))*sin(y_fraction*PI)
		var at:=Vector2(x,size.y*y_fraction)
		draw_circle(at,area_scale*(1.2+absf(sin(seed))*1.4),Color(tint,strength))
		draw_circle(at,area_scale*4.3,Color(tint,strength*.11))

static func reveal(picture:TextureRect,changed:bool,cinematic:bool)->void:
	if picture==null or not changed or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):return
	# A short dissolve that never delays the story or takes input.
	picture.modulate.a=.63 if cinematic else .80
	var anim:=picture.create_tween()
	anim.tween_property(picture,"modulate:a",1.0,.27 if cinematic else .19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if cinematic:
		picture.pivot_offset=picture.size*.5
		picture.scale=Vector2(.975,.975)
		anim.parallel().tween_property(picture,"scale",Vector2.ONE,.41).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
