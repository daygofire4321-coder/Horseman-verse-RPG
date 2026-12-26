extends "res://scripts/blades/practice_stage.gd"
## Independent three-fighter battlefield. Sprites remain grounded, HP stays
## visible, and each action swaps only its actual participants' poses.
const MORGAN_CAST_TIME:=1.28
const MORGAN_FOG:=preload("res://assets/blades/practice/morgan_spell_fog.webp")
const MORGAN_NEEDLES:=preload("res://assets/blades/practice/morgan_spell_needles.webp")
const MORGAN_LIGHTNING:=preload("res://assets/blades/practice/morgan_spell_lightning.webp")
const CHAMP_BOND_FX := preload("res://assets/blades/practice/bond_clover_champ_fx.webp")
const BINDER_ID:="tremor_binder"
const SEAL_INK:=Color("#a43547")
const SEAL_PAPER:=Color("#f4dfac")
const SEAL_LIGHT:=Color("#eac784")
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
var binder_poses:Dictionary={}
var bound_beast:Texture2D
var bound_beast_region:=Rect2()
var bound_species:=""
var binder_move:Dictionary={}
var binder_success:=false
var first_bound:=false
var first_bound_phase:=1
var first_bound_seal_ready:=false
var first_bound_unbound:Texture2D
var first_bound_unbound_region:=Rect2()
var vault_profile:=""
var vault_phase:=1
var vault_components:Dictionary={}
var vault_component_art:Dictionary={}
var vault_component_regions:Dictionary={}
var vault_exposed:Texture2D
var vault_exposed_region:=Rect2()
var vault_exposed_action:Texture2D
var vault_exposed_action_region:=Rect2()
var vault_last_target:=""
var vault_last_broken:=""
var vault_is_boss:=false
const VAULT_GOLD:=Color("#ffd989")
const VAULT_VIOLET:=Color("#cab0ff")

func _sprite(key:String)->Texture2D:
	if key.is_empty() or not key.is_valid_identifier():return null
	var path:="res://assets/blades/practice/"+key+".png"
	return load(path) if ResourceLoader.exists(path) else null

func _used_region(texture:Texture2D)->Rect2:
	if texture==null:return Rect2()
	var pixels:=texture.get_image()
	if pixels==null:return Rect2(Vector2.ZERO,texture.get_size())
	if pixels.is_compressed():pixels.decompress()
	var region:=Rect2(pixels.get_used_rect())
	return region if region.has_area() else Rect2(Vector2.ZERO,texture.get_size())


