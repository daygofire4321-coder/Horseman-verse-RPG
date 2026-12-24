extends "res://scripts/blades/practice_stage.gd"
## Independent three-fighter battlefield. Sprites remain grounded, HP stays
## visible, and each action swaps only its actual participants' poses.
const Trio := preload("res://scripts/blades/trio_battle.gd")
const MORGAN_CAST_TIME:=1.28
const MORGAN_FOG:=preload("res://assets/blades/practice/morgan_spell_fog.webp")
const MORGAN_NEEDLES:=preload("res://assets/blades/practice/morgan_spell_needles.webp")
const MORGAN_LIGHTNING:=preload("res://assets/blades/practice/morgan_spell_lightning.webp")
const CHAMP_BOND_FX := preload("res://assets/blades/practice/bond_clover_champ_fx.webp")
var state: RefCounted
var backdrop: Texture2D
var foe: Texture2D
var foe_region := Rect2()
var helmet_before:Texture2D
var helmet_before_region:=Rect2()
var foe_action:Texture2D
var foe_action_region:=Rect2()
var foe_windup:Texture2D
var foe_windup_region:=Rect2()
var foe_recover:Texture2D
var foe_recover_region:=Rect2()
var enemy_spell:Dictionary={}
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
	enemy_spell=state.last_enemy_spell.duplicate() if (state.morgan or state.mordred) and not cue.is_empty() else {}
	var acting:=str(state.last_actor) if not str(state.last_actor).is_empty() else Techniques.DRAGON
	var animation:="guard" if cue.begins_with("cover:") else cue
	if cue.begins_with("bond:"):
		bond_id=cue.substr(5)
		animation="strike"
	participants=state.last_members.duplicate() if not cue.is_empty() else []
	setup(acting,Color("#b8bbef"),animation,false,state.enemy_hp>0,bool(previous_power.get(acting,false)))
	name="BladesTrioBattleStage"
	for who in state.party:
		var prefix:="res://assets/blades/practice/"+str(who)
		normal[who]=load(prefix+".png")
		powered[who]=normal[who] if who==Techniques.CHAMP else load(prefix+"_blade.png")
		atlases[who]=load(prefix+"_action_atlas.png")
		empowered_atlases[who]=atlases[who] if who==Techniques.CHAMP else load(prefix+"_blade_action_atlas.png")
	var enemy_key:=str(state.enemy_texture)
	if state.mordred and not state.helmet_intact:enemy_key="mordred_berserker_unmasked"
	var path:="res://assets/blades/practice/"+enemy_key+".png"
	if ResourceLoader.exists(path):
		foe=load(path)
		var bmp:=foe.get_image()
		if bmp!=null:
			if bmp.is_compressed():bmp.decompress()
			foe_region=Rect2(bmp.get_used_rect())
	if foe!=null and foe_region.size.x<1:foe_region=Rect2(Vector2.ZERO,foe.get_size())
	if state.mordred and state.helmet_just_broke and not cue.is_empty():
		helmet_before=load("res://assets/blades/practice/mordred_berserker.png")
		if helmet_before!=null:
			var img:=helmet_before.get_image()
			if img.is_compressed():img.decompress()
			helmet_before_region=Rect2(img.get_used_rect())
	var action_key:=("morgan_cast_"+str(enemy_spell.fx)) if state.morgan and not enemy_spell.is_empty() else str(state.spec.get("enemy_action_sprite",""))
	if state.mordred:action_key=enemy_key+"_attack"
	if not action_key.is_empty() and action_key.is_valid_identifier():
		var action_path:="res://assets/blades/practice/"+action_key+".png"
		if ResourceLoader.exists(action_path):
			foe_action=load(action_path)
			var bitmap:=foe_action.get_image()
			if bitmap!=null:
				if bitmap.is_compressed():bitmap.decompress()
				foe_action_region=Rect2(bitmap.get_used_rect())
			if foe_action_region.size.x<1:foe_action_region=Rect2(Vector2.ZERO,foe_action.get_size())

	if state.morgan or state.mordred:
		var windup_key:=str(state.spec.get("enemy_windup_sprite",""))
		if state.mordred:windup_key=enemy_key+"_windup"
		var windup_path:="res://assets/blades/practice/"+windup_key+".png"
		if windup_key.is_valid_identifier() and ResourceLoader.exists(windup_path):
			foe_windup=load(windup_path)
			var bitmap:=foe_windup.get_image()
			if bitmap!=null:
				if bitmap.is_compressed():bitmap.decompress()
				foe_windup_region=Rect2(bitmap.get_used_rect())
			if foe_windup_region.size.x<1:foe_windup_region=Rect2(Vector2.ZERO,foe_windup.get_size())

	if not state.morgan and not state.mordred:
		var prefix:="res://assets/blades/practice/"+str(state.enemy_texture)+"_polish_"
		for key in ["windup","attack","recover"]:
			var image_path:String=prefix+str(key)+".png"
			if not ResourceLoader.exists(image_path):continue
			var visual:Texture2D=load(image_path)
			var pixels:=visual.get_image()
			if pixels.is_compressed():pixels.decompress()
			var region:=Rect2(pixels.get_used_rect())
			if key=="windup":foe_windup=visual;foe_windup_region=region
			elif key=="attack" and foe_action==null:foe_action=visual;foe_action_region=region
			elif key=="recover":foe_recover=visual;foe_recover_region=region

