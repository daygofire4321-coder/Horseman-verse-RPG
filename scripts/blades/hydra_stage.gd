extends "res://scripts/blades/practice_stage.gd"
## Lerna's climactic two-against-one battlefield. Draws each ally
## independently and retains their canonical weapons throughout the battle.
const HYDRA := preload("res://assets/blades/practice/ch14_hydra.png")
const CLASH := preload("res://assets/blades/story/ch14_clash.webp")
const LERNA := preload("res://assets/blades/story/ch14_lerna.webp")
const BOND_TIME := 2.4
var battle: RefCounted
var last_actor := ""
var ally_actor := "calysta"
var hydra_cue := ""
var enemy_ratio := 1.0
var clover_ratio := 1.0
var calysta_ratio := 1.0
var hydra_hit := false
var hydra_fire := false

func setup_hydra(state: RefCounted, cue: String) -> void:
	battle=state;last_actor=state.hydra_last_actor;hydra_cue=cue;ally_actor=state.hydra_ally_actor
	setup(ally_actor if Techniques.is_calysta(last_actor) else Techniques.DRAGON,Color("#83b6e5"),"guard" if cue=="guard_ally" else cue,true,state.target_hp>0,true)
	name="BladesHydraBattleStage"
	enemy_ratio=clampf(float(state.target_hp)/maxf(1.0,state.max_target_hp),0,1)
	clover_ratio=clampf(float(state.hp)/maxf(1.0,state.max_hp),0,1)
	calysta_ratio=clampf(float(state.hydra_ally_hp)/maxf(1.0,state.hydra_ally_max_hp),0,1)
	hydra_hit=state.last_counter>0
	hydra_fire=hydra_hit and (state.hydra_round-1)%3==0
	if state.finished() and not state.success() and not cue.is_empty():
		audio_result = "defeat"

