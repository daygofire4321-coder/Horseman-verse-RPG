extends "res://scripts/blades/practice_stage.gd"
## Lerna's climactic two-against-one battlefield. Draws each ally
## independently and retains their canonical weapons throughout the battle.
const HYDRA := preload("res://assets/blades/practice/ch14_hydra.png")
const CLASH := preload("res://assets/blades/story/ch14_clash.webp")
const LERNA := preload("res://assets/blades/story/ch14_lerna.webp")
const BOND_TIME := 3.65
var battle: RefCounted
var last_actor := ""
var ally_actor := "calysta"
var hydra_cue := ""
var enemy_ratio := 1.0
var clover_ratio := 1.0
var calysta_ratio := 1.0
var hydra_hit := false
var hydra_fire := false
var hydra_motion:Dictionary={}
var hydra_regions:Dictionary={}
# Use the right side as a giant boss formation, not a normal sprite slot.
static func hydra_layout(stage_size:Vector2,extent:Vector2)->Rect2:
	var foot:=stage_size.y*.94
	var scale:=minf(stage_size.x*.69/maxf(1,extent.x),maxf(1,foot-10.0)/maxf(1,extent.y))
	var dims:=extent*scale
	return Rect2(Vector2(stage_size.x*.982-dims.x,foot-dims.y),dims)

func setup_hydra(state: RefCounted, cue: String) -> void:
	battle=state;last_actor=state.hydra_last_actor;hydra_cue=cue;ally_actor=state.hydra_ally_actor
	setup(ally_actor if Techniques.is_calysta(last_actor) else Techniques.DRAGON,Color("#83b6e5"),"guard" if cue=="guard_ally" else cue,true,state.target_hp>0,true)
	name="BladesHydraBattleStage"
	enemy_ratio=clampf(float(state.target_hp)/maxf(1.0,state.max_target_hp),0,1)
	clover_ratio=clampf(float(state.hp)/maxf(1.0,state.max_hp),0,1)
	calysta_ratio=clampf(float(state.hydra_ally_hp)/maxf(1.0,state.hydra_ally_max_hp),0,1)
	hydra_hit=state.last_counter>0
	hydra_fire=hydra_hit and (state.hydra_round-1)%3==0
	for key in ["windup","attack","recover"]:
		var path:String="res://assets/blades/practice/ch14_hydra_polish_"+str(key)+".png"
		if ResourceLoader.exists(path):
			var tex:Texture2D=load(path)
			hydra_motion[key]=tex
			var image:=tex.get_image()
			if image.is_compressed():image.decompress()
			hydra_regions[key]=Rect2(image.get_used_rect())
	if state.finished() and not state.success() and not cue.is_empty():
		audio_result = "defeat"

func _ready() -> void:
	if hydra_cue == "bond":
		var timeline := create_tween()
		_audio_at(timeline, .0, "magic_burst", "charge", .9, -5.0)
		_audio_at(timeline, .28, "dragon_wing", "fire", .85, -7.0)
		_audio_at(timeline, BOND_TIME*.47, "bond_launch", "blade", 1.0, -4.0)
		_audio_at(timeline, BOND_TIME*.73, "bond_boom", "impact", .92, -3.0)
		_audio_at(timeline, BOND_TIME*.83, "rubble", "", .9, -7.0)
		_audio_at(timeline, BOND_TIME*.93, "victory", "", 1.0, -8.0)
	else:
		_play_action_audio()
		if hydra_hit and not hydra_cue.is_empty():
			var counter_audio := create_tween()
			_audio_at(counter_audio, _cue_length(move) * .74, "dragon_breath" if hydra_fire else "heavy_hit", "fire" if hydra_fire else "impact", .8, -5.0)
	if reduced:
		elapsed=BOND_TIME if hydra_cue=="bond" else 5.0
		set_process(false)
	else:
		set_process(true)

func _meter(at:Vector2,width:float,ratio:float,tint:Color)->void:
	var r:=Rect2(at.x-width*.5,at.y,width,4)
	draw_rect(r.grow(1),Color("#161723"))
	draw_rect(r,Color("#4b4055"))
	draw_rect(Rect2(r.position,Vector2(r.size.x*ratio,r.size.y)),tint)