func _player_time()->float:
	return MoveFX.bond_duration(bond_id) if not bond_id.is_empty() else _cue_length(move)
func _ready()->void:
	if not bond_id.is_empty():
		var timeline:=create_tween()
		_audio_at(timeline,.02,"magic_burst","charge",.95,-5)
		_audio_at(timeline,_player_time()*.47,"bond_launch","blade",1.0,-4)
		_audio_at(timeline,_player_time()*.73,"bond_boom","impact",.92,-4)
		if bond_id=="trio":
			_audio_at(timeline,_player_time()*.31,"magic_light","charge",1.12,-6)
			_audio_at(timeline,_player_time()*.61,"blade_whoosh","blade",.88,-5)
			_audio_at(timeline,_player_time()*.82,"heavy_hit","impact",.83,-6)
		if bond_id=="clover_champ":
			_audio_at(timeline,_player_time()*.43,"fire","fire",.84,-5)
			_audio_at(timeline,_player_time()*.66,"claw","claw",.95,-4)
			_audio_at(timeline,_player_time()*.76,"heavy_hit","impact",.90,-5)
	elif not combat_cue.is_empty():
		if state.last_actor==Techniques.CHAMP:
			var timeline:=create_tween()
			_audio_at(timeline,.10,"windup","charge",1.04,-7)
			_audio_at(timeline,.42,"claw" if cue_kind(move)=="strike" else "magic_light","claw" if cue_kind(move)=="strike" else "ward",1.08,-4)
		else:_play_action_audio()
	if not enemy_spell.is_empty():
		var timeline:=create_tween()
		_audio_at(timeline,_player_time()+.08,"windup","charge",.79,-6)
		var cue:="heavy_hit" if state.mordred else ("storm" if enemy_spell.fx=="lightning" else ("magic_burst" if enemy_spell.fx=="needles" else "dust"))
		_audio_at(timeline,_player_time()+.40,cue,"impact",.83,-4)
		_audio_at(timeline,_player_time()+.59,"heavy_hit","impact",.90,-7)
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