func _ready() -> void:
	if hydra_cue == "bond":
		var timeline := create_tween()
		_audio_at(timeline, .0, "magic_burst", "charge", .9, -5.0)
		_audio_at(timeline, .28, "dragon_wing", "fire", .85, -7.0)
		_audio_at(timeline, .52, "bond_launch", "blade", 1.0, -4.0)
		_audio_at(timeline, 1.12, "bond_boom", "impact", .92, -3.0)
		_audio_at(timeline, 1.52, "rubble", "", .9, -7.0)
		_audio_at(timeline, 2.07, "victory", "", 1.0, -8.0)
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
	var unit:=minf(size.y*.63,size.x*.21)
	var clover_home:=Vector2(size.x*.27,base)
	var calysta_home:=Vector2(size.x*.105,base-unit*.16)
	var hydra_home:=Vector2(size.x*.735,base)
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
	var hydra_alpha:=1.0 if enemy_ratio>0 else (1.0-smoothstep(.58,.95,bp) if bond else 0.0)
	var hd:=HYDRA.get_size()
	var fit:=minf(size.x*.60/hd.x, (base-5.0)/hd.y)
	var hydra_size:=hd*fit
	# Telegraph pulses on the many mouths and head sweep.
	var quake:=sin(elapsed*32.0)*unit*.02*(1.0-p) if hydra_hit and not reduced else 0.0
	var bounce:=0.0 if reduced else sin(elapsed*2.3)*unit*.012
	if hydra_alpha>.01:
		_shadow(hydra_home,hydra_size.x*.68,hydra_alpha)
		draw_texture_rect(HYDRA,Rect2(hydra_home-Vector2(hydra_size.x*.5+quake,hydra_size.y-bounce),hydra_size),false,Color(1,1,1,hydra_alpha))
	var stationary:Dictionary={"step":0.0,"lift":0.0}
	var clo_frame:=frame_at(move,p,reduced) if last_actor==Techniques.DRAGON else -1
	var cal_frame:=frame_at(move,p,reduced) if Techniques.is_calysta(last_actor) else -1
	if clo_frame<0 and not reduced and fposmod(elapsed,1.2)>.6:clo_frame=4
	if cal_frame<0 and not reduced and fposmod(elapsed,1.1)>.55:cal_frame=4
	if bond:
		var sweep:=sin(bp*PI/2.0)*0.9
		var cp:Dictionary={"step":sweep,"lift":.24*sin(bp*PI)}
		var lp:Dictionary={"step":sweep*1.6,"lift":.30*sin(bp*PI)}
		_hero(ally_actor,calysta_home,unit,lp,1)
		_hero(Techniques.DRAGON,clover_home,unit,cp,5)
	else:
		_hero(ally_actor,calysta_home,unit,phase if Techniques.is_calysta(last_actor) else stationary,cal_frame)
		_hero(Techniques.DRAGON,clover_home,unit,phase if last_actor==Techniques.DRAGON else stationary,clo_frame)
	var target:=hydra_home-Vector2(unit*.10,hydra_size.y*.48)
	if not bond and p<1.0:
		var actor_home:=calysta_home if Techniques.is_calysta(last_actor) else clover_home
		if not Techniques.definition(hydra_cue).is_empty():
			_technique_fx(hydra_cue,actor_home,target,unit,p,impact)
		elif cue_kind(move)=="strike": _strike(actor_home,target,unit,p,impact,Techniques.is_calysta(last_actor))
		elif cue_kind(move)=="guard": _guard(actor_home,unit,p,impact,Techniques.is_calysta(last_actor))
		elif hydra_cue=="activate": _activation(actor_home,unit,p,impact,Techniques.is_calysta(last_actor))
		if hydra_hit and p>.58 and p<.94:
			var hit:=sin(smoothstep(.58,.94,p)*PI)
			_crescent(clover_home-Vector2(0,unit*.44),unit*.32,-2.5,1.5,unit*.12,Color("#324f26"),Color("#caff63"),hit if hydra_fire else hit*.45)
			if hydra_fire:
				_rays(calysta_home-Vector2(0,unit*.43),unit*.37,8,-2.3,3.4,p,Color("#a9ff4d"),hit)
	if bond:
		var charge:=smoothstep(.02,.20,bp)*(1.0-smoothstep(.35,.50,bp))
		_flames(clover_home,unit*.90,bp*8,charge)
		_rays(calysta_home-Vector2(0,unit*.40),unit*.48,14,-3,6,bp,GOLD,charge)
		var cut:=smoothstep(.25,.52,bp)*(1.0-smoothstep(.68,.92,bp))
		_crescent(target,unit*.77,-3.0,1.8,unit*.19,FIRE_CORE,Color("#51b6ff"),cut)
		_crescent(target,unit*.70,-1.7,3.2,unit*.18,GOLD,IVORY,cut)
		# Full cinematic illustration, not a background with duplicate cast.
		var art_alpha:=smoothstep(.20,.34,bp)*(1.0-smoothstep(.82,.99,bp))
		if art_alpha>.01:
			var ar:=CLASH.get_size()
			var af:=minf(size.x/ar.x,size.y/ar.y)
			var asz:=ar*af
			draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,art_alpha*.65))
			draw_texture_rect(CLASH,Rect2((size-asz)*.5,asz),false,Color(1,1,1,art_alpha))
		var flash:=smoothstep(.43,.50,bp)*(1.0-smoothstep(.50,.64,bp))
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,1,.9,flash*.35))
		return
	if p>=1.0:
		_meter(clover_home-Vector2(0,unit*.91),unit*.48,clover_ratio,Color("#84bbef"))
		_meter(calysta_home-Vector2(0,unit*.87),unit*.42,calysta_ratio,Color("#f4cb6b"))
		_meter(Vector2(hydra_home.x,maxf(4.0,base-hydra_size.y-6.0)),hydra_size.x*.49,enemy_ratio,Color("#e88373"))
	draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Color("#846549"),false)