func setup_trio(battle: RefCounted,cue:String,previous_power:Dictionary,background:Texture2D)->void:
	state=battle; backdrop=background; combat_cue=cue; last_powered=previous_power.duplicate()
	first_bound=bool(state.get("first_bound"))
	if first_bound:
		first_bound_phase=clampi(int(state.get("first_bound_phase")),1,3)
		first_bound_seal_ready=bool(state.get("first_bound_seal_ready"))
		first_bound_unbound=_sprite("first_bound_unbound")
		first_bound_unbound_region=_used_region(first_bound_unbound)
	var profile:Variant=state.get("vault_profile")
	vault_profile=str(profile) if profile!=null else ""
	if not vault_profile.is_empty():
		vault_phase=maxi(1,int(state.get("vault_phase")))
		var raw_components:Variant=state.get("vault_components")
		vault_components=raw_components.duplicate(true) if raw_components is Dictionary else {}
		vault_is_boss=not vault_components.is_empty() or str(state.enemy_texture)=="vault_poltergeist"
		var last_target:Variant=state.get("last_vault_target")
		vault_last_target=str(last_target) if last_target!=null else ""
		var broke:Variant=state.get("last_vault_component_broke")
		vault_last_broken=vault_last_target if broke is bool and broke else (str(broke) if broke is String else "")
		if vault_is_boss:
			vault_exposed=_sprite("vault_poltergeist_exposed")
			vault_exposed_region=_used_region(vault_exposed)
			vault_exposed_action=_sprite("vault_poltergeist_exposed_action")
			vault_exposed_action_region=_used_region(vault_exposed_action)
			for key in ["helm","blade","amulet"]:
				var visual:=_sprite("vault_component_"+key)
				if visual==null:visual=_sprite("component_"+key)
				if visual!=null:
					vault_component_art[key]=visual;vault_component_regions[key]=_used_region(visual)
	enemy_spell=state.last_enemy_spell.duplicate() if (state.morgan or state.mordred or first_bound or not vault_profile.is_empty()) and not cue.is_empty() else {}
	if BINDER_ID in state.party:
		var raw_species:Variant=state.get("binder_species_key")
		bound_species=str(raw_species) if raw_species!=null else ""
		# Display the currently commanded creature only, never an independent
		# party member or an extra HP bar.
		bound_beast=_sprite(bound_species)
		bound_beast_region=_used_region(bound_beast)
		var pending:Variant=state.get("binding_pending")
		var confirmed:Variant=state.get("binding_confirmed")
		binder_success=(pending!=null and not str(pending).is_empty()) or (confirmed!=null and not str(confirmed).is_empty()) or (first_bound and bool(state.get("first_bound_sealed")))
		if str(state.last_actor)==BINDER_ID and state.has_method("move_definition"):
			binder_move=state.move_definition(cue)

	var acting:=str(state.last_actor) if not str(state.last_actor).is_empty() else Techniques.DRAGON
	var animation:="guard" if cue.begins_with("cover:") else cue
	if cue.begins_with("bond:"):
		bond_id=cue.substr(5)
		animation="strike"
	participants=state.last_members.duplicate() if not cue.is_empty() else []
	setup(acting,Color("#b8bbef"),animation,false,state.enemy_hp>0,bool(previous_power.get(acting,false)))
	name="BladesTrioBattleStage"
	for who in state.party:
		var actor_key:=str(who)
		if who==Techniques.MORDRED:actor_key="mordred_berserker_player" if state.ally_helmet_intact else "mordred_berserker_unmasked_player"
		var prefix:="res://assets/blades/practice/"+actor_key
		if who==BINDER_ID:
			normal[who]=_sprite(BINDER_ID)
			powered[who]=normal[who]
			atlases[who]=null;empowered_atlases[who]=null
			for key in ["tag","guard","observe"]:
				var pose:=_sprite(BINDER_ID+"_"+key)
				if pose!=null:binder_poses[key]=pose
			continue
		normal[who]=load(prefix+".png")
		powered[who]=normal[who] if who==Techniques.CHAMP or Techniques.is_finale(who) else load(prefix+"_blade.png")
		atlases[who]=load(prefix+"_action_atlas.png")
		empowered_atlases[who]=atlases[who] if who==Techniques.CHAMP or Techniques.is_finale(who) else load(prefix+"_blade_action_atlas.png")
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
	if first_bound:action_key="first_bound_action"
	if not vault_profile.is_empty():
		action_key=enemy_key+"_action" if _sprite(enemy_key+"_action")!=null else enemy_key+"_attack"
	if not action_key.is_empty() and action_key.is_valid_identifier():
		var action_path:="res://assets/blades/practice/"+action_key+".png"
		if ResourceLoader.exists(action_path):
			foe_action=load(action_path)
			var bitmap:=foe_action.get_image()
			if bitmap!=null:
				if bitmap.is_compressed():bitmap.decompress()
				foe_action_region=Rect2(bitmap.get_used_rect())
			if foe_action_region.size.x<1:foe_action_region=Rect2(Vector2.ZERO,foe_action.get_size())

	if state.morgan or state.mordred or first_bound or not vault_profile.is_empty():
		var windup_key:=str(state.spec.get("enemy_windup_sprite",""))
		if state.mordred:windup_key=enemy_key+"_windup"
		if first_bound:windup_key="first_bound_windup"
		if not vault_profile.is_empty():windup_key=enemy_key+"_windup"
		var windup_path:="res://assets/blades/practice/"+windup_key+".png"
		if windup_key.is_valid_identifier() and ResourceLoader.exists(windup_path):
			foe_windup=load(windup_path)
			var bitmap:=foe_windup.get_image()
			if bitmap!=null:
				if bitmap.is_compressed():bitmap.decompress()
				foe_windup_region=Rect2(bitmap.get_used_rect())
			if foe_windup_region.size.x<1:foe_windup_region=Rect2(Vector2.ZERO,foe_windup.get_size())

	if vault_profile=="secret_vyrden_duel":
		foe_recover=_sprite("secret_vyrden_recover")
		foe_recover_region=_used_region(foe_recover)
	if not state.morgan and not state.mordred and not first_bound and vault_profile.is_empty():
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
	if not bond_id.is_empty():return MoveFX.bond_duration(bond_id)
	if state!=null and str(state.last_actor)==BINDER_ID:
		match combat_cue:
			"binder_observe":return 1.10
			"binder_tag","binder_seal":return 1.28
			"binder_command":return 1.08
		return 1.38
	return _cue_length(move)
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
		# Distinct Camelot cuts: sword pair, dark magic and royal guard,
		# or white-butterfly spellcasters. Common impact is still timed to
		# the actual battle animation, not to the illustration overlay.
		match bond_id:
			"arthur_mordred":
				_audio_at(timeline,_player_time()*.25,"sword_draw","blade",1.05,-6)
				_audio_at(timeline,_player_time()*.60,"sword_clash","bounce",.92,-6)
			"morgan_mordred","morgan_berserker":
				_audio_at(timeline,_player_time()*.24,"gravity","gravity",.83,-6)
				_audio_at(timeline,_player_time()*.59,"fire","fire",.78 if bond_id=="morgan_berserker" else .94,-5)
			"arthur_merlin":
				_audio_at(timeline,_player_time()*.25,"magic_light","ward",1.15,-6)
				_audio_at(timeline,_player_time()*.61,"blade_whoosh","blade",1.03,-6)
			"merlin_vyrden":
				_audio_at(timeline,_player_time()*.28,"magic_light","ward",1.17,-5)
				_audio_at(timeline,_player_time()*.57,"magic_launch","arrow",1.2,-6)

	elif not combat_cue.is_empty():
		if state.last_actor==BINDER_ID:
			var timeline:=create_tween()
			_audio_at(timeline,.08,"magic_light","charge",.94,-7)
			_audio_at(timeline,_player_time()*.45,"magic_launch","blade",1.08,-7)
			_audio_at(timeline,_player_time()*.67,"magic_burst","impact",.91,-7)
		elif state.last_actor==Techniques.CHAMP:
			var timeline:=create_tween()
			_audio_at(timeline,.10,"windup","charge",1.04,-7)
			_audio_at(timeline,.42,"claw" if cue_kind(move)=="strike" else "magic_light","claw" if cue_kind(move)=="strike" else "ward",1.08,-4)
		else:_play_action_audio()
	if not enemy_spell.is_empty():
		var timeline:=create_tween()
		_audio_at(timeline,_player_time()+.08,"windup","charge",.79,-6)
		var cue:="magic_burst" if first_bound or not vault_profile.is_empty() else ("heavy_hit" if state.mordred else ("storm" if enemy_spell.fx=="lightning" else ("magic_burst" if enemy_spell.fx=="needles" else "dust")))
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
	if who==BINDER_ID:
		_binder_draw(at,span,info,animated,p,cover_point)
		return
	var is_alive:=int(info.hp)>0
	var empowered_now:=who!=Techniques.CHAMP and (int(info.active)>0 or (animated and bool(last_powered.get(who,false)) and p<1.0) or (animated and is_bond and p<1.0))
	var frame:=-1
	var moving:=at
	if animated and is_alive and not reduced and p<1.0:
		var phase:=beat(who,move,elapsed,false)
		var sheet:Texture2D=empowered_atlases[who] if empowered_now else atlases[who]
		var cell_size:=DRAGON_FRAME if who in [Techniques.DRAGON,Techniques.JACKET,Techniques.CHAMP] or Techniques.is_finale(who) else FRAME_SIZE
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
			moving=at.lerp(enemy_at,sweep*(.12 if who in [Techniques.VYRDEN,Techniques.MERLIN,Techniques.MORGAN] else .68))+Vector2(0,-span*.16*sweep)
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
	var cell:=DRAGON_FRAME if who in [Techniques.DRAGON,Techniques.JACKET,Techniques.CHAMP] or Techniques.is_finale(who) else FRAME_SIZE
	if frame>=0 and frame>=int(tex.get_width()/cell.x):frame=-1;tex=powered[who] if empowered_now else normal[who]
	var factor:=1.28 if who==Techniques.CHAMP else (1.34 if who==Techniques.DRAGON and empowered_now else (1.22 if who==Techniques.JACKET and empowered_now else 1.0))
	var dims:=Vector2.ONE*span*factor
	var tint:=Color.WHITE if is_alive else Color(.55,.55,.66,.45)
	if who==Techniques.CHAMP and animated and is_alive and not reduced and p<1.0:
		if bond_id=="clover_champ":
			tint.a=1.0-.88*smoothstep(.06,.24,p)*(1.0-smoothstep(.47,.65,p))
		elif move in ["champ_pounce","champ_ambush","champ_fade","champ_guardian","champ_shadow_step","champ_rake"]:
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
		elif _vault_status(who,"vault_rooted"):meter_color=Color("#d6a86d")
		elif _vault_status(who,"vault_charmed"):meter_color=VAULT_VIOLET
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
		if is_alive and not vault_profile.is_empty():_vault_status_marker(who,at-Vector2(0,dims.y*.99),span)
		if who==state.actor() and is_alive:
			draw_arc(at-Vector2(0,span*.10),span*.28,0,TAU,28,Color("#f4d88a"),1.7,true)