func _fighter_draw(who:String,at:Vector2,span:float,animated:bool,is_bond:bool,p:float,enemy_at:Vector2,cover_point:Vector2)->void:
	var info:Dictionary=state.members[who]
	var is_alive:=int(info.hp)>0
	var empowered_now:=who!=Techniques.CHAMP and (int(info.active)>0 or (animated and bool(last_powered.get(who,false)) and p<1.0) or (animated and is_bond and p<1.0))
	var frame:=-1
	var moving:=at
	if animated and is_alive and not reduced and p<1.0:
		var phase:=beat(who,move,elapsed,false)
		var sheet:Texture2D=empowered_atlases[who] if empowered_now else atlases[who]
		var cell_size:=DRAGON_FRAME if who in [Techniques.DRAGON,Techniques.JACKET,Techniques.CHAMP] else FRAME_SIZE
		frame=expanded_melee_frame(who,move,p,false,empowered_now,int(sheet.get_width()/cell_size.x) if sheet!=null else 0)
		if who==Techniques.CHAMP and p>.30 and p<.76:frame=1 if cue_kind(move)=="strike" else 2
		if who==Techniques.VYRDEN and p>.23 and p<.69:frame=3 if cue_kind(move) in ["strike","activate"] else 2
		if is_bond and bond_id=="clover_champ":
			# Clover releases the curtain of fire from his side; Champ emerges
			# from invisibility to spring through it with all six paws.
			if who==Techniques.CHAMP:
				var leap:=MoveFX.bond_progress(p,who,bond_id)
				moving=at.lerp(enemy_at,leap*.88)+Vector2(0,-span*.16*sin(leap*PI))
				frame=3 if p<.40 else (1 if p<.78 else 0)
			else:
				var strike:=MoveFX.bond_progress(p,who,bond_id)
				moving=at.lerp(enemy_at,strike*.40)+Vector2(0,-span*.10*strike)
				frame=1 if p>.35 and p<.76 else 0
		elif is_bond:
			var sweep:=MoveFX.bond_progress(p,who,bond_id)
			moving=at.lerp(enemy_at,sweep*(.12 if who==Techniques.VYRDEN else .68))+Vector2(0,-span*.16*sweep)
			frame=3 if who==Techniques.VYRDEN and p<.65 else (5 if empowered_now and who in [Techniques.DRAGON,Techniques.JACKET] and p>.44 and p<.66 else (1 if p>.48 and p<.82 else 0))
		elif who!=Techniques.VYRDEN and cue_kind(move)=="strike":
			moving=at.lerp(enemy_at,float(phase.step)*.62)+Vector2(0,-float(phase.lift)*span)
		elif cue_kind(move)=="guard":
			# Named counters visibly close the distance after the brace.
			moving=at.lerp(enemy_at,float(phase.step)*.62)+Vector2(0,-span*float(phase.lift))
		if combat_cue.begins_with("cover:"):
			var intercept:=MoveFX.pulse(p,.03,.25,.65,.96)
			moving=at.lerp(cover_point+Vector2(span*.19,0),intercept)
			frame=2 if p>.20 and p<.83 else 0
		if who==Techniques.VYRDEN and not is_bond and move!="activate": moving.y-=span*.10*sin(p*PI)
	elif not reduced and is_alive:
		moving.y-=sin(elapsed*3.0+float(state.party.find(who)))*span*.011
	if not reduced and state.last_enemy_hits.has(who) and not combat_cue.is_empty():
		var retaliation:=clampf((elapsed-_player_time())/MORGAN_CAST_TIME,0,1) if not enemy_spell.is_empty() else clampf((p-.60)/.40,0,1)
		moving-=MoveFX.recoil(retaliation,int(state.last_enemy_hits[who])>0,span)
	var tex:Texture2D=(powered[who] if empowered_now else normal[who]) if frame<0 else (empowered_atlases[who] if empowered_now else atlases[who])
	if tex==null:return
	var cell:=DRAGON_FRAME if who in [Techniques.DRAGON,Techniques.JACKET,Techniques.CHAMP] else FRAME_SIZE
	if frame>=0 and frame>=int(tex.get_width()/cell.x):frame=-1;tex=powered[who] if empowered_now else normal[who]
	var factor:=1.28 if who==Techniques.CHAMP else (1.34 if who==Techniques.DRAGON and empowered_now else (1.22 if who==Techniques.JACKET and empowered_now else 1.0))
	var dims:=Vector2.ONE*span*factor
	var tint:=Color.WHITE if is_alive else Color(.55,.55,.66,.45)
	if who==Techniques.CHAMP and animated and is_alive and not reduced and p<1.0:
		if bond_id=="clover_champ":
			tint.a=1.0-.88*smoothstep(.06,.24,p)*(1.0-smoothstep(.47,.65,p))
		elif move in ["champ_pounce","champ_ambush","champ_fade","champ_guardian"]:
			tint.a=1.0-.77*smoothstep(.04,.25,p)*(1.0-smoothstep(.42,.66,p))
			if p<.28:frame=3;tex=atlases[who]
	_shadow(at,span,1.0 if is_alive else .35)
	if not is_alive:dims.y*=.72
	var dest:=Rect2(moving-Vector2(dims.x*.5,dims.y*.985),dims)
	if frame<0:draw_texture_rect(tex,dest,false,tint)
	else:draw_texture_rect_region(tex,dest,Rect2(Vector2(cell.x*frame,0),cell),tint)
	if is_alive and who==Techniques.VYRDEN and empowered_now:
		_butterflies(at-Vector2(0,span*.42),span*.40,elapsed,0.9,true)
	if p>=1.0 or reduced:
		var meter_color:=Color("#a4d8bc")
		if state.morgan and state.remaining_status(who,"needles")>0:meter_color=Color("#ef97bc")
		elif state.morgan and state.remaining_status(who,"mist")>0:meter_color=Color("#b99bed")
		_meter(at-Vector2(0,dims.y*.99),span*.42,float(info.hp)/float(info.max_hp),meter_color)
		if state.morgan and is_alive:
			if state.remaining_status(who,"mist")>0:_diamond(at+Vector2(-span*.25,-dims.y*.99),span*.027,Color("#a18be7"))
			if state.remaining_status(who,"needles")>0:_diamond(at+Vector2(span*.25,-dims.y*.99),span*.027,Color("#f3a0cb"))
			if state.remaining_status(who,"poison")>0:
				_diamond(at+Vector2(0,-dims.y*1.09),span*.034,Color("#88ef61"))
				for i in range(5):
					var flow:=fposmod(elapsed*.48+float(i)*.2,1.0) if not reduced else float(i)*.2
					var mote:=at+Vector2(sin(float(i)*2.4+flow*TAU)*span*.22,-span*(.08+.62*flow))
					draw_circle(mote,maxf(1.4,span*.017),Color(.57,.95,.28,.75*(1.0-flow*.6)))
		if who==state.actor() and is_alive:
			draw_arc(at-Vector2(0,span*.10),span*.28,0,TAU,28,Color("#f4d88a"),1.7,true)

