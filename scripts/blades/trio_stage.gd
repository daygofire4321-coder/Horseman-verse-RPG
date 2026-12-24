extends "res://scripts/blades/practice_stage.gd"
## Independent three-fighter battlefield. Sprites remain grounded, HP stays
## visible, and each action swaps only its actual participants' poses.
const Trio := preload("res://scripts/blades/trio_battle.gd")
var state: RefCounted
var backdrop: Texture2D
var foe: Texture2D
var foe_region := Rect2()
var foe_action:Texture2D
var foe_action_region:=Rect2()
var normal: Dictionary = {}
var powered: Dictionary = {}
var atlases: Dictionary = {}
var empowered_atlases: Dictionary = {}
var combat_cue := ""
var bond_id := ""
var participants: Array = []
var last_powered: Dictionary = {}

func setup_trio(battle: RefCounted,cue:String,previous_power:Dictionary,background:Texture2D)->void:
	state=battle; backdrop=background; combat_cue=cue; last_powered=previous_power.duplicate()
	var acting:=str(state.last_actor) if not str(state.last_actor).is_empty() else Techniques.DRAGON
	var animation:="guard" if cue.begins_with("cover:") else cue
	if cue.begins_with("bond:"):
		bond_id=cue.substr(5)
		animation="strike"
	participants=state.last_members.duplicate() if not cue.is_empty() else []
	setup(acting,Color("#b8bbef"),animation,false,state.enemy_hp>0,bool(previous_power.get(acting,false)))
	name="BladesTrioBattleStage"
	for who in Trio.TEAM:
		var prefix:="res://assets/blades/practice/"+str(who)
		normal[who]=load(prefix+".png")
		powered[who]=load(prefix+"_blade.png")
		atlases[who]=load(prefix+"_action_atlas.png")
		empowered_atlases[who]=load(prefix+"_blade_action_atlas.png")
	var path:="res://assets/blades/practice/"+str(state.enemy_texture)+".png"
	if ResourceLoader.exists(path):
		foe=load(path)
		var bmp:=foe.get_image()
		if bmp!=null:
			if bmp.is_compressed():bmp.decompress()
			foe_region=Rect2(bmp.get_used_rect())
	if foe!=null and foe_region.size.x<1:foe_region=Rect2(Vector2.ZERO,foe.get_size())
	var action_key:=str(state.spec.get("enemy_action_sprite",""))
	if not action_key.is_empty() and action_key.is_valid_identifier():
		var action_path:="res://assets/blades/practice/"+action_key+".png"
		if ResourceLoader.exists(action_path):
			foe_action=load(action_path)
			var bitmap:=foe_action.get_image()
			if bitmap!=null:
				if bitmap.is_compressed():bitmap.decompress()
				foe_action_region=Rect2(bitmap.get_used_rect())
			if foe_action_region.size.x<1:foe_action_region=Rect2(Vector2.ZERO,foe_action.get_size())

func _ready()->void:
	if not bond_id.is_empty():
		var timeline:=create_tween()
		_audio_at(timeline,.02,"magic_burst","charge",.95,-5)
		_audio_at(timeline,.40,"bond_launch","blade",1.0,-4)
		_audio_at(timeline,1.55,"bond_boom","impact",.92,-4)
	elif not combat_cue.is_empty():
		_play_action_audio()
	set_process(not reduced)
	if reduced:elapsed=10.0

func _meter(at:Vector2,width:float,ratio:float,tint:Color)->void:
	var bar:=Rect2(at.x-width/2,at.y,width,4)
	draw_rect(bar.grow(1),Color("#171727"));draw_rect(bar,Color("#4c435f"))
	draw_rect(Rect2(bar.position,Vector2(width*clampf(ratio,0,1),4)),tint)
func _back()->void:
	if backdrop==null:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#161c31"));return
	var dim:=backdrop.get_size()
	var factor:=maxf(size.x/dim.x,size.y/dim.y)
	var visible:=size/factor
	draw_texture_rect_region(backdrop,Rect2(Vector2.ZERO,size),Rect2((dim-visible)*Vector2(.5,.68),visible))
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,.02,.04,.20))