func _hero(who:String,home:Vector2,span:float,phase:Dictionary,frame:int,tint:Color=Color.WHITE)->void:
	var dragon:=who==Techniques.DRAGON
	var tex:Texture2D=DRAGON_BLADE if dragon else (JACKET_BLADE if who==Techniques.JACKET else CALYSTA_BLADE)
	var atlas:Texture2D=DRAGON_BLADE_ACTIONS if dragon else (JACKET_BLADE_ACTIONS if who==Techniques.JACKET else CALYSTA_BLADE_ACTIONS)
	var cell:=DRAGON_FRAME if dragon or who==Techniques.JACKET else FRAME_SIZE
	var w:=span*(1.34 if dragon else (1.22 if who==Techniques.JACKET else 1.0))
	var h:=w*(1.0 if reduced or frame>=0 else (1.0+sin(elapsed*3.1)*.012))
	var at:=home+Vector2(float(phase.get("step",0.0))*span*.75,-float(phase.get("lift",0.0))*span)
	_shadow(home,span,1.0)
	var dest:=Rect2(at-Vector2(w*.5,h*.985),Vector2(w,h))
	if frame>=0:
		draw_texture_rect_region(atlas,dest,Rect2(Vector2(cell.x*frame,0),cell),tint)
	else:
		draw_texture_rect(tex,dest,false,tint)