func _draw()->void:
	if state==null or size.x<30 or size.y<30:return
	_back()
	var span:=minf(size.x*.23,size.y*.76)
	var base:=size.y*.95
	var homes:Dictionary={
		state.party[0]:Vector2(size.x*.35,base),
		state.party[1]:Vector2(size.x*.13,base),
		state.party[2]:Vector2(size.x*.245,base-span*(.20 if state.party[2]==Techniques.CHAMP else .31))
	}
	var enemy_at:=Vector2(size.x*(.755 if state.invasion else .78),base)
	var is_bond:=not bond_id.is_empty()
	var length:=_player_time()
	var p:=1.0 if reduced or combat_cue.is_empty() else clampf(elapsed/maxf(.1,length),0,1)
	var spell_p:=clampf((elapsed-length)/MORGAN_CAST_TIME,0.0,1.0) if not enemy_spell.is_empty() else 1.0
	if reduced and not enemy_spell.is_empty():spell_p=.62
	var casting:=not enemy_spell.is_empty() and spell_p>0.0 and spell_p<1.0
	var alpha:=1.0 if int(state.enemy_hp)>0 else (1.0-smoothstep(.75 if is_bond else .55,.98,p))
	if alpha>.005 and foe!=null and foe_region.size.x>0:
		var striking:bool=foe_action!=null and ((casting and spell_p>=.25) if (state.morgan or state.mordred) else (not state.last_enemy_hits.is_empty() and p>=.58 and p<.96))
		var texture:Texture2D=foe_action if striking else foe
		var region:Rect2=foe_action_region if striking else foe_region
		if casting and (spell_p<.25 or (state.mordred and enemy_spell.scope=="none")) and foe_windup!=null:texture=foe_windup;region=foe_windup_region
		if not state.morgan and not state.mordred and not state.last_enemy_hits.is_empty():
			if p>=.42 and p<.58 and foe_windup!=null:texture=foe_windup;region=foe_windup_region
			elif p>=.78 and p<.96 and foe_recover!=null:texture=foe_recover;region=foe_recover_region
		if helmet_before!=null and not reduced and p<.59:texture=helmet_before;region=helmet_before_region
		var fit:=minf(size.x*(.46 if state.invasion else .38)/region.size.x,size.y*(.94 if state.invasion else .86)/region.size.y)
		var dims:=region.size*fit
		var bob:=0.0 if reduced else sin(elapsed*3.0)*span*.012
		var foe_position:=enemy_at
		if not state.morgan and not state.mordred and p<1 and not state.last_enemy_hits.is_empty():
			bob+=span*.04*sin(p*PI)
			var strike_lunge:=smoothstep(.58,.77,p)*(1.0-smoothstep(.80,.99,p))
			foe_position.x-=minf(span*.34,size.x*.07)*strike_lunge
		if state.mordred and casting and str(enemy_spell.fx) in ["smash","cleave"] and not reduced:
			foe_position.x-=span*.30*smoothstep(.22,.55,spell_p)*(1-smoothstep(.68,.98,spell_p))
		_shadow(foe_position,dims.x*.66,alpha)
		draw_texture_rect_region(texture,Rect2(foe_position-Vector2(dims.x*.5,dims.y+bob),dims),region,Color(1,1,1,alpha))
		if state.invasion and state.round_number%3==2 and int(state.enemy_hp)>0:
			draw_arc(foe_position-Vector2(0,dims.y*.38), minf(dims.x*.42,dims.y*.58),-2.8,.2,28,Color(.94,.68,.31,.74),2.1,true)
		if p>=1 or reduced:_meter(enemy_at-Vector2(0,dims.y+6),dims.x*.58,float(state.enemy_hp)/float(state.enemy_max),Color("#e88373"))
		if state.mordred and helmet_before!=null and p>=.59 and p<1.0:_helmet_burst(enemy_at-Vector2(0,dims.y*.80),span,p,.59)
		if state.mordred and state.helmet_intact:_diamond(enemy_at-Vector2(0,dims.y+13),span*.043,Color("#f2d6ab"))
	# Backmost party member first; the two front sprites don't cover its feet.
	for who in [state.party[2],state.party[1],state.party[0]]:
		_fighter_draw(who,homes[who],span,who in participants,is_bond,p,enemy_at,homes.get(combat_cue.substr(6),homes[who]))
	if not reduced and not combat_cue.is_empty():
		_floating_hit(enemy_at-Vector2(0,span*.72),int(state.last_damage),span,p,Color("#ffdf9b"),.73 if is_bond else MoveFX.contact_at(move))
		if state.last_damage>0 and not is_bond:_impact_echo(enemy_at-Vector2(0,span*.45),span,p,Color("#ffdf9b"))
		for who in state.last_enemy_hits:
			if homes.has(who):
				var target_point:Vector2=homes[who]-Vector2(0,span*.61)
				if casting:_floating_hit(target_point,int(state.last_enemy_hits[who]),span,spell_p,Color("#ffa8a8"),.45)
				elif not state.morgan and not state.mordred:_floating_hit(target_point,int(state.last_enemy_hits[who]),span,p,Color("#ffa8a8"),.67)
	if p>=1.0:
		if casting:
			if state.mordred:_mordred_attack_fx(enemy_at,homes,span,spell_p)
			else:_morgan_spell_fx(enemy_at,homes,span,spell_p)
		return
	var hit:=sin(smoothstep(.38,.96,p)*PI) if is_bond else sin(smoothstep(.18,.90,p)*PI)
	var target:=enemy_at-Vector2(0,span*.50)
	if is_bond:MoveFX.bond(self,bond_id,homes,participants,target,span,p,reduced)
	elif combat_cue.begins_with("cover:") and homes.has(combat_cue.substr(6)):
		var protected:Vector2=homes[combat_cue.substr(6)]
		MoveFX.shield(self,protected+Vector2(span*.18,-span*.42),span,p,MoveFX.color(str(state.last_actor)),"parry")
	elif state.last_actor in homes:
		MoveFX.effect(self,str(state.last_actor),move,homes[state.last_actor],target,span,p,int(state.last_damage),reduced,bool(last_powered.get(state.last_actor,false)) or move=="activate")
	if is_bond and bond_id=="clover_champ":
		var clover_origin:Vector2=homes[Techniques.DRAGON]-Vector2(0,span*.37)
		var blaze:=smoothstep(.36,.49,p)*(1.0-smoothstep(.79,.99,p))
		_flame_plume(clover_origin.lerp(target,smoothstep(.31,.59,p)),span*1.25,Vector2(.72,-.24),p*8.0,blaze,9,.28,.76)
		var strike:=smoothstep(.66,.74,p)*(1.0-smoothstep(.87,1.0,p))
		var slash_size:=Vector2(span*1.90,span*1.08)*(0.55+0.45*smoothstep(.60,.75,p))
		if strike>.01:
			draw_texture_rect(CHAMP_BOND_FX,Rect2(target-slash_size*.5,slash_size),false,Color(1,1,1,strike))
			_rays(target,span*.72,14,-PI,TAU,p,FIRE_EDGE,strike)
			_flames(enemy_at,span*1.05,p,strike*.83)
		draw_rect(Rect2(Vector2.ZERO,size),Color(.44,.24,.62,.13*strike))
	elif is_bond:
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
		if last_actor==Techniques.CHAMP:
			# Natural claws and canon invisibility; no weapon transformation.
			var mark:=smoothstep(.38,.50,p)*(1.0-smoothstep(.65,.99,p))
			var center:=target if cue_kind(move)=="strike" else origin-Vector2(0,span*.30)
			for i in 3:
				var offset:=Vector2(-.13+i*.11,-.17+i*.10)*span
				_talon(center+offset,Vector2(.51,.45)*span,span*.065,smoothstep(.35,.60,p),Color("#b86e30"),Color("#ffe3ad"),mark)
			_rays(center,span*.40,8,-PI,TAU,p,Color("#ffe0a5"),mark)
		elif last_actor==Techniques.VYRDEN:
			_butterflies((origin-Vector2(0,span*.42)).lerp(target,smoothstep(.17,.75,p)),span*.55,p*7.0,hit,bool(last_powered.get(last_actor,false)) or move=="activate")
		elif not Techniques.definition(move).is_empty():
			# Named guards require their special counter/wing art just like
			# solo battles, instead of being swallowed by basic Guard.
			if move in ["phoenix_shelter","jacket_phoenix_aegis","excalibur_shelter"]:_phoenix_wings(origin,span,p,hit)
			_technique_fx(move,origin,target,span,p,hit)
		elif cue_kind(move)=="guard":
			if not combat_cue.begins_with("cover:"):_guard(origin,span,p,hit,Techniques.is_calysta(last_actor))
		elif move=="activate":_activation(origin,span,p,hit,Techniques.is_calysta(last_actor))
		else:_strike(origin,target,span,p,hit,Techniques.is_calysta(last_actor))
		if not state.morgan and not state.mordred and not state.last_enemy_hits.is_empty() and p>.60:
			for who in state.last_enemy_hits:
				_rays(homes[who]-Vector2(0,span*.36),span*.28,8,-2.3,3.8,p,Color("#eea494"),hit)