func _draw()->void:
	if state==null or size.x<30 or size.y<30:return
	_back()
	var span:=minf(size.x*.23,size.y*.76)
	if vault_is_boss:span*=.88
	var base:=size.y*.95
	var homes:Dictionary={
		state.party[0]:Vector2(size.x*.35,base),
		state.party[1]:Vector2(size.x*.13,base)
	}
	if state.party.size()>2:homes[state.party[2]]=Vector2(size.x*.245,base-span*(.20 if state.party[2]==Techniques.CHAMP else .31))
	var enemy_at:=Vector2(size.x*(.755 if state.invasion or first_bound or vault_is_boss else .78),base)
	var component_homes:=_vault_component_homes()
	# Actual damage/FX follow the resolved target, not a later UI selection.
	var actual_component:=not combat_cue.is_empty() and component_homes.has(vault_last_target)
	var hit_at:Vector2=component_homes[vault_last_target] if actual_component else enemy_at-Vector2(0,span*.50)
	var actor_target:Vector2=hit_at+Vector2(0,span*.50) if actual_component else enemy_at
	var impact_span:=span*.65 if actual_component else span
	var is_bond:=not bond_id.is_empty()
	var length:=_player_time()
	var p:=1.0 if reduced or combat_cue.is_empty() else clampf(elapsed/maxf(.1,length),0,1)
	var spell_p:=clampf((elapsed-length)/MORGAN_CAST_TIME,0.0,1.0) if not enemy_spell.is_empty() else 1.0
	if reduced and not enemy_spell.is_empty():spell_p=.62
	var casting:=not enemy_spell.is_empty() and spell_p>0.0 and spell_p<1.0
	var alpha:=1.0 if int(state.enemy_hp)>0 or vault_profile in ["investigation_clover_duel","secret_vyrden_duel"] else (1.0-smoothstep(.75 if is_bond else .55,.98,p))
	if alpha>.005 and foe!=null and foe_region.size.x>0:
		var striking:bool=foe_action!=null and ((casting and spell_p>=.25) if (state.morgan or state.mordred or first_bound or not vault_profile.is_empty()) else (not state.last_enemy_hits.is_empty() and p>=.58 and p<.96))
		var texture:Texture2D=foe_action if striking else foe
		var region:Rect2=foe_action_region if striking else foe_region
		if first_bound and first_bound_phase>=3 and first_bound_unbound!=null:
			texture=first_bound_unbound;region=first_bound_unbound_region
		if vault_is_boss and vault_phase>=3 and vault_exposed!=null and (reduced or vault_last_broken.is_empty() or p>=.55):
			texture=vault_exposed_action if striking and vault_exposed_action!=null else vault_exposed
			region=vault_exposed_action_region if striking and vault_exposed_action!=null else vault_exposed_region
		if casting and vault_profile=="secret_vyrden_duel" and spell_p>.79 and foe_recover!=null:texture=foe_recover;region=foe_recover_region
		if casting and (spell_p<.25 or (state.mordred and enemy_spell.scope=="none")) and foe_windup!=null:texture=foe_windup;region=foe_windup_region
		if not state.morgan and not state.mordred and not first_bound and vault_profile.is_empty() and not state.last_enemy_hits.is_empty():
			if p>=.42 and p<.58 and foe_windup!=null:texture=foe_windup;region=foe_windup_region
			elif p>=.78 and p<.96 and foe_recover!=null:texture=foe_recover;region=foe_recover_region
		if helmet_before!=null and not reduced and p<.59:texture=helmet_before;region=helmet_before_region
		var fit:=minf(size.x*(.46 if state.invasion or first_bound else .38)/region.size.x,size.y*(.86 if first_bound else (.94 if state.invasion else .86))/region.size.y)
		if not vault_profile.is_empty():
			var width_fraction:=.43 if vault_is_boss or str(state.enemy_texture)=="folklore_afanc" else (.25 if "gnome" in str(state.enemy_texture) or "thief" in str(state.enemy_texture) else .32)
			var height_fraction:=.68 if str(state.enemy_texture)=="folklore_afanc" else (.64 if vault_is_boss else (.52 if "gnome" in str(state.enemy_texture) or "thief" in str(state.enemy_texture) else .61))
			if vault_is_boss and vault_phase>=3:
				# The last relic's fall makes room for the unbound core to
				# expand into the space above it without obscuring the break.
				var growth:=1.0 if reduced or vault_last_broken.is_empty() or combat_cue.is_empty() else smoothstep(.70,.98,p)
				height_fraction=lerpf(.64,.86,growth)
			fit=minf(size.x*width_fraction/region.size.x,size.y*height_fraction/region.size.y)
		var dims:=region.size*fit
		var bob:=0.0 if reduced else sin(elapsed*3.0)*span*.012
		var foe_position:=enemy_at
		if not state.morgan and not state.mordred and not first_bound and vault_profile.is_empty() and p<1 and not state.last_enemy_hits.is_empty():
			bob+=span*.04*sin(p*PI)
			var strike_lunge:=smoothstep(.58,.77,p)*(1.0-smoothstep(.80,.99,p))
			foe_position.x-=minf(span*.34,size.x*.07)*strike_lunge
		if state.mordred and casting and str(enemy_spell.fx) in ["smash","cleave"] and not reduced:
			foe_position.x-=span*.30*smoothstep(.22,.55,spell_p)*(1-smoothstep(.68,.98,spell_p))
		if first_bound and casting and not reduced:
			var flex:=sin(smoothstep(.12,.81,spell_p)*PI)
			foe_position.y-=span*.045*flex
			if str(enemy_spell.scope)=="single":foe_position.x-=span*.19*flex
		if not vault_profile.is_empty() and casting and not reduced:
			var vault_lunge:=smoothstep(.18,.48,spell_p)*(1.0-smoothstep(.68,.97,spell_p))
			var enemy_sprite:=str(state.enemy_texture)
			if "gnome" in enemy_sprite or "thief" in enemy_sprite:
				foe_position.x-=span*.26*vault_lunge
				foe_position.y-=span*.16*sin(vault_lunge*PI*.80)
			elif "mimic" in enemy_sprite:
				foe_position.x-=span*.18*vault_lunge
				bob+=sin(spell_p*30.0)*span*.035*vault_lunge
			else:
				foe_position.y-=span*.05*vault_lunge
				bob+=span*.03*sin(spell_p*TAU)*vault_lunge
		if vault_is_boss:_vault_tethers(component_homes,foe_position-Vector2(0,dims.y*.47),span,alpha,p)
		_shadow(foe_position,dims.x*.66,alpha)
		draw_texture_rect_region(texture,Rect2(foe_position-Vector2(dims.x*.5,dims.y+bob),dims),region,Color(1,1,1,alpha))
		if state.invasion and state.round_number%3==2 and int(state.enemy_hp)>0:
			draw_arc(foe_position-Vector2(0,dims.y*.38), minf(dims.x*.42,dims.y*.58),-2.8,.2,28,Color(.94,.68,.31,.74),2.1,true)
		if first_bound:_first_bound_runes(foe_position,dims,span,alpha)
		if vault_is_boss:_vault_boss_aura(foe_position,dims,span,alpha)
		elif not vault_profile.is_empty() and p>=1.0 and not casting:_vault_enemy_stance(foe_position,dims,span,alpha)
		if p>=1 or reduced:_meter(enemy_at-Vector2(0,dims.y+6),dims.x*.58,float(state.enemy_hp)/float(state.enemy_max),Color("#e88373"))
		if state.mordred and helmet_before!=null and p>=.59 and p<1.0:_helmet_burst(enemy_at-Vector2(0,dims.y*.80),span,p,.59)
		if state.mordred and state.helmet_intact:_diamond(enemy_at-Vector2(0,dims.y+13),span*.043,Color("#f2d6ab"))
	if vault_is_boss:_vault_draw_components(component_homes,p,span)
	# Backmost party member first; the two front sprites don't cover its feet.
	var draw_order:Array=state.party.duplicate();draw_order.reverse()
	for who in draw_order:
		_fighter_draw(who,homes[who],span,who in participants,is_bond,p,actor_target,homes.get(combat_cue.substr(6),homes[who]))
	if not reduced and not combat_cue.is_empty():
		_floating_hit(hit_at+Vector2(0,span*.19 if actual_component else -span*.22),int(state.last_damage),impact_span,p,Color("#ffdf9b"),.73 if is_bond else MoveFX.contact_at(move))
		if state.last_damage>0 and not is_bond:_impact_echo(hit_at if actual_component else enemy_at-Vector2(0,span*.45),impact_span,p,Color("#ffdf9b"))
		for who in state.last_enemy_hits:
			if homes.has(who):
				var target_point:Vector2=homes[who]-Vector2(0,span*.61)
				if casting:_floating_hit(target_point,int(state.last_enemy_hits[who]),span,spell_p,Color("#ffa8a8"),.45)
				elif not state.morgan and not state.mordred and not first_bound and (vault_profile.is_empty() or enemy_spell.is_empty()):_floating_hit(target_point,int(state.last_enemy_hits[who]),span,p,Color("#ffa8a8"),.67)
	if not vault_profile.is_empty() and enemy_spell.is_empty() and not state.last_enemy_hits.is_empty() and p>.56 and p<1.0:
		_vault_reaction_fx(homes,span,p)
	if p>=1.0:
		if casting:
			if first_bound:_first_bound_attack_fx(enemy_at,homes,span,spell_p)
			elif not vault_profile.is_empty():_vault_attack_fx(enemy_at,homes,span,spell_p)
			elif state.mordred:_mordred_attack_fx(enemy_at,homes,span,spell_p)
			else:_morgan_spell_fx(enemy_at,homes,span,spell_p)
		if reduced and str(state.last_actor)==BINDER_ID and homes.has(BINDER_ID) and not combat_cue.is_empty():
			_binder_fx(homes[BINDER_ID],actor_target,span,.68,true)
		return
	var hit:=sin(smoothstep(.38,.96,p)*PI) if is_bond else sin(smoothstep(.18,.90,p)*PI)
	var target:=hit_at
	if is_bond:MoveFX.bond(self,bond_id,homes,participants,target,span,p,reduced)
	elif combat_cue.begins_with("cover:") and homes.has(combat_cue.substr(6)):
		var protected:Vector2=homes[combat_cue.substr(6)]
		MoveFX.shield(self,protected+Vector2(span*.18,-span*.42),span,p,MoveFX.color(str(state.last_actor)),"parry")
	elif state.last_actor in homes and state.last_actor!=BINDER_ID:
		MoveFX.effect(self,str(state.last_actor),move,homes[state.last_actor],target,impact_span,p,int(state.last_damage),reduced,bool(last_powered.get(state.last_actor,false)) or move=="activate")
	if is_bond and bond_id=="clover_champ":
		var clover_origin:Vector2=homes[Techniques.DRAGON]-Vector2(0,span*.37)
		var blaze:=smoothstep(.36,.49,p)*(1.0-smoothstep(.79,.99,p))
		_flame_plume(clover_origin.lerp(target,smoothstep(.31,.59,p)),span*1.25,Vector2(.72,-.24),p*8.0,blaze,9,.28,.76)
		var strike:=smoothstep(.66,.74,p)*(1.0-smoothstep(.87,1.0,p))
		var slash_size:=Vector2(span*1.90,span*1.08)*(0.55+0.45*smoothstep(.60,.75,p))
		if strike>.01:
			draw_texture_rect(CHAMP_BOND_FX,Rect2(target-slash_size*.5,slash_size),false,Color(1,1,1,strike))
			_rays(target,span*.72,14,-PI,TAU,p,FIRE_EDGE,strike)
			_flames(actor_target,span*1.05,p,strike*.83)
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
		if last_actor==BINDER_ID:
			_binder_fx(origin,actor_target,span,p,false)
		elif last_actor==Techniques.CHAMP:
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
		if not state.morgan and not state.mordred and not first_bound and vault_profile.is_empty() and not state.last_enemy_hits.is_empty() and p>.60:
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