func _fighter_draw(who:String,at:Vector2,span:float,animated:bool,is_bond:bool,p:float,enemy_at:Vector2)->void:
	var info:Dictionary=state.members[who]
	var is_alive:=int(info.hp)>0
	var empowered_now:=int(info.active)>0 or (animated and bool(last_powered.get(who,false)) and p<1.0) or (animated and is_bond and p<1.0)
	var frame:=-1
	var moving:=at
	if animated and is_alive and not reduced and p<1.0:
		var phase:=beat(who,move,elapsed,false)
		frame=frame_at(move,p,false)
		if is_bond:
			var sweep:=sin(p*PI)*.58
			moving=at.lerp(enemy_at,sweep)+Vector2(0,-span*.20*sin(p*PI))
			frame=1 if p>.30 and p<.75 else 0
		elif who!=Techniques.VYRDEN and cue_kind(move)=="strike":
			moving=at.lerp(enemy_at,float(phase.step)*.62)+Vector2(0,-float(phase.lift)*span)
		elif cue_kind(move)=="guard":moving.x-=span*.05*float(phase.contact)
		if who==Techniques.VYRDEN and not is_bond and move!="activate": moving.y-=span*.10*sin(p*PI)
	elif not reduced and is_alive:
		moving.y-=sin(elapsed*3.0+float(Trio.TEAM.find(who)))*span*.011
	var tex:Texture2D=(powered[who] if empowered_now else normal[who]) if frame<0 else (empowered_atlases[who] if empowered_now else atlases[who])
	if tex==null:return
	var cell:=DRAGON_FRAME if who in [Techniques.DRAGON,Techniques.JACKET] else FRAME_SIZE
	if frame>=0 and frame>=int(tex.get_width()/cell.x):frame=-1;tex=powered[who] if empowered_now else normal[who]
	var factor:=1.34 if who==Techniques.DRAGON and empowered_now else (1.22 if who==Techniques.JACKET and empowered_now else 1.0)
	var dims:=Vector2.ONE*span*factor
	var tint:=Color.WHITE if is_alive else Color(.55,.55,.66,.45)
	_shadow(at,span,1.0 if is_alive else .35)
	if not is_alive:dims.y*=.72
	var dest:=Rect2(moving-Vector2(dims.x*.5,dims.y*.985),dims)
	if frame<0:draw_texture_rect(tex,dest,false,tint)
	else:draw_texture_rect_region(tex,dest,Rect2(Vector2(cell.x*frame,0),cell),tint)
	if is_alive and who==Techniques.VYRDEN and empowered_now:
		_butterflies(at-Vector2(0,span*.42),span*.40,elapsed,0.9,true)
	if p>=1.0 or reduced:
		_meter(at-Vector2(0,dims.y*.99),span*.42,float(info.hp)/float(info.max_hp),Color("#a4d8bc"))
		if who==state.actor() and is_alive:
			draw_arc(at-Vector2(0,span*.10),span*.28,0,TAU,28,Color("#f4d88a"),1.7,true)