# The black mist, needles and lightning use actual generated transparent FX.
# Effects follow the resolved target(s), including an ally who intercepted a
# single-target spell. Morgan never lunges into melee during a cast.
func _morgan_spell_fx(enemy_at:Vector2,homes:Dictionary,span:float,p:float)->void:
	var charge:=smoothstep(.03,.24,p)*(1.0-smoothstep(.27,.45,p))
	var bloom:=smoothstep(.27,.47,p)*(1.0-smoothstep(.77,.99,p))
	var venom:=str(enemy_spell.get("status",""))=="poison"
	var tint:=Color("#91e85b") if venom else Color("#bb8fe8")
	var origin:=enemy_at-Vector2(span*.07,span*.60)
	_oval(origin,Vector2(span*.28,span*.15),Color(tint,charge*.7),maxf(1.0,span*.012))
	_rays(origin,span*.45,11,-PI,TAU,1.0-charge,tint,charge)
	if bloom<.01:return
	var all:=str(enemy_spell.scope)=="all"
	var kind:=str(enemy_spell.fx)
	if all and kind=="fog":
		var swell:=smoothstep(.27,.65,p) if not reduced else 1.0
		var width:=size.x*.52*(.65+.35*swell)
		var h:=minf(size.y*.84,width*.60)
		var dest:=Rect2(Vector2(0,size.y*.95-h),Vector2(width,h))
		if not reduced:
			var drift:=Vector2(width*.08*sin(p*TAU),-h*.12*swell)
			draw_texture_rect(MORGAN_FOG,Rect2(dest.position+drift,dest.size*Vector2(.94,.91)),false,Color(.56,1,.43,bloom*.52) if venom else Color(.84,.80,1,bloom*.40))
		draw_texture_rect(MORGAN_FOG,dest,false,Color(.69,1,.44,bloom*.94) if venom else Color(1,1,1,bloom*.90))
		if venom:
			for i in range(24):
				var flow:=fposmod(float(i)*.17+p*.9,1.0)
				var at:=Vector2(width*(.07+.85*fposmod(float(i)*.618,1.0)),size.y*.92-h*flow*.8)
				draw_circle(at,maxf(1.4,span*(.011+.017*flow)),Color(.68,1,.34,bloom*(1.0-flow)))
	for who in state.last_enemy_hits:
		if not homes.has(who):continue
		var at:Vector2=homes[who]
		var dest:Rect2
		if kind=="needles":
			var growth:=lerpf(.35,1.0,smoothstep(.29,.58,p)) if not reduced else 1.0
			var height:=minf(span*(.94 if all else 1.36),size.y*.90)*growth
			var width:=height*float(MORGAN_NEEDLES.get_width())/float(MORGAN_NEEDLES.get_height())
			dest=Rect2(at-Vector2(width*.50,height),Vector2(width,height))
			draw_texture_rect(MORGAN_NEEDLES,dest,false,Color(1,1,1,bloom))
		elif kind=="lightning":
			var height:=minf(size.y*.97,span*1.38)
			var width:=height*float(MORGAN_LIGHTNING.get_width())/float(MORGAN_LIGHTNING.get_height())
			dest=Rect2(at-Vector2(width*.50,height),Vector2(width,height))
			var pulse:=.86+.14*sin(p*TAU*5.0) if not reduced else 1.0
			draw_texture_rect(MORGAN_LIGHTNING,dest,false,Color(1,1,1,bloom*pulse))
		elif not all:
			var dims:=Vector2(span*.96,span*.62)
			draw_texture_rect(MORGAN_FOG,Rect2(at-dims*Vector2(.5,1),dims),false,Color(1,1,1,bloom))
		_rays(at-Vector2(0,span*.37),span*.37,8,-PI,TAU,p,tint,bloom*.74)
		if state.last_status_hits.has(who):
			_oval(at,Vector2(span*.30,span*.06),Color(tint,bloom),maxf(1.0,span*.021))

	for who in state.last_poison_hits:
		if not homes.has(who):continue
		var at:Vector2=homes[who]-Vector2(0,span*.35)
		_rays(at,span*.26,7,-PI,TAU,p,Color("#a9ee5d"),bloom)
		var font:=ThemeDB.fallback_font
		draw_string(font,at+Vector2(-span*.12,-span*.18),"-"+str(state.last_poison_hits[who]),HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(11,roundi(span*.12)),Color(.68,1,.34,bloom))