func _draw()->void:
	if battle==null or size.x<20 or size.y<20:return
	var base:=size.y*.94
	var unit:=minf(size.y*.48,size.x*.17)
	var clover_home:=Vector2(size.x*.24,base)
	var calysta_home:=Vector2(size.x*.10,base-unit*.16)
	var hydra_home:=Vector2(size.x*.67,base)
	var dim:=LERNA.get_size()
	var scale:=maxf(size.x/dim.x,size.y/dim.y)
	var visible:=size/scale
	draw_texture_rect_region(LERNA,Rect2(Vector2.ZERO,size),Rect2((dim-visible)*Vector2(.5,.68),visible))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.02,0.025,0.06,.18))
	var phase:=beat(fighter,move,elapsed,reduced)
	var p:float=phase.progress
	var impact:float=phase.contact
	var bond:=hydra_cue=="bond"
	var bp:=clampf(elapsed/BOND_TIME,0,1) if not reduced else 1.0
	var hydra_alpha:=1.0 if enemy_ratio>0 else (1.0-smoothstep(.75,.97,bp) if bond else 0.0)
	var hydra_texture:Texture2D=HYDRA
	var region:=Rect2(Vector2.ZERO,HYDRA.get_size())
	if hydra_hit and not reduced:
		var pose:="windup" if p>=.42 and p<.60 else ("attack" if p>=.60 and p<.78 else ("recover" if p>=.78 and p<.96 else ""))
		if hydra_motion.has(pose) and hydra_regions.has(pose):
			hydra_texture=hydra_motion[pose];region=hydra_regions[pose]
	var placement:=hydra_layout(size,region.size)
	var hydra_size:=placement.size
	hydra_home=Vector2(placement.get_center().x,base)
	# Telegraph pulses on the many mouths and head sweep.
	var quake:=sin(elapsed*32.0)*unit*.02*(1.0-p) if hydra_hit and not reduced else 0.0
	var bounce:=0.0 if reduced else sin(elapsed*2.3)*unit*.012
	if hydra_alpha>.01:
		_shadow(hydra_home,hydra_size.x*.68,hydra_alpha)
		draw_texture_rect_region(hydra_texture,Rect2(hydra_home-Vector2(hydra_size.x*.5+quake,hydra_size.y-bounce),hydra_size),region,Color(1,1,1,hydra_alpha))
	var stationary:Dictionary={"step":0.0,"lift":0.0}
	var clo_frame:=expanded_melee_frame(Techniques.DRAGON,move,p,reduced,true,int(DRAGON_BLADE_ACTIONS.get_width()/256)) if last_actor==Techniques.DRAGON else -1
	var cal_frame:=expanded_melee_frame(ally_actor,move,p,reduced,true,int(JACKET_BLADE_ACTIONS.get_width()/256)) if Techniques.is_calysta(last_actor) else -1
	if clo_frame<0 and not reduced and fposmod(elapsed,1.2)>.6:clo_frame=4
	if cal_frame<0 and not reduced and fposmod(elapsed,1.1)>.55:cal_frame=4
	if bond:
		var sweep:=MoveFX.bond_progress(bp,Techniques.DRAGON,"clover_calysta")*.9
		var cp:Dictionary={"step":sweep,"lift":.24*sin(bp*PI)}
		var lp:Dictionary={"step":sweep*1.6,"lift":.30*sin(bp*PI)}
		_hero(ally_actor,calysta_home,unit,lp,1)
		_hero(Techniques.DRAGON,clover_home,unit,cp,5)
	else:
		var clo_loc:=clover_home
		var cal_loc:=calysta_home
		if hydra_cue=="guard_ally" and not reduced:
			var intercept:=MoveFX.pulse(p,.03,.25,.65,.96)
			if last_actor==Techniques.DRAGON:clo_loc=clover_home.lerp(calysta_home+Vector2(unit*.24,0),intercept)
			elif Techniques.is_calysta(last_actor):cal_loc=calysta_home.lerp(clover_home+Vector2(unit*.24,0),intercept)
		_hero(ally_actor,cal_loc,unit,phase if Techniques.is_calysta(last_actor) else stationary,cal_frame)
		_hero(Techniques.DRAGON,clo_loc,unit,phase if last_actor==Techniques.DRAGON else stationary,clo_frame)
	var target:=hydra_home-Vector2(unit*.10,hydra_size.y*.48)
	if not bond and p<1.0:
		var actor_home:=calysta_home if Techniques.is_calysta(last_actor) else clover_home
		if hydra_cue=="guard_ally" and not reduced:
			var protected:=clover_home if Techniques.is_calysta(last_actor) else calysta_home
			MoveFX.shield(self,protected+Vector2(unit*.24,-unit*.42),unit,p,MoveFX.color(last_actor),"parry")
		else:MoveFX.effect(self,last_actor,move,actor_home,target,unit,p,int(battle.last_damage),reduced)
		if move in ["phoenix_shelter","jacket_phoenix_aegis"]:_phoenix_wings(actor_home,unit,p,impact)
		if not Techniques.definition(hydra_cue).is_empty():
			_technique_fx(hydra_cue,actor_home,target,unit,p,impact)
		elif cue_kind(move)=="strike": _strike(actor_home,target,unit,p,impact,Techniques.is_calysta(last_actor))
		elif cue_kind(move)=="guard" and hydra_cue!="guard_ally": _guard(actor_home,unit,p,impact,Techniques.is_calysta(last_actor))
		elif hydra_cue=="activate": _activation(actor_home,unit,p,impact,Techniques.is_calysta(last_actor))
		if hydra_hit and p>.58 and p<.94:
			var hit:=sin(smoothstep(.58,.94,p)*PI)
			_crescent(clover_home-Vector2(0,unit*.44),unit*.32,-2.5,1.5,unit*.12,Color("#324f26"),Color("#caff63"),hit if hydra_fire else hit*.45)
			if hydra_fire:
				_rays(calysta_home-Vector2(0,unit*.43),unit*.37,8,-2.3,3.4,p,Color("#a9ff4d"),hit)
	if bond:
		MoveFX.bond(self,"clover_calysta",{Techniques.DRAGON:clover_home,ally_actor:calysta_home},[Techniques.DRAGON,ally_actor],target,unit,bp,reduced)
		var charge:=smoothstep(.02,.20,bp)*(1.0-smoothstep(.35,.50,bp))
		_flames(clover_home,unit*.90,bp*8,charge)
		_rays(calysta_home-Vector2(0,unit*.40),unit*.48,14,-3,6,bp,GOLD,charge)
		var cut:=smoothstep(.47,.69,bp)*(1.0-smoothstep(.82,.97,bp))
		_crescent(target,unit*.77,-3.0,1.8,unit*.19,FIRE_CORE,Color("#51b6ff"),cut)
		_crescent(target,unit*.70,-1.7,3.2,unit*.18,GOLD,IVORY,cut)
		# Full cinematic illustration, not a background with duplicate cast.
		var art_alpha:=smoothstep(.08,.18,bp)*(1.0-smoothstep(.32,.44,bp))
		if art_alpha>.01:
			var ar:=CLASH.get_size()
			var af:=minf(size.x/ar.x,size.y/ar.y)
			var asz:=ar*af
			draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,art_alpha*.65))
			draw_texture_rect(CLASH,Rect2((size-asz)*.5,asz),false,Color(1,1,1,art_alpha))
		var flash:=smoothstep(.68,.74,bp)*(1.0-smoothstep(.78,.89,bp))
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,1,.9,flash*.35))
		return
	if not reduced and not hydra_cue.is_empty() and not bond:
		_floating_hit(target,int(battle.last_damage),unit,p,Color("#ffdf9b"),MoveFX.contact_at(move))
		_floating_hit(clover_home-Vector2(0,unit*.65),int(battle.hydra_last_counter),unit,p,Color("#ff9090"),.68)
		_floating_hit(calysta_home-Vector2(0,unit*.65),int(battle.hydra_last_ally_counter),unit,p,Color("#ff9090"),.68)
		if battle.last_damage>0:_impact_echo(target,unit,p,Color("#ffdf9b"))
	if p>=1.0:
		_meter(clover_home-Vector2(0,unit*.91),unit*.48,clover_ratio,Color("#84bbef"))
		_meter(calysta_home-Vector2(0,unit*.87),unit*.42,calysta_ratio,Color("#f4cb6b"))
		_meter(Vector2(hydra_home.x,maxf(4.0,base-hydra_size.y-6.0)),hydra_size.x*.49,enemy_ratio,Color("#e88373"))
	draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Color("#846549"),false)