# The binder has only one slot. His beast appears as a temporary projection
# during its actual commanded move and has no separate health or target marker.
func _binder_draw(at:Vector2,span:float,info:Dictionary,animated:bool,p:float,cover_point:Vector2)->void:
	var alive:=int(info.hp)>0
	var moving:=at
	var pose:="tag"
	if combat_cue=="binder_observe":pose="observe"
	elif combat_cue=="guard" or combat_cue.begins_with("cover:"):pose="guard"
	var action_window:=animated and alive and not reduced and p>.12 and p<.83
	var tex:Texture2D=binder_poses.get(pose,normal[BINDER_ID]) if action_window else normal[BINDER_ID]
	if tex==null:return
	if action_window:
		if combat_cue.begins_with("cover:"):
			moving=at.lerp(cover_point+Vector2(span*.20,0),MoveFX.pulse(p,.04,.25,.68,.96))
		else:
			var gesture:=sin(p*PI)
			moving+=Vector2(-span*.025*gesture,-span*.025*gesture)
	elif alive and not reduced:
		moving.y-=sin(elapsed*2.75)*span*.010
	if state.last_enemy_hits.has(BINDER_ID) and not reduced and not combat_cue.is_empty():
		var retaliation:=clampf((elapsed-_player_time())/MORGAN_CAST_TIME,0,1) if not enemy_spell.is_empty() else clampf((p-.60)/.40,0,1)
		moving-=MoveFX.recoil(retaliation,int(state.last_enemy_hits[BINDER_ID])>0,span)
	var tint:=Color.WHITE if alive else Color(.55,.55,.66,.45)
	var dims:=Vector2.ONE*span
	if not alive:dims.y*=.72
	_shadow(at,span,1.0 if alive else .35)
	draw_texture_rect(tex,Rect2(moving-Vector2(dims.x*.50,dims.y*.985),dims),false,tint)
	if p>=1.0 or reduced:
		var meter_tint:=Color("#d6a86d") if _vault_status(BINDER_ID,"vault_rooted") else (VAULT_VIOLET if _vault_status(BINDER_ID,"vault_charmed") else Color("#a4d8bc"))
		_meter(at-Vector2(0,dims.y*.99),span*.42,float(info.hp)/float(info.max_hp),meter_tint)
		if alive and not vault_profile.is_empty():_vault_status_marker(BINDER_ID,at-Vector2(0,dims.y*.99),span)
		if state.actor()==BINDER_ID and alive:
			draw_arc(at-Vector2(0,span*.10),span*.28,0,TAU,28,Color("#f4d88a"),1.7,true)