func _mordred_attack_fx(enemy_at:Vector2,homes:Dictionary,span:float,p:float)->void:
	var kind:=str(enemy_spell.fx)
	var tint:=Color("#ff4559")
	if kind=="charge":
		var strength:=sin(p*PI)
		_rays(enemy_at-Vector2(0,span*.65),span*.82,16,-PI,TAU,p,tint,strength)
		_oval(enemy_at,Vector2(span*.44,span*.12),Color(tint,strength),maxf(1,span*.025))
		return
	if kind=="crimson":
		var primary:=str(enemy_spell.get("primary",""))
		if homes.has(primary):
			var center:Vector2=homes[primary]-Vector2(0,span*.42)
			_crimson_wave(enemy_at,center,span,span,p,-1.0)
			for who in state.last_enemy_hits:
				if who!=primary and homes.has(who):
					_crimson_impact(homes[who]-Vector2(0,span*.42),span*.60,smoothstep(.57,.68,p)*(1-smoothstep(.83,.995,p)))
		return
	var impact:=smoothstep(.31,.54,p)*(1-smoothstep(.66,.99,p))
	for who in state.last_enemy_hits:
		if homes.has(who):
			var at:Vector2=homes[who]-Vector2(0,span*.42)
			_crescent(at,span*.45,-2,1.5,span*.11,tint,Color("#ffdab8"),impact)
			_rays(at,span*.51,12,-PI,TAU,p,tint,impact)
