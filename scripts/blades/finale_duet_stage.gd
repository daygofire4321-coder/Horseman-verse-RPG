extends "res://scripts/blades/practice_stage.gd"
## Chapter 23's two-versus-one stage. No Hydra or Bond logic enters this fight.
var battle:RefCounted
var background:Texture2D
var cue:=""
var armor_before:Texture2D
var enemy_idle:Texture2D
var enemy_windup:Texture2D
var enemy_attack:Texture2D
var calysta_idle:Texture2D
var calysta_actions:Texture2D
var calysta_motion:Texture2D
func setup_finale(state:RefCounted,action:String,scenery:Texture2D)->void:
	battle=state;cue=action;background=scenery
	var actor:=str(state.hydra_last_actor) if not str(state.hydra_last_actor).is_empty() else Techniques.DRAGON
	setup(actor,Color("#ff766d"),"guard" if action=="guard_ally" else action,actor==Techniques.EXCALIBUR or state.active_turns>0,true,true)
	name="BladesFinaleDuetStage"
	# Canon: the helmet does not fully fall off until Clover is buried
	# and Calysta lands her later strike. The duel only cracks its protection.
	var key:="mordred_berserker"
	var root:="res://assets/blades/practice/"
	enemy_idle=load(root+key+".png")
	enemy_windup=load(root+key+"_windup.png")
	enemy_attack=load(root+key+"_attack.png")
	if state.enemy_helmet_broke:armor_before=load(root+"mordred_berserker.png")
	calysta_idle=load(root+"calysta_excalibur.png")
	calysta_actions=load(root+"calysta_excalibur_action_atlas.png")
	if ResourceLoader.exists(root+"calysta_excalibur_motion_atlas.png"):calysta_motion=load(root+"calysta_excalibur_motion_atlas.png")
func _meter(at:Vector2,width:float,ratio:float,tint:Color)->void:
	var r:=Rect2(at.x-width*.5,at.y,width,4)
	draw_rect(r.grow(1),Color("#161723"));draw_rect(r,Color("#4b4055"));draw_rect(Rect2(r.position,Vector2(width*ratio,4)),tint)
func _ally(who:String,at:Vector2,unit:float,phase:Dictionary,frame:int)->void:
	var gold:=who==Techniques.EXCALIBUR
	var tex:Texture2D=calysta_idle if gold else DRAGON_BLADE
	var sheet:Texture2D=calysta_actions if gold else DRAGON_BLADE_ACTIONS
	if gold and frame>=0 and calysta_motion!=null:
		var mframe:=motion_frame_at(move,float(phase.progress),reduced)
		if mframe>=0:sheet=calysta_motion;frame=mframe
	var w:=unit*(1.22 if gold else 1.34)
	var loc:=at+Vector2(float(phase.step)*unit*.65,-float(phase.lift)*unit)
	var dest:=Rect2(loc-Vector2(w*.5,w*.985),Vector2.ONE*w)
	_shadow(at,unit,1.0)
	if frame>=0:draw_texture_rect_region(sheet,dest,Rect2(Vector2(frame*256,0),DRAGON_FRAME))
	else:draw_texture_rect(tex,dest,false)