# Abstract red glyphs on small parchment tags. The marks are original visual
# motifs, not text or labels; the quest's dialogue supplies the meaning.
func _paper_seal(at:Vector2,span:float,rotation:float,alpha:float)->void:
	if alpha<=.005:return
	var half:=Vector2(span*.060,span*.110)
	draw_set_transform(at,rotation)
	var points:=PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y*.84),Vector2(half.x*.60,half.y),Vector2(-half.x,half.y)])
	draw_colored_polygon(points,Color(SEAL_PAPER,alpha))
	var outline:=points.duplicate();outline.append(points[0])
	draw_polyline(outline,Color(SEAL_INK,alpha),maxf(1,span*.009),true)
	draw_line(Vector2(0,-half.y*.65),Vector2(0,half.y*.65),Color(SEAL_INK,alpha),maxf(1,span*.012),true)
	for i in 3:
		var y:=half.y*(-.50+.5*i)
		draw_polyline(PackedVector2Array([Vector2(-half.x*.60,y-.10*half.y),Vector2(0,y+.13*half.y),Vector2(half.x*.59,y-.10*half.y)]),Color(SEAL_INK,alpha),maxf(1,span*.009),true)
	draw_set_transform(Vector2.ZERO)

func _seal_circle(at:Vector2,r:float,color:Color,alpha:float,angle:float)->void:
	if alpha<=.005:return
	draw_arc(at,r,0,TAU,48,Color(color,alpha*.68),maxf(1,r*.045),true)
	draw_arc(at,r*.86,0,TAU,48,Color(color,alpha*.34),maxf(1,r*.025),true)
	for i in 6:
		var a:=angle+i*TAU/6
		var v:=Vector2.from_angle(a)*r
		_diamond(at+v,maxf(1.5,r*.045),Color(color,alpha))
		draw_line(at+v*.73,at+v*.86,Color(color,alpha*.65),maxf(1,r*.022),true)

func _beast_tint()->Color:
	if bound_species in ["tremor_bunyip","tremor_hippocampus","tremor_kelpie","tremor_kappa","tremor_makara","tremor_selkie","tremor_ahuizotl"]:return Color("#70d8dd")
	if bound_species in ["tremor_anzu","tremor_tengu","tremor_griffin","tremor_simurgh"]:return Color("#cbe8c6")
	if bound_species in ["tremor_wisp","tremor_basilisk","tremor_chimera","tremor_bonnacon","tremor_cockatrice"]:return Color("#ffb665")
	if bound_species in ["tremor_kitsune","tremor_nuckelavee","tremor_nekomata","tremor_puca","tremor_catsith"]:return Color("#c5b3fb")
	return SEAL_LIGHT

func _binder_fx(origin:Vector2,enemy_at:Vector2,span:float,p:float,still:bool)->void:
	if combat_cue in ["guard","strike"] or combat_cue.begins_with("cover:"):return
	var from:=origin-Vector2(-span*.16,span*.60)
	var target:=enemy_at-Vector2(0,span*.48)
	var tint:=_beast_tint()
	var surge:=smoothstep(.22,.50,p)*(1.0-smoothstep(.78,.99,p))
	if still:surge=.75
	if combat_cue in ["binder_observe","binder_tag","binder_seal"]:
		var progress:=smoothstep(.18,.60,p)
		var landing:=from.lerp(target,progress)+Vector2(0,-span*.20*sin(progress*PI))
		if still:landing=target
		var visible:=smoothstep(.06,.19,p)*(1.0-smoothstep(.82,.99,p)) if not still else .82
		if combat_cue=="binder_observe":
			_seal_circle(target,span*.27,Color("#b0e9ec"),surge,p*TAU*.24)
			_oval(target,Vector2(span*.36,span*.16),Color("#b0e9ec",surge*.50),maxf(1,span*.013))
			_diamond(from,span*.042,Color(SEAL_LIGHT,visible))
		else:
			_paper_seal(landing,span*1.3,-.35+.7*sin(progress*PI),visible)
			if progress>.70 or still:
				var seal_tint:=Color("#94e4bf") if binder_success else SEAL_LIGHT
				_seal_circle(target,span*.35,seal_tint,surge,p*TAU*.20)
				for i in 4:
					var a:=float(i)*TAU/4+p*.36
					_paper_seal(target+Vector2.from_angle(a)*span*.37,span*.70,a-PI/2,surge*.80)
				_rays(target,span*.52,12,-PI,TAU,p,seal_tint,surge*.63)
		return
	# A spirit projection uses the already collected species art. All combat
	# remains attributed to Binder, and this visual is gone before the HUD
	# returns; reduced motion uses a stationary compact echo by his slot.
	var kind:=str(binder_move.get("kind",""))
	var offensive:=kind in ["damage","weaken","slow"]
	var command:=combat_cue=="binder_command"
	var ranged:=str(binder_move.get("cue","")) in ["ranged","magic","fire","breath","projectile"]
	if combat_cue in ["cockatrice_gaze","basilisk_gaze","tengu_air","bonnacon_dust","kelpie_current","chimera_flame","nuckelavee_breath","nuckelavee_dread","anzu_storm","redcap_roar","leucrocota_mimic"]:ranged=true
	var reveal:=smoothstep(.10,.30,p)*(1.0-smoothstep(.77,.98,p)) if not still else .66
	var travel:=smoothstep(.28,.55,p)*(1.0-smoothstep(.65,.94,p)) if offensive and not ranged and not still else 0.0
	var home:=origin+Vector2(span*.28,-span*.02)
	var at:=home.lerp(enemy_at-Vector2(span*.22,0),travel*.88)
	at.x=clampf(at.x,span*.20,size.x-span*.20)
	if bound_beast!=null and bound_beast_region.has_area() and reveal>.01:
		var fit:=minf(span*.91/bound_beast_region.size.x,span*.67/bound_beast_region.size.y)
		if still:fit*=.70
		var dims:=bound_beast_region.size*fit
		draw_set_transform(at,0,Vector2(-1,1))
		draw_texture_rect_region(bound_beast,Rect2(-dims.x*.50,-dims.y,dims.x,dims.y),bound_beast_region,Color(1,1,1,reveal*.92))
		draw_set_transform(Vector2.ZERO)
		_oval(at,Vector2(dims.x*.56,span*.09),Color(tint,reveal*.72),maxf(1,span*.010))
		_paper_seal(at-Vector2(0,dims.y*.80),span*.58,-.11,reveal)
	_paper_seal(from,span*.70,.20,reveal*.75)
	if offensive:
		_seal_circle(target,span*.25,tint,surge,p*TAU*.24)
		if bound_species in ["tremor_anzu","tremor_tengu","tremor_griffin","tremor_simurgh"]:
			_crescent(target,span*.41,-2.7,1.2,span*.075,tint,Color.WHITE,surge)
		elif bound_species in ["tremor_bunyip","tremor_hippocampus","tremor_kelpie","tremor_kappa","tremor_makara","tremor_selkie","tremor_ahuizotl"]:
			for i in 3:_oval(target+Vector2(0,float(i)*span*.07),Vector2(span*(.25+.10*i),span*.09),Color(tint,surge*.76),maxf(1,span*.012))
		else:
			_rays(target,span*.38,10,-PI,TAU,p,tint,surge)
	elif kind in ["guard","ward","heal"] or command:
		_seal_circle(origin-Vector2(0,span*.40),span*.30,tint,surge,p*TAU*.22)
		_oval(origin,Vector2(span*.38,span*.08),Color(tint,surge*.8),maxf(1,span*.014))

