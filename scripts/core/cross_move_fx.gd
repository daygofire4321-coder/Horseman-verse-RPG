extends Node2D
## Reuse existing art-driven combat effects at the shared battlefield positions.
const BladesFX:=preload("res://scripts/blades/combat_fx.gd")
const LoveBurst:=preload("res://scripts/core/combat_move_burst.gd")
var who:=""
var move_id:=""
var origin:=Vector2.ZERO
var destinations:Array[Vector2]=[]
var powered:=false
var amount:=0
var s:=1.0
var progress:=0.0:
	set(value):
		progress=value
		queue_redraw()

func _draw()->void:
	for target in destinations:
		BladesFX.effect(self,who,move_id,origin,target,s,progress,amount,false,powered)

static func _love_style(id:String)->String:
	if id.contains("ice") or id.contains("obsidian"):return "ice"
	if id.contains("flame") or id.contains("fire"):return "ember"
	if id.contains("heal") or id.contains("mercy"):return "heal"
	if id.contains("ward") or id.contains("guard"):return "ward"
	if id.contains("arrow") or id.contains("volley"):return "arrow"
	if id.contains("gravity"):return "gravity"
	if id.contains("scythe") or id.contains("cut") or id.contains("cleave"):return "scythe"
	if id.contains("sling"):return "sling"
	if id.contains("hammer"):return "hammer"
	return "heavy"

static func play(parent:Control,u:Dictionary,id:String,from:Vector2,targets:Array[Vector2],scale:float,damage:int)->void:
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):return
	if targets.is_empty():targets=[from]
	if u.source=="blades":
		var fx:=Node2D.new()
		fx.set_script(load("res://scripts/core/cross_move_fx.gd"))
		fx.who=str(u.id);fx.move_id=id;fx.origin=from;fx.destinations=targets;fx.powered=int(u.active)>0;fx.amount=damage;fx.s=clampf(scale,.65,1.5)
		fx.z_index=15
		parent.add_child(fx)
		var tween:=fx.create_tween();tween.tween_property(fx,"progress",1.0,.48);tween.tween_callback(fx.queue_free)
	else:
		var style:=_love_style(id)
		var tint:=Color("#83bbf5") if style in ["ice","gravity"] else (Color("#f6a071") if style=="ember" else Color("#f7da90"))
		for target in targets:
			var burst:=LoveBurst.new()
			burst.configure(style,tint);burst.position=target;burst.scale=Vector2.ONE*clampf(scale,.7,1.6);burst.z_index=15
			parent.add_child(burst)
			var tween:=burst.create_tween();tween.tween_property(burst,"motion",1.0,.44);tween.tween_callback(burst.queue_free)