func _draw()->void:
	if state==null or size.x<30 or size.y<30:return
	_back()
	var span:=minf(size.x*.23,size.y*.76)
	var base:=size.y*.95
	var homes:Dictionary={
		Techniques.DRAGON:Vector2(size.x*.35,base),
		Techniques.JACKET:Vector2(size.x*.13,base),
		Techniques.VYRDEN:Vector2(size.x*.245,base-span*.31)
	}
	var enemy_at:=Vector2(size.x*(.755 if state.invasion else .78),base)
	var is_bond:=not bond_id.is_empty()
	var length:=2.65 if is_bond else _cue_length(move)
	var p:=1.0 if reduced or combat_cue.is_empty() else clampf(elapsed/maxf(.1,length),0,1)
	var alpha:=1.0 if int(state.enemy_hp)>0 else (1.0-smoothstep(.55,.98,p))
	if alpha>.005 and foe!=null and foe_region.size.x>0:
		var striking:bool=foe_action!=null and not state.last_enemy_hits.is_empty() and p>=.58 and p<.96
		var texture:Texture2D=foe_action if striking else foe
		var region:Rect2=foe_action_region if striking else foe_region
		var fit:=minf(size.x*(.46 if state.invasion else .38)/region.size.x,size.y*(.94 if state.invasion else .86)/region.size.y)
		var dims:=region.size*fit
		var bob:=0.0 if reduced else sin(elapsed*3.0)*span*.012
		var foe_position:=enemy_at
		if p<1 and not state.last_enemy_hits.is_empty():
			bob+=span*.04*sin(p*PI)
			var strike_lunge:=smoothstep(.58,.77,p)*(1.0-smoothstep(.80,.99,p))
			foe_position.x-=minf(span*.34,size.x*.07)*strike_lunge
		_shadow(foe_position,dims.x*.66,alpha)
		draw_texture_rect_region(texture,Rect2(foe_position-Vector2(dims.x*.5,dims.y+bob),dims),region,Color(1,1,1,alpha))
		if state.invasion and state.round_number%3==2 and int(state.enemy_hp)>0:
			draw_arc(foe_position-Vector2(0,dims.y*.38), minf(dims.x*.42,dims.y*.58),-2.8,.2,28,Color(.94,.68,.31,.74),2.1,true)
		if p>=1 or reduced:_meter(enemy_at-Vector2(0,dims.y+6),dims.x*.58,float(state.enemy_hp)/float(state.enemy_max),Color("#e88373"))
	# Backmost party member first; the two front sprites don't cover its feet.
	for who in [Techniques.VYRDEN,Techniques.JACKET,Techniques.DRAGON]:
		_fighter_draw(who,homes[who],span,who in participants,is_bond,p,enemy_at)
	if p>=1.0:return
	var hit:=sin(smoothstep(.18,.90,p)*PI)
	var target:=enemy_at-Vector2(0,span*.50)
	if is_bond:
		for who in participants:
			var origin:Vector2=homes[who]-Vector2(0,span*.40)
			if who==Techniques.DRAGON:
				_flame_plume(origin.lerp(target,smoothstep(.18,.68,p)),span*.82,Vector2(.8,-.1),p*7.0,hit,7,.15)
				_crescent(target,span*.70,-2.2,2.6,span*.12,FIRE_CORE,Color("#8f81df"),hit)
			elif who==Techniques.JACKET:
				_crescent(target,span*.74,-1.5,3.2,span*.15,GOLD,IVORY,hit)
				_rays(target,span*.75,12,-3,6,p,GOLD,hit)
			else:_butterflies(origin.lerp(target,smoothstep(.18,.72,p)),span*.76,p*7.0,hit,true)
		draw_rect(Rect2(Vector2.ZERO,size),Color(1,.96,.8,.24*hit*hit))
	elif state.last_actor in homes:
		var last_actor:String=state.last_actor
		var origin:Vector2=homes[last_actor]
		if last_actor==Techniques.VYRDEN:
			_butterflies((origin-Vector2(0,span*.42)).lerp(target,smoothstep(.17,.75,p)),span*.55,p*7.0,hit,bool(last_powered.get(last_actor,false)) or move=="activate")
		elif cue_kind(move)=="guard":_guard(origin,span,p,hit,Techniques.is_calysta(last_actor))
		elif move=="activate":_activation(origin,span,p,hit,Techniques.is_calysta(last_actor))
		elif not Techniques.definition(move).is_empty():_technique_fx(move,origin,target,span,p,hit)
		else:_strike(origin,target,span,p,hit,Techniques.is_calysta(last_actor))
		if not state.last_enemy_hits.is_empty() and p>.60:
			for who in state.last_enemy_hits:
				_rays(homes[who]-Vector2(0,span*.36),span*.28,8,-2.3,3.8,p,Color("#eea494"),hit)