# The First Bound progressively sheds seals; the telegraph stays below the
# health meter and never paints across the move controls.
func _first_bound_runes(at:Vector2,dims:Vector2,span:float,alpha:float)->void:
	if alpha<=.01:return
	var center:=at-Vector2(0,dims.y*.42)
	var pulse:=.72 if reduced else .72+.17*sin(elapsed*3.1)
	var n:=maxi(0,4-first_bound_phase)
	var tint:=SEAL_LIGHT if first_bound_seal_ready else (Color("#f29e70") if first_bound_phase>=3 else Color("#b8d1cf"))
	for i in n:
		var angle:=-PI*.82+PI*1.64*(float(i)+.5)/float(n)
		var tag_at:=center+Vector2(cos(angle)*dims.x*.41,sin(angle)*dims.y*.29)
		_paper_seal(tag_at,span*.75,angle*.34,alpha*pulse*.88)
	if first_bound_seal_ready:
		_seal_circle(center,minf(dims.x*.37,dims.y*.38),tint,alpha*pulse*.74,elapsed*.6 if not reduced else 0)
	elif first_bound_phase>=3:
		_oval(at,Vector2(dims.x*.41,span*.07),Color(tint,alpha*pulse*.64),maxf(1,span*.014))

func _first_bound_attack_fx(enemy_at:Vector2,homes:Dictionary,span:float,p:float)->void:
	var kind:=str(enemy_spell.get("fx",""))
	var scope:=str(enemy_spell.get("scope",""))
	var from:=enemy_at-Vector2(0,span*.57)
	var charge:=smoothstep(.04,.26,p)*(1.0-smoothstep(.35,.54,p))
	var impact:=smoothstep(.33,.53,p)*(1.0-smoothstep(.74,.99,p))
	var tint:=Color("#f2ac76") if first_bound_phase>=3 else SEAL_LIGHT
	_seal_circle(from,span*.37,tint,charge,p*TAU*.2)
	if scope=="none":
		_seal_circle(from,span*.47,tint,impact,p*TAU*.30)
		for i in 5:
			var a:=float(i)*TAU/5+p*.5
			_paper_seal(from+Vector2.from_angle(a)*span*.44,span*.82,a,impact)
		return
	for who in state.last_enemy_hits:
		if not homes.has(who):continue
		var at:Vector2=homes[who]-Vector2(0,span*.40)
		var progress:=smoothstep(.24,.53,p)
		if kind in ["sigil_wave","binding_storm","last_resolve"]:
			var traveling:=from.lerp(at,progress)
			_seal_circle(traveling,span*.24,tint,impact,p*TAU*.20)
			_paper_seal(traveling,span*.85,.38,impact*.86)
			if kind=="binding_storm":
				for i in 3:_paper_seal(at+Vector2(-.14+.14*i,-.12)*span,span*.73,float(i-1)*.52,impact)
		else:
			_paper_seal(at-Vector2(0,span*.26),span*1.06,-.12,impact)
			_crescent(at,span*.37,-2.8,.40,span*.07,tint,SEAL_PAPER,impact)
		_seal_circle(at,span*.30,tint,impact*.76,p*TAU*.20)
		_rays(at,span*.40,8,-PI,TAU,p,tint,impact*.75)

# The relics are presentation-only: their three model targets get compact
# visual positions independent of the boss body. Selection remains in the
# actual accessible battle controls, not invisible CanvasItem hit regions.
func _vault_component_homes()->Dictionary:
	if not vault_is_boss:return {}
	var positions:Dictionary={}
	for i in 3:
		var key:=str(["helm","blade","amulet"][i])
		var orbit:=Vector2.ZERO if reduced else Vector2(cos(elapsed*2.1+float(i)*2.0)*size.x*.008,sin(elapsed*2.1+float(i)*2.0)*size.y*.012)
		positions[key]=Vector2(size.x*(.57+.18*i),size.y*.17)+orbit
	return positions

func _vault_selected()->String:
	var value:Variant=state.get("vault_target")
	return str(value) if value!=null else ""