func _draw()->void:
	if battle==null or size.x<20 or size.y<20:return
	if background!=null:
		var dim:=background.get_size()
		var scale:=maxf(size.x/dim.x,size.y/dim.y)
		var visible:=size/scale
		draw_texture_rect_region(background,Rect2(Vector2.ZERO,size),Rect2((dim-visible)*Vector2(.5,.68),visible))
	else:draw_rect(Rect2(Vector2.ZERO,size),Color("#373345"))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,.18))
	var base:=size.y*.94
	var unit:=minf(size.y*.72,size.x*.27)
	var clover:=Vector2(size.x*.34,base)
	var calysta:=Vector2(size.x*.14,base-unit*.13)
	var foe:=Vector2(size.x*.76,base)
	var phase:=beat(fighter,move,elapsed,reduced)
	var p:float=phase.progress
	var contact:float=phase.contact
	var still:Dictionary={"step":0.0,"lift":0.0,"progress":1.0}
	var actor:=str(battle.hydra_last_actor)
	var foe_tex:=enemy_idle
	if armor_before!=null and not reduced and p<.58:foe_tex=armor_before
	elif not battle.finale_last_spell.is_empty() and p<1 and p>.52:foe_tex=enemy_windup if p<.68 or battle.finale_last_spell.scope=="none" else enemy_attack
	if foe_tex!=null:
		var dim:=foe_tex.get_size()
		var factor:=minf(size.x*.43/dim.x,(base-5)/dim.y)
		var dims:=dim*factor
		_shadow(foe,dims.x*.64,1)
		draw_texture_rect(foe_tex,Rect2(foe-Vector2(dims.x*.5,dims.y),dims),false)
		if battle.enemy_helmet:_diamond(foe-Vector2(0,dims.y+7),unit*.045,Color("#f8d8a1"))
		if p>=1 or reduced:_meter(foe-Vector2(0,dims.y+3),dims.x*.55,float(battle.target_hp)/battle.max_target_hp,Color("#eb7879"))
	_ally(Techniques.EXCALIBUR,calysta,unit,phase if actor==Techniques.EXCALIBUR else still,frame_at(move,p,reduced) if actor==Techniques.EXCALIBUR else -1)
	_ally(Techniques.DRAGON,clover,unit,phase if actor==Techniques.DRAGON else still,expanded_melee_frame(Techniques.DRAGON,move,p,reduced,true,int(DRAGON_BLADE_ACTIONS.get_width()/256)) if actor==Techniques.DRAGON else -1)
	var spot:=foe-Vector2(0,unit*.48)
	if p<1:
		var origin:=calysta if actor==Techniques.EXCALIBUR else clover
		MoveFX.effect(self,actor,move,origin,spot,unit,p,int(battle.last_damage),reduced)
		if move=="excalibur_shelter":_phoenix_wings(origin,unit,p,contact)
		if move=="excalibur_radiance":_radiant_wave(origin,spot,unit,unit,p,contact)
		elif not Techniques.definition(move).is_empty():_technique_fx(move,origin,spot,unit,p,contact)
		elif cue_kind(move)=="strike":_strike(origin,spot,unit,p,contact,actor==Techniques.EXCALIBUR)
		elif cue_kind(move)=="guard":_guard(origin,unit,p,contact,actor==Techniques.EXCALIBUR)
		elif move=="activate":_activation(origin,unit,p,contact,false)
		if battle.enemy_helmet_broke and p>=.57:_helmet_burst(foe-Vector2(0,unit*.90),unit,p,.57)
		var enemy_phase:=smoothstep(.53,.73,p)*(1-smoothstep(.85,.99,p))
		if battle.finale_last_spell.get("id","")=="clarent_crimson_cataclysm":
			var primary:=clover if battle.hydra_last_counter>=battle.hydra_last_ally_counter else calysta
			_crimson_wave(foe,primary-Vector2(0,unit*.44),unit,unit,clampf((p-.45)/.55,0,1),-1.0)
		else:
			if battle.hydra_last_counter>0:_rays(clover-Vector2(0,unit*.38),unit*.43,10,-PI,TAU,p,Color("#ff4c5d"),enemy_phase)
			if battle.hydra_last_ally_counter>0:_rays(calysta-Vector2(0,unit*.38),unit*.43,10,-PI,TAU,p,Color("#ff4c5d"),enemy_phase)
	if not reduced and not cue.is_empty():
		_floating_hit(spot,int(battle.last_damage),unit,p,Color("#ffe4a9"),MoveFX.contact_at(move))
		_floating_hit(clover-Vector2(0,unit*.65),int(battle.hydra_last_counter),unit,p,Color("#ff9090"),.68)
		_floating_hit(calysta-Vector2(0,unit*.65),int(battle.hydra_last_ally_counter),unit,p,Color("#ff9090"),.68)
		if battle.last_damage>0:_impact_echo(spot,unit,p,Color("#ffdf9b"))
	if p>=1 or reduced:
		_meter(clover-Vector2(0,unit*.98),unit*.47,float(battle.hp)/battle.max_hp,Color("#91c4ff"))
		_meter(calysta-Vector2(0,unit*.95),unit*.47,float(battle.hydra_ally_hp)/battle.hydra_ally_max_hp,Color("#f8cd64"))