func _vault_draw_components(positions:Dictionary,p:float,span:float)->void:
	if positions.is_empty():return
	var selected:=_vault_selected()
	var icon_span:=minf(size.x*.105,size.y*.175)
	for key in ["helm","blade","amulet"]:
		var row:Dictionary=vault_components.get(key,{})
		if row.is_empty():continue
		var hp:=int(row.get("hp",0))
		var breaking:bool=hp<=0 and vault_last_broken==key and not combat_cue.is_empty() and not reduced and p<.98
		if hp<=0 and not breaking:continue
		var at:Vector2=positions[key]
		var vanish:=smoothstep(.53,.93,p) if breaking else 0.0
		var opacity:=1.0-vanish
		var radius:=icon_span*.56
		# Dark outline and soft rim make small silhouettes legible over gold
		# architecture or the boss glow. No extra party meters or hitboxes.
		if opacity>.01:
			draw_circle(at,radius,Color(.06,.045,.095,.78*opacity))
			draw_arc(at,radius,0,TAU,32,Color(VAULT_GOLD,opacity*.58),maxf(1,span*.009),true)
			var tex:Texture2D=vault_component_art.get(key)
			var region:Rect2=vault_component_regions.get(key,Rect2())
			if tex!=null and region.has_area():
				var factor:=minf(icon_span*.92/region.size.x,icon_span*.92/region.size.y)
				var dims:=region.size*factor
				draw_texture_rect_region(tex,Rect2(at-dims*.5,dims),region,Color(1,1,1,opacity))
			else:
				# Export-safe fallback: preserve visual target identity even
				# if a development build has not imported its art yet.
				var tint:=VAULT_VIOLET if key=="amulet" else VAULT_GOLD
				_diamond(at,icon_span*.31,Color(tint,opacity))
			if key==selected and hp>0:
				draw_arc(at,radius+3,0,TAU,32,Color("#fbe8ae"),maxf(1.8,span*.015),true)
				var arrow:=Vector2(at.x,at.y+radius-maxf(2,span*.016))
				draw_colored_polygon(PackedVector2Array([arrow+Vector2(0,-4),arrow+Vector2(-4,1),arrow+Vector2(4,1)]),Color("#fcdfa1"))
			_meter(at-Vector2(0,radius+7),icon_span*1.06,float(hp)/maxf(1.0,float(row.get("max_hp",1))),Color("#cfa1f2") if key=="amulet" else Color("#e9bd81"))
		if breaking:
			var pulse:=smoothstep(.50,.64,p)*(1.0-smoothstep(.78,.98,p))
			_rays(at,radius*1.08,9,-PI,TAU,p,VAULT_GOLD,pulse)
			for i in 5:
				var angle:=float(i)*TAU/5+.24
				var chip_at:=at+Vector2.from_angle(angle)*radius*(.35+.90*vanish)
				_diamond(chip_at,maxf(1.2,radius*.12*(1.0-vanish)),Color(VAULT_GOLD,pulse))

func _vault_boss_aura(at:Vector2,dims:Vector2,span:float,alpha:float)->void:
	var pulse:=.7 if reduced else .7+.18*sin(elapsed*2.8)
	var tint:=VAULT_VIOLET if vault_phase>=3 else VAULT_GOLD.lerp(VAULT_VIOLET,.45 if vault_phase==2 else 0.0)
	var core:=at-Vector2(0,dims.y*.44)
	if vault_phase>=3:
		_seal_circle(core,minf(dims.x*.34,dims.y*.34),tint,alpha*pulse*.54,0.0 if reduced else elapsed*.36)
	else:
		if vault_phase==2:
			_oval(core,Vector2(dims.x*.37,dims.y*.23),Color(tint,alpha*pulse*.42),maxf(1,span*.014))
		var count:=0
		for row in vault_components.values():
			if int(row.get("hp",0))>0:count+=1
		for i in count:
			var a:=float(i)*TAU/maxi(1,count)
			var shift:=Vector2(cos(a),sin(a))*minf(dims.x,dims.y)*.32
			_diamond(core+shift,maxf(2,span*.030),Color(VAULT_GOLD,alpha*pulse*.76))
	if _vault_selected() not in ["helm","blade","amulet"]:
		_oval(at,Vector2(dims.x*.44,span*.075),Color("#fbe8ae",alpha*.86),maxf(1.5,span*.014))

# Distinct enemy mechanisms that map to the resolved spell and recipients.
# Charge and recovery play on the enemy side; direct effects reach only the
# allies that the model actually hit (including interception).
func _vault_attack_fx(enemy_at:Vector2,homes:Dictionary,span:float,p:float)->void:
	var fx:=str(enemy_spell.get("fx",""))
	var scope:=str(enemy_spell.get("scope",""))
	var origin:=enemy_at-Vector2(0,span*.40)
	var charge:=smoothstep(.03,.27,p)*(1.0-smoothstep(.33,.52,p))
	var impact:=smoothstep(.34,.52,p)*(1.0-smoothstep(.72,.99,p))
	var tint:=VAULT_VIOLET if fx in ["enchanted_wave","enchanted_misfire","mimic_lure","stolen_charm","poltergeist_amulet","poltergeist_storm","poltergeist_core"] else VAULT_GOLD
	if fx.begins_with("inv_"):
		var colors:Dictionary={"inv_rail":Color("#9ce5f2"),"inv_knight":VAULT_GOLD,"inv_mirror":Color("#d8b4ff"),"inv_lantern":Color("#a6ee80"),"inv_bell":Color("#65b8ef"),"inv_doppel":Color("#ee6caa"),"inv_duel":Color("#ac7be1"),"inv_dance":Color("#f18ac7"),"inv_afanc":Color("#53d2ec"),"inv_vyrden":Color("#75b7fa")}
		tint=colors.get(fx,VAULT_GOLD)
		_seal_circle(origin,span*.26,tint,charge,p*.36)
		_rays(origin,span*.27,10,-PI,TAU,p,tint,charge*.75)
	elif fx.begins_with("poltergeist_"):
		var key:=fx.trim_prefix("poltergeist_")
		var positions:=_vault_component_homes()
		if positions.has(key) and int(vault_components.get(key,{}).get("hp",0))>0:origin=positions[key]
		_seal_circle(origin,span*.22,tint,charge,p*.5)
	elif fx in ["stolen_charm","gnome_ward","enchanted_wave","enchanted_misfire","mimic_lure"]:
		_oval(origin,Vector2(span*.24,span*.12),Color(tint,charge*.72),maxf(1,span*.012))
		_rays(origin,span*.29,8,-PI,TAU,p,tint,charge)
	else:
		_crescent(origin+Vector2(-span*.11,0),span*.21,-2.4,.60,span*.04,tint,Color.WHITE,charge)
	if fx=="inv_vyrden":_butterflies(origin,span*.38,p*2.0,maxf(charge,impact),false)
	if scope=="none":
		_seal_circle(origin,span*.31,tint,impact,p*.24)
		_rays(origin,span*.37,10,-PI,TAU,p,tint,impact*.70)
		if fx in ["gnome_recover","gnome_ward","poltergeist_charge"]:
			_oval(enemy_at,Vector2(span*.30,span*.07),Color(tint,impact),maxf(1,span*.016))
		return
	for who in state.last_enemy_hits:
		if not homes.has(who):continue
		var target:Vector2=homes[who]-Vector2(0,span*.39)
		if fx=="inv_vyrden":
			var point:=origin.lerp(target,smoothstep(.2,.60,p))
			_butterflies(point,span*.35,p*3.0,impact,false)
			_rays(target,span*.31,9,-PI,TAU,p,tint,impact)
		elif fx=="inv_rail":
			var point:=origin.lerp(target,smoothstep(.32,.55,p))
			for i in 3:
				var shift:=Vector2(0,(i-1)*span*.10)
				draw_line(point+shift+Vector2(span*.19,0),point+shift-Vector2(span*.20,0),Color(tint,impact),maxf(1,span*.021),true)
			_rays(target,span*.35,8,-PI,TAU,p,tint,impact)
		elif fx in ["inv_mirror","inv_doppel"]:
			_diamond(target,span*.18,Color(tint,impact*.65))
			_rays(target,span*.45,12,-PI,TAU,p,tint,impact)
		elif fx=="inv_lantern":
			_seal_circle(target,span*.28,tint,impact,p*.6)
			for i in 5:_diamond(target+Vector2(cos(i*TAU/5+p),sin(i*TAU/5+p))*span*.22,span*.04,Color(tint,impact))
		elif fx=="inv_dance":
			_seal_circle(target,span*.28,tint,impact,p*1.4)
			for i in 5:
				var a:=i*TAU/5.0+p*2.5
				var at:=target+Vector2(cos(a),sin(a))*span*.24
				_diamond(at,span*.055,Color(tint,impact))
			_rays(target,span*.38,8,-PI,TAU,p,tint,impact)
		elif fx in ["inv_bell","inv_afanc"]:
			for i in 3:
				_oval(target,Vector2(span*(.19+i*.11),span*(.08+i*.044)),Color(tint,impact*(1.0-i*.18)),maxf(1,span*.014))
			_rays(target,span*.36,8,-PI,TAU,p,tint,impact)
		elif fx in ["gnome_rush","armored_strike","poltergeist_blade","inv_knight","inv_duel"]:
			_crescent(target,span*.38,-2.6,.8,span*.085,tint,Color.WHITE,impact)
			_rays(target,span*.32,8,-PI,TAU,p,tint,impact*.73)
		elif fx=="mimic_bite":
			# The two jaw arcs close in a short snap rather than a normal
			# weapon lunge; teeth remain abstract and small.
			var close:=smoothstep(.30,.57,p)
			for sign in [-1.0,1.0]:
				var jaw:=target+Vector2(0,sign*span*.18*(1.0-close))
				var jaw_start:=.10 if sign<0 else PI+.10
				_crescent(jaw,span*.31,jaw_start,jaw_start+PI-.20,span*.055,Color("#efa994"),Color("#f9e3bd"),impact)
		elif fx=="mimic_grip":
			for i in 4:
				var point:=origin.lerp(target,float(i+1)/5.0)
				_oval(point,Vector2(span*.085,span*.040),Color("#c4a97a",impact),maxf(1,span*.017))
			_seal_circle(target,span*.22,Color("#c4a97a"),impact,p*.22)
		elif fx in ["poltergeist_helm","poltergeist_core"]:
			_crescent(target,span*.42,-PI,.48,span*.12,VAULT_GOLD,Color.WHITE,impact)
			_oval(target,Vector2(span*.33,span*.14),Color(tint,impact*.74),maxf(1,span*.023))
			_rays(target,span*.46,13,-PI,TAU,p,tint,impact)
		else:
			var progress:=smoothstep(.22,.55,p)
			var travel:=origin.lerp(target,progress)
			_seal_circle(travel,span*.19,tint,impact,p*.42)
			_rays(travel,span*.24,7,-PI,TAU,p,tint,impact)
			_oval(target,Vector2(span*.31,span*.14),Color(tint,impact*.72),maxf(1,span*.016))
			_rays(target,span*.35,10,-PI,TAU,p,tint,impact)

func _vault_status(who:String,key:String)->bool:
	if vault_profile.is_empty():return false
	var active:Variant=state.get(key)
	return active is Dictionary and int(active.get(who,0))>=int(state.round_number)

func _vault_status_marker(who:String,at:Vector2,span:float)->void:
	if _vault_status(who,"vault_rooted"):_diamond(at-Vector2(span*.255,0),span*.026,Color("#d6a86d"))
	if _vault_status(who,"vault_charmed"):_diamond(at+Vector2(span*.255,0),span*.026,VAULT_VIOLET)
	if _vault_status(who,"vault_deceived"):_diamond(at+Vector2(span*.255,0),span*.026,Color("#ee6caa"))

func _vault_reaction_fx(homes:Dictionary,span:float,p:float)->void:
	# Blade and false-treasure reactions occur immediately on a player hit,
	# not on a separate enemy turn. Keep their response on that timeline.
	var alpha:=smoothstep(.56,.67,p)*(1.0-smoothstep(.82,.99,p))
	for who in state.last_enemy_hits:
		if not homes.has(who):continue
		var at:Vector2=homes[who]-Vector2(0,span*.38)
		_crescent(at,span*.30,-2.5,.60,span*.065,VAULT_GOLD,Color.WHITE,alpha)
		_rays(at,span*.32,7,-PI,TAU,p,VAULT_GOLD,alpha*.68)

func _vault_enemy_stance(at:Vector2,dims:Vector2,span:float,alpha:float)->void:
	if not state.has_method("next_spell") or int(state.enemy_hp)<=0:return
	var spell:Dictionary=state.next_spell()
	var id:=str(spell.get("id",""))
	var center:=at-Vector2(0,dims.y*.43)
	var pulse:=.55 if reduced else .55+.14*sin(elapsed*2.4)
	if id in ["gnome_ward","enchanted_wave","knight_oath","mirror_reflect","doppel_guard","duel_wing"]:
		var tint:=VAULT_GOLD if id in ["gnome_ward","knight_oath"] else VAULT_VIOLET
		_oval(center,Vector2(dims.x*.56,dims.y*.48),Color(tint,alpha*pulse),maxf(1.2,span*.014))
		_diamond(center-Vector2(0,dims.y*.32),span*.035,Color(tint,alpha*pulse))
	elif id in ["enchanted_misfire","knight_open","mirror_shatter","train_brake","lantern_dim","doppel_open"]:
		# Broken arc explicitly contrasts the intact enchantment.
		draw_arc(center,minf(dims.x*.48,dims.y*.45),-.6,2.1,24,Color(VAULT_VIOLET,alpha*pulse*.58),maxf(1.1,span*.012),true)
	elif id=="mimic_lure":
		_diamond(center,span*.034,Color(VAULT_GOLD,alpha*pulse))

func _vault_tethers(positions:Dictionary,center:Vector2,span:float,alpha:float,p:float)->void:
	for key in positions:
		var row:Dictionary=vault_components.get(key,{})
		if row.is_empty():continue
		var active:=int(row.get("hp",0))>0
		var breaking:bool=not active and key==vault_last_broken and not reduced and not combat_cue.is_empty() and p<.98
		if not active and not breaking:continue
		var opacity:=alpha*.28*(1.0-smoothstep(.50,.90,p)) if breaking else alpha*.30
		var from:Vector2=positions[key]+Vector2(0,size.y*.05)
		var drift:=0.0 if reduced else sin(elapsed*2.1+float(positions.keys().find(key)))*span*.025
		var points:=PackedVector2Array([from,from.lerp(center,.30)+Vector2(drift,-span*.025),from.lerp(center,.60)+Vector2(-drift,span*.025),center])
		var tint:=Color("#81e1c2") if key=="amulet" else (VAULT_VIOLET if key=="blade" else VAULT_GOLD)
		draw_polyline(points,Color(tint,opacity),maxf(1.6,span*.021),true)
