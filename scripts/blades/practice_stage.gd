extends Control
## Draw-only choreography for the separate, no-save Blades practice drill.
## Positions are normalized to the stage, so the same cues work beside the
## compact landscape HUD. Approved idle textures and new on-model action art share a foot anchor.
const Techniques := preload("res://scripts/blades/techniques.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const MoveFX := preload("res://scripts/blades/combat_fx.gd")
const CRIMSON_WAVE_PATH := "res://assets/blades/practice/crimson_cataclysm_wave.webp"
const CRIMSON_IMPACT_PATH := "res://assets/blades/practice/crimson_cataclysm_impact.webp"
const GOLDEN_HORIZON_WAVE := preload("res://assets/blades/practice/golden_horizon_wave.webp")
const GOLDEN_HORIZON_IMPACT := preload("res://assets/blades/practice/golden_horizon_impact.webp")
const TRUE_NATURE_ORB := preload("res://assets/blades/practice/magics_true_nature_orb.webp")
const TRUE_NATURE_IMPACT := preload("res://assets/blades/practice/magics_true_nature_impact.webp")
const TEMPEST_IGNITION := preload("res://assets/blades/practice/fafnirs_tempest_ignition.webp")
const TEMPEST_FLAMES := preload("res://assets/blades/practice/fafnirs_tempest_flames.webp")
const KICK_ATLAS := preload("res://assets/blades/practice/calysta_kick_atlas.png")
const BREATH_ATLAS := preload("res://assets/blades/practice/clover_breath_atlas.png")
const CLAW_IDLE := preload("res://assets/blades/practice/ch12_clover_claw.png")
const CLAW_ATLAS := preload("res://assets/blades/practice/ch12_clover_claw_action_atlas.png")
const CALYSTA := preload("res://assets/blades/practice/calysta.png")
const CLOVER := preload("res://assets/blades/practice/clover.png")
const CALYSTA_ACTIONS := preload("res://assets/blades/practice/calysta_action_atlas.png")
const CLOVER_ACTIONS := preload("res://assets/blades/practice/clover_action_atlas.png")
const CALYSTA_BLADE := preload("res://assets/blades/practice/calysta_blade.png")
const CLOVER_BLADE := preload("res://assets/blades/practice/clover_blade.png")
const CALYSTA_BLADE_ACTIONS := preload("res://assets/blades/practice/calysta_blade_action_atlas.png")
const CLOVER_BLADE_ACTIONS := preload("res://assets/blades/practice/clover_blade_action_atlas.png")
const DRAGON_IDLE := preload("res://assets/blades/practice/clover_dragon.png")
const DRAGON_ACTIONS := preload("res://assets/blades/practice/clover_dragon_action_atlas.png")
const DRAGON_BLADE := preload("res://assets/blades/practice/clover_dragon_blade.png")
const DRAGON_BLADE_ACTIONS := preload("res://assets/blades/practice/clover_dragon_blade_action_atlas.png")
const JACKET_IDLE := preload("res://assets/blades/practice/calysta_jacket.png")
const JACKET_ACTIONS := preload("res://assets/blades/practice/calysta_jacket_action_atlas.png")
const JACKET_BLADE := preload("res://assets/blades/practice/calysta_jacket_blade.png")
const JACKET_BLADE_ACTIONS := preload("res://assets/blades/practice/calysta_jacket_blade_action_atlas.png")
const DRAGON_FRAME := Vector2(256,256)
const FRAME_SIZE := Vector2(204, 204) # windup, lunge, guard, summon
const GOLD := Color("#f6c055")
const IVORY := Color("#fff2bf")
const VIOLET := Color("#a46bff")
const INK := Color("#190b2e")
# Gram's flame has an almost-black body with restrained violet edge light.
# Keep the effect readable against dark backgrounds without turning it into
# purple lightning or making the bright edge the dominant color.
const FIRE_CORE := Color("#08070e")
const FIRE_MID := Color("#21112e")
const FIRE_EDGE := Color("#9162bd")
const STEEL := Color("#b4d7ed")
const STRIKE_TIME := 0.84
const GUARD_TIME := 0.65
const ACTIVATE_TIME := 1.12
var fighter: String
var sprite: Texture2D
var actions: Texture2D
var frame_size := FRAME_SIZE
var blade_sprite: Texture2D
var blade_actions: Texture2D
var accent: Color
var move: String
var active: bool
var target_present: bool
var empowered: bool
var elapsed := 0.0
var reduced := false
var audio_counter := false
var audio_result := ""
# Set only by the independent formation practice preview. All story stages
# use the original single target until assigned a real multi-target roster.
var formation:Array[int]=[]
var formation_max:Array[int]=[]
var selected_target:=1
var last_target:=1
var last_hits:Dictionary={}
var motion_atlas:Texture2D
var display_damage:=0
var display_counter:=0
# Only drives visuals; the resolved combat engine remains authoritative.
static func motion_frame_at(action:String,p:float,still:bool)->int:
	if still or cue_kind(action)!="strike" or p<=.045 or p>=.97:return -1
	if p<.29:return 0
	if p<.53:return 1
	if p<.76:return 2
	return 3
static func expanded_melee_frame(who:String,action:String,p:float,still:bool,powered:bool,frames:int)->int:
	var standard:=frame_at(action,p,still)
	if still or not powered or who not in [Techniques.DRAGON,Techniques.JACKET] or frames<6:return standard
	if cue_kind(action)=="strike" and action not in ["half_dragon_breath","dragon_breath","black_flame_wave"] and p>=.30 and p<.48:return 5
	return standard

var mordred_helmet:=true
var mordred_break:=false
var mordred_old_sprite:Texture2D
var mordred_old_actions:Texture2D

func setup(who: String, tint: Color, cue: String, charged: bool, target_alive: bool, was_powered := false) -> void:
	fighter = who
	sprite = CALYSTA if Techniques.is_calysta(who) else CLOVER
	actions = CALYSTA_ACTIONS if Techniques.is_calysta(who) else CLOVER_ACTIONS
	blade_sprite = CALYSTA_BLADE if Techniques.is_calysta(who) else CLOVER_BLADE
	blade_actions = CALYSTA_BLADE_ACTIONS if Techniques.is_calysta(who) else CLOVER_BLADE_ACTIONS
	frame_size = FRAME_SIZE
	if who == Techniques.DRAGON:
		sprite = DRAGON_IDLE
		actions = DRAGON_ACTIONS
		blade_sprite = DRAGON_BLADE
		blade_actions = DRAGON_BLADE_ACTIONS
		frame_size = DRAGON_FRAME
	elif who==Techniques.VYRDEN:
		sprite=load("res://assets/blades/practice/vyrden.png")
		actions=load("res://assets/blades/practice/vyrden_action_atlas.png")
		blade_sprite=load("res://assets/blades/practice/vyrden_blade.png")
		blade_actions=load("res://assets/blades/practice/vyrden_blade_action_atlas.png")
	elif who==Techniques.CHAMP:
		sprite=load("res://assets/blades/practice/champ.png")
		actions=load("res://assets/blades/practice/champ_action_atlas.png")
		blade_sprite=sprite;blade_actions=actions;frame_size=DRAGON_FRAME
	elif who==Techniques.JACKET:
		sprite=JACKET_IDLE;actions=JACKET_ACTIONS;blade_sprite=JACKET_BLADE;blade_actions=JACKET_BLADE_ACTIONS;frame_size=DRAGON_FRAME
	elif Techniques.is_finale(who):
		var key:=who+"_player" if who==Techniques.MORDRED else who
		sprite=load("res://assets/blades/practice/"+key+".png")
		actions=load("res://assets/blades/practice/"+key+"_action_atlas.png")
		blade_sprite=sprite
		blade_actions=actions
		frame_size=DRAGON_FRAME
	motion_atlas=null
	if Techniques.is_finale(who):
		var motion_key:=who+"_player" if who==Techniques.MORDRED else who
		var motion_path:="res://assets/blades/practice/"+motion_key+"_motion_atlas.png"
		if ResourceLoader.exists(motion_path):motion_atlas=load(motion_path)
	accent = tint
	move = cue
	active = charged or Techniques.is_finale(who)
	target_present = target_alive
	empowered = was_powered or active
	reduced = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	name = "BladesPracticeStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true

func set_mordred_helmet(intact:bool,broke:bool)->void:
	mordred_helmet=intact;mordred_break=broke
	if intact:return
	mordred_old_sprite=sprite;mordred_old_actions=actions
	sprite=load("res://assets/blades/practice/mordred_berserker_unmasked_player.png")
	actions=load("res://assets/blades/practice/mordred_berserker_unmasked_player_action_atlas.png")
	blade_sprite=sprite;blade_actions=actions

func _ready() -> void:
	_play_action_audio()
	set_process(not reduced)
	# Reduced motion shows a stationary action beat, then returns to the correct
	# standing form without leaving a charged sword visible after the last turn.
	if reduced and not move.is_empty():
		get_tree().create_timer(_cue_length(move), false).timeout.connect(_settle_reduced_cue)


func _audio_at(timeline: Tween, at: float, key: String, fallback: String, pitch := 1.0, gain := -3.0) -> void:
	timeline.parallel().tween_callback(Audio.play_named.bind(self, key, fallback, pitch, gain)).set_delay(at)


func _play_action_audio() -> void:
	if move.is_empty():
		return
	var timeline := create_tween()
	var duration := _cue_length(move)
	var kind := cue_kind(move)
	var impact := duration * .51
	var gold := Techniques.is_calysta(fighter) or fighter in ["arthur",Techniques.ARTHUR]
	if move=="magics_true_nature":
		_audio_at(timeline,.04,"magic_light","charge",.83,-5.0)
		_audio_at(timeline,duration*.24,"windup","charge",.80,-6.0)
		_audio_at(timeline,duration*.43,"magic_light","fire",1.25,-5.0)
		_audio_at(timeline,duration*.59,"magic_burst","impact",.78,-3.0)
		_audio_at(timeline,duration*.66,"heavy_hit","impact",.92,-6.0)
	elif Techniques.is_vyrden(fighter):
		_audio_at(timeline,.05,"magic_light" if kind=="activate" else "windup","charge",1.08,-6.0)
		if move in ["vyrden_white_tempest","staffless_tempest","staffless_whitefire"]:
			_audio_at(timeline,duration*.31,"magic_launch","blade",1.05,-6.0)
		_audio_at(timeline,duration*MoveFX.contact_at(move),"magic_burst" if kind=="strike" else "magic_light","ward",1.02,-4.0)
	elif kind == "activate":
		_audio_at(timeline, .0, "sword_draw", "charge", 1.0, -5.0)
		_audio_at(timeline, duration * .42, "magic_burst" if gold else "fire_short", "fire", 1.0, -3.0)
	elif kind == "guard":
		_audio_at(timeline, duration * .38, "sword_clash" if empowered else "metal_hit", "ward", 1.0, -4.0)
		if move in ["street_counter", "calis_guidance", "half_dragon_wing_guard", "jacket_cali_rally"]:
			_audio_at(timeline, duration * .53, "punch_alt" if gold else "claw", "impact", 1.0, -3.0)
	elif move=="fafnirs_tempest":
		_audio_at(timeline,.10,"windup","charge",.76,-6.0)
		_audio_at(timeline,duration*.29,"dragon_breath","fire",.76,-4.0)
		_audio_at(timeline,duration*.48,"heavy_hit","impact",.85,-5.0)
		_audio_at(timeline,duration*.63,"fire","fire",.88,-5.0)
	elif move in ["dragon_breath", "half_dragon_breath", "corruption_breath", "black_flame_wave", "half_dragon_inferno", "corruption_gram"]:
		_audio_at(timeline, duration * .18, "windup", "charge", .92, -7.0)
		_audio_at(timeline, duration * .35, "dragon_breath" if "breath" in move else "fire", "fire", .88, -3.0)
		_audio_at(timeline, duration * .58, "heavy_hit", "impact", .9, -6.0)
	elif move in ["phoenix_shelter", "jacket_phoenix_aegis", "excalibur_shelter"]:
		_audio_at(timeline, .08, "dragon_wing", "charge", 1.25, -8.0)
		_audio_at(timeline, impact, "magic_light", "ward", 1.1, -3.0)
	elif move in ["excalibur_radiance","clarent_crimson_cataclysm"]:
		_audio_at(timeline,.05,"magic_light","charge",.96,-6.0)
		_audio_at(timeline,duration*.25,"blade_whoosh","blade",1.05,-4.0)
		_audio_at(timeline,duration*.39,"magic_launch","blade",.91,-5.0)
		_audio_at(timeline,duration*.60,"magic_burst","impact",.90,-3.0)
		_audio_at(timeline,duration*.65,"heavy_hit","impact",1.04,-7.0)
	elif move in ["radiant_break", "jacket_golden_slash", "excalibur_phoenix"]:
		_audio_at(timeline, duration * .22, "blade_whoosh", "blade", 1.18, -6.0)
		_audio_at(timeline, impact, "magic_light", "impact", 1.0, -3.0)
	else:
		_audio_at(timeline, duration * .20, "windup", "charge", 1.04, -8.0)
		var hit := "sword_slash" if empowered else ("claw" if move in ["claw_rush", "half_dragon_claw_dash", "corruption_claw"] else ("punch_alt" if gold else "punch"))
		if move in ["turning_kick", "jacket_roundhouse"]:
			hit = "heavy_hit"
		_audio_at(timeline, impact, hit, "blade" if empowered else "impact", 1.04 if gold else .93, -3.0)
	if audio_counter:
		_audio_at(timeline, duration * .78, "punch_alt", "impact", .82, -5.0)
	if not audio_result.is_empty():
		_audio_at(timeline, duration * .89, audio_result, "", 1.0, -7.0)


func _settle_reduced_cue() -> void:
	elapsed = _cue_length(move)
	queue_redraw()


static func cue_kind(action: String) -> String:
	return str(Techniques.definition(action).get("cue", action))


static func _cue_length(action: String) -> float:
	if MoveFX.DRILLS.has(action):
		return 1.48 if MoveFX.is_ranged(action) else (1.22 if cue_kind(action)=="guard" else 1.14)
	match action:
		"vyrden_butterfly_volley","vyrden_white_swarm","staffless_whitefire":return 1.24
		"vyrden_white_tempest","staffless_tempest","staffless_reflection":return 1.46
		"vyrden_fae_ward","staffless_barrier":return 1.08
		"champ_pounce","champ_ambush":return 1.05
		"champ_fade","champ_guardian":return .92
		"dragon_breath", "half_dragon_breath", "corruption_breath": return 1.14
		"black_flame_wave", "half_dragon_inferno", "corruption_gram": return 1.08
		"excalibur_radiance":return 1.80
		"clarent_crimson_cataclysm":return 2.12
		"mordred_crush","mordred_cleave","mordred_ram":return 1.22
		"fafnirs_tempest":return 1.84
		"magics_true_nature":return 2.06
		"phoenix_shelter", "jacket_phoenix_aegis", "excalibur_shelter": return 1.10
		"turning_kick", "claw_rush", "radiant_break", "half_dragon_claw_dash", "jacket_roundhouse", "jacket_golden_slash": return 0.96
		"street_counter", "calis_guidance", "half_dragon_wing_guard", "jacket_cali_rally": return 0.85
	return STRIKE_TIME if action == "strike" else (GUARD_TIME if action == "guard" else ACTIVATE_TIME)


func pose_texture(frame: int, progress: float) -> Texture2D:
	if fighter==Techniques.MORDRED and mordred_break and not reduced and progress<.78:return mordred_old_sprite if frame<0 else mordred_old_actions
	# The final powered action retains its weapon until the animation settles;
	# once the gauge expires, the standing pose is unarmed again.
	var blade_mode := active or (empowered and not move.is_empty() and progress < 1.0)
	if progress < 1.0 and not blade_mode and fighter not in [Techniques.DRAGON,Techniques.JACKET]:
		if move == "turning_kick" and frame >= 0:
			return KICK_ATLAS
		if move == "dragon_breath" and frame >= 0:
			return BREATH_ATLAS
		if move == "claw_rush":
			return CLAW_IDLE if frame < 0 else CLAW_ATLAS
	if frame < 0:
		return blade_sprite if blade_mode else sprite
	return blade_actions if blade_mode else actions

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

## The impact hold is visible without slowing or taking control from the player.
static func beat(who: String, action: String, time: float, still: bool) -> Dictionary:
	var gold := Techniques.is_calysta(who) or who in ["arthur",Techniques.ARTHUR]
	var result := {"step": 0.0, "lift": 0.0, "lean": 0.0, "contact": 0.0, "progress": 1.0}
	var length := _cue_length(action)
	if action.is_empty() or time >= length:
		return result
	if still:
		result.progress = 0.59
		result.contact = 0.60
		return result
	var p := clampf(time / length, 0.0, 1.0)
	result.progress = p
	if MoveFX.DRILLS.has(action):
		var drill:String=MoveFX.DRILLS[action][1]
		var at:=MoveFX.contact_at(action)
		var prep:=MoveFX.pulse(p,.02,.20,.26,.43)
		var thrust:=MoveFX.pulse(p,.24,at,at+.12,.99)
		result.contact=MoveFX.pulse(p,at-.08,at,at+.15,.98)
		if MoveFX.is_ranged(action):
			result.step=-.045*prep+.07*thrust
			result.lift=.06*thrust if drill in ["flock","lance"] else .015*thrust
		elif drill in ["ward","vanish"]:
			result.step=-.12*prep+.42*thrust
			result.lift=.11*thrust if drill=="vanish" else .04*thrust
		else:
			result.step=-.16*prep+.90*thrust
			result.lift=(.34 if drill=="dive" else (.15 if drill=="spin" else .07))*thrust
		result.lean=-.12*prep+.15*thrust
		return result
	if action=="magics_true_nature":
		# Exhausted, raised-hand casting stance, then a small release recoil.
		var charge:=smoothstep(.03,.32,p)*(1.0-smoothstep(.45,.59,p))
		var cast:=smoothstep(.40,.52,p)*(1.0-smoothstep(.63,.95,p))
		result.step=-.035*charge+.045*cast
		result.lift=.08*charge+.025*cast
		result.lean=-.11*charge+.12*cast
		result.contact=smoothstep(.56,.64,p)*(1.0-smoothstep(.80,.99,p))
		return result
	if Techniques.is_vyrden(who) or who in [Techniques.MERLIN,Techniques.MORGAN] or (Techniques.is_camelot(who) and MoveFX.is_ranged(action)):
		# The fae casts from range, rather than sliding into sword range.
		var pulse := smoothstep(.12,.46,p) * (1.0-smoothstep(.68,.99,p))
		result.step = -.055*pulse if cue_kind(action)=="guard" else .055*pulse
		result.lift = .07*pulse
		result.lean = -.06*pulse if cue_kind(action)=="guard" else .09*pulse
		result.contact = pulse
		return result
	if action=="fafnirs_tempest":
		var rise:=smoothstep(.04,.27,p)*(1.0-smoothstep(.66,.96,p))
		result.lift=.10*rise
		result.lean=-.08*rise
		result.contact=smoothstep(.35,.50,p)*(1.0-smoothstep(.76,.99,p))
		return result
	if action in ["excalibur_radiance","clarent_crimson_cataclysm"]:
		# Swing from her own side; only the huge projectile crosses the field.
		var windup:=smoothstep(.02,.22,p)*(1.0-smoothstep(.25,.40,p))
		var release:=smoothstep(.23,.40,p)*(1.0-smoothstep(.58,.94,p))
		result.step=-.035*windup+.055*release
		result.lean=-.12*windup+.14*release
		result.lift=.024*release
		result.contact=smoothstep(.55,.64,p)*(1.0-smoothstep(.78,.99,p))
		return result
	if action in ["dragon_breath", "half_dragon_breath", "corruption_breath", "excalibur_phoenix","black_flame_wave","half_dragon_inferno"]:
		# This is a ranged exhalation; don't slide the fighter into melee.
		var inhale := smoothstep(0.0, 0.29, p) * (1.0 - smoothstep(0.32, 0.46, p))
		var exhale := smoothstep(0.31, 0.46, p) * (1.0 - smoothstep(0.73, 0.98, p))
		result.lean = -0.10 * inhale + 0.12 * exhale
		result.step = -0.035 * inhale + 0.07 * exhale
		result.contact = exhale
		return result
	if action in ["street_counter", "calis_guidance", "half_dragon_wing_guard", "jacket_cali_rally","corruption_wing","excalibur_parry"]:
		# Deflect first, then visibly close the distance to counter.
		var brace := smoothstep(0.02, 0.24, p) * (1.0 - smoothstep(0.29, 0.43, p))
		var thrust := smoothstep(0.35, 0.55, p) * (1.0 - smoothstep(0.64, 0.99, p))
		result.step = -0.10 * brace + 0.87 * thrust
		result.lean = -0.14 * brace + 0.18 * thrust
		result.lift = 0.025 * thrust
		result.contact = smoothstep(0.48, 0.53, p) * (1.0 - smoothstep(0.67, 0.99, p))
		return result
	var kind := cue_kind(action)
	if kind == "strike":
		if p < 0.28:
			var load := smoothstep(0.0, 0.28, p)
			result.step = -(0.09 if gold else 0.14) * load
			result.lean = -0.11 * load
		elif p < 0.51:
			var release := smoothstep(0.28, 0.51, p)
			result.step = lerpf(-0.09 if gold else -0.14, 0.86 if gold else 0.92, release)
			result.lift = (0.25 if who in [Techniques.DRAGON,Techniques.CORRUPTED] else (0.115 if gold else 0.035)) * sin(release * PI)
			result.lean = lerpf(-0.11, 0.13 if gold else 0.20, release)
		else:
			var retreat := 1.0 - smoothstep(0.61, 1.0, p)
			result.step = (0.86 if gold else 0.92) * retreat
			result.lean = (0.13 if gold else 0.20) * retreat
		result.contact = smoothstep(0.46, 0.51, p) * (1.0 - smoothstep(0.63, 1.0, p))
	elif kind == "guard":
		var brace := smoothstep(0.0, 0.40, p) * (1.0 - smoothstep(0.57, 1.0, p))
		result.step = -0.085 * brace
		result.lean = -0.15 * brace
		result.contact = smoothstep(0.37, 0.44, p) * (1.0 - smoothstep(0.51, 1.0, p))
	else:
		var rise := smoothstep(0.14, 0.53, p) * (1.0 - smoothstep(0.63, 1.0, p))
		result.lift = rise * (0.14 if gold else 0.055)
		result.lean = rise * (-0.075 if gold else 0.085)
		result.contact = smoothstep(0.23, 0.48, p) * (1.0 - smoothstep(0.58, 1.0, p))
	return result

static func frame_at(action: String, progress: float, still: bool) -> int:
	var kind := cue_kind(action)
	if progress >= 1.0 or (still and kind == "strike"):
		return -1
	if MoveFX.DRILLS.has(action):
		var at:=MoveFX.contact_at(action)
		if progress>at-.14 and progress<at+.17:return 1
		if progress>.08 and progress<at-.14:return 2 if cue_kind(action)=="guard" else 0
		return 0 if progress<.88 else -1
	if action in ["dragon_breath", "half_dragon_breath", "corruption_breath"]:
		return 1 if progress > 0.32 and progress < 0.85 else (0 if progress > 0.035 and progress < 0.94 else -1)
	if action in ["street_counter", "calis_guidance", "half_dragon_wing_guard", "jacket_cali_rally","corruption_wing","excalibur_parry"]:
		if progress > 0.38 and progress < 0.73:
			return 1
		return 2 if progress > 0.10 and progress < 0.38 else -1
	match kind:
		"strike":
			if progress >= 0.32 and progress < 0.69:
				return 5 if action in ["half_dragon_inferno","jacket_roundhouse"] or (action=="jacket_golden_slash" and progress<.49) else 1
			return 0 if progress > 0.035 and progress < 0.88 else -1
		"guard":
			return 2 if progress > 0.14 and progress < 0.86 else -1
		"activate":
			return 3 if progress > 0.12 and progress < 0.94 else -1
	return -1

## Story encounters may keep a defeated human visibly unconscious; the
## practice dummy and other targets retain their ordinary disappearance.
func keep_defeated_target() -> bool:
	return false


func _draw() -> void:
	if sprite == null or size.x < 10.0 or size.y < 10.0:
		return
	var base := size.y - clampf(size.y * 0.046, 5.0, 13.0)
	var home := Vector2(size.x * 0.27, base)
	var dummy := Vector2(size.x * 0.74, base)
	var side := minf(size.y * 0.76, size.x * 0.42)
	var gold := Techniques.is_calysta(fighter) or fighter in ["arthur",Techniques.ARTHUR]
	var phase := beat(fighter, move, elapsed, reduced)
	var kind := cue_kind(move)
	var progress: float = phase.progress
	var hit: float = phase.contact
	var frame_count:=int((blade_actions if empowered else actions).get_width()/frame_size.x) if actions!=null and blade_actions!=null else 0
	var pose_frame := expanded_melee_frame(fighter,move,progress,reduced,empowered,frame_count)
	var many:=not formation.is_empty()
	var target_index:=last_target if progress<1.0 else selected_target
	var target_side:=minf(side*.73,size.x*.24) if many else side
	if many:dummy=_formation_point(target_index,base,target_side)
	if Techniques.is_finale(fighter) and move in ["staffless_whitefire","staffless_tempest","corruption_breath","excalibur_phoenix","fafnirs_tempest"] and progress>=.32 and progress<.78 and not reduced:
		pose_frame=3
	if Techniques.is_vyrden(fighter) and move!="magics_true_nature" and progress>.22 and progress<.69 and not reduced:
		pose_frame=3 if kind in ["strike","activate"] else 2
	if move=="magics_true_nature" and progress<1.0 and not reduced:
		pose_frame=3 if progress<.46 else (1 if progress<.76 else -1)
	if (fighter in [Techniques.DRAGON,Techniques.JACKET] or (Techniques.is_finale(fighter) and actions.get_width()>=frame_size.x*5)) and progress >= 1.0 and not reduced and fposmod(elapsed, 1.2) > 0.6:
		pose_frame = 4
	var path := maxf(0.0, dummy.x - home.x - side * 0.28)
	# Keep a long lunge where a wide stage allows it, without making the feet clip
	# the panel when the narrow landscape layout has only 112 pixels available.
	var player := home + Vector2(maxf(-side * 0.12, path * phase.step), -side * phase.lift)
	var idle := 0.0 if reduced or progress < 1.0 else sin(elapsed * 3.1)
	var height := side * (1.0 + idle * 0.011)
	var spot := dummy - Vector2(target_side * 0.02, target_side * 0.53)
	var energy := GOLD if gold else VIOLET
	_court(base, side)
	_shadow(Vector2(player.x, base), side, 1.0 - float(phase.lift))
	var retained := not target_present and keep_defeated_target()
	var dummy_alpha := 1.0 if target_present or retained else 0.0
	if not target_present and not retained and kind == "strike" and not reduced:
		dummy_alpha = 1.0 - smoothstep(0.54, 0.91, progress)
	if many:
		for index in formation.size():
			var at:=_formation_point(index,base,target_side)
			var alpha:=1.0 if formation[index]>0 else (1.0-smoothstep(.53,.92,progress) if last_hits.has(index) and not reduced else 0.0)
			if alpha<=.005:continue
			_shadow(at,target_side,alpha)
			var struck:=last_hits.has(index) and progress<1.0
			var shove:=hit*target_side*.12 if struck else 0.0
			_dummy(at+Vector2(shove,0),target_side,alpha,shove/maxf(1,target_side))
			if progress>=1.0 and index==selected_target and formation[index]>0:
				_oval(at,Vector2(target_side*.30,target_side*.06),GOLD,maxf(1.0,target_side*.018))
			var meter:=Rect2(at+Vector2(-target_side*.25,-target_side*.93),Vector2(target_side*.50,maxf(2.0,target_side*.035)))
			draw_rect(meter,Color(.2,.14,.13,alpha))
			draw_rect(Rect2(meter.position,Vector2(meter.size.x*float(formation[index])/float(formation_max[index]),meter.size.y)),Color(.9,.67,.32,alpha))
			if move in ["excalibur_radiance","clarent_crimson_cataclysm"] and struck and index!=last_target:
				var splash_point:=at-Vector2(0,target_side*.48)
				var splash_size:=target_side*.56
				if hit>.01:
					if move=="clarent_crimson_cataclysm":_crimson_impact(splash_point,splash_size,hit*.65)
					else:draw_texture_rect(GOLDEN_HORIZON_IMPACT,Rect2(splash_point-Vector2.ONE*splash_size*.5,Vector2.ONE*splash_size),false,Color(1,1,1,hit*.65))
				_rays(splash_point,target_side*.42,7,-PI,TAU,progress,Color("#ff5964") if move=="clarent_crimson_cataclysm" else GOLD,hit*.65)
	elif dummy_alpha > 0.005:
		_shadow(dummy, side, dummy_alpha)
		var shove := hit * side * (0.17 if empowered else 0.10) if kind == "strike" else 0.0
		var counter := sin(smoothstep(0.04, 0.53, progress) * PI) if kind == "guard" and not reduced else 0.0
		_dummy(dummy + Vector2(shove - side * 0.11 * counter, 0), side, dummy_alpha, shove / side)
	if active and progress >= 1.0:
		if Techniques.is_vyrden(fighter):_butterflies(player-Vector2(0,side*.45),side*.55,elapsed,1.0,true)
		elif fighter==Techniques.MERLIN:_butterflies(player-Vector2(0,side*.45),side*.55,elapsed,1.0,true)
		elif fighter!=Techniques.MORDRED and not Techniques.is_camelot(fighter):_partner_idle(player, side, energy, gold)
	if kind == "strike" and not MoveFX.is_ranged(move) and not Techniques.is_vyrden(fighter) and fighter not in [Techniques.MERLIN,Techniques.MORGAN] and progress < 1.0 and not reduced and progress > 0.26:
		var velocity := smoothstep(0.27, 0.43, progress) * (1.0 - smoothstep(0.52, 0.67, progress))
		for i in [3, 2, 1]:
			var distance: float = i * minf(side * 0.085, path * 0.12)
			_pose(player - Vector2(distance, 0), side, height, float(phase.lean) * 0.65,
					Color(energy if empowered else STEEL, maxf(0.0, velocity * (0.31 - 0.064 * i))),
					frame_at(move, progress - i * 0.048, false), progress - i * 0.048)
	if move == "activate" and not gold and not Techniques.is_vyrden(fighter) and fighter not in [Techniques.MERLIN,Techniques.MORGAN] and progress < 1.0:
		var kindling := smoothstep(0.0, 0.29, progress) * (1.0 - smoothstep(0.72, 1.0, progress))
		_flames(player, side * 1.19, progress, kindling)
	if move in ["phoenix_shelter","jacket_phoenix_aegis","excalibur_shelter","excalibur_phoenix"] and progress < 1.0:
		_phoenix_wings(player, side, progress, hit)
	_pose(player, side, height, phase.lean, Color.WHITE, pose_frame, progress)

	if mordred_break and progress>=.70 and progress<1.0:
		_helmet_burst(player-Vector2(0,side*.79),side,progress,.70)
	if progress<1.0 and not reduced and not move.is_empty():
		var text_tint:=Color("#ffdf9b") if gold else Color("#eee2ff")
		if fighter==Techniques.MORDRED:text_tint=Color("#ffadae")
		if many:
			for index in last_hits:
				var point:=_formation_point(int(index),base,target_side)-Vector2(0,target_side*.66)
				_floating_hit(point,int(last_hits[index]),target_side,progress,text_tint,MoveFX.contact_at(move))
		else:
			_floating_hit(spot,display_damage,side,progress,text_tint,MoveFX.contact_at(move))
		_floating_hit(player-Vector2(0,side*.67),display_counter,side,progress,Color("#ff9090"),.71)
		if display_damage>0 or not last_hits.is_empty():_impact_echo(spot,target_side,progress,text_tint)
	if progress >= 1.0:
		return
	# Target-aware supplemental choreography; use resolved damage, never
	# create an impact on a target the engine did not hit.
	MoveFX.effect(self,fighter,move,home,spot,side,progress,int(last_hits.get(target_index,display_damage)) if many else display_damage,reduced,empowered)
	if many and move in ["fafnirs_tempest","mordred_cleave"]:
		for index in last_hits:
			if int(index)==target_index:continue
			var point:=_formation_point(int(index),base,target_side)-Vector2(0,target_side*.50)
			MoveFX.effect(self,fighter,move,home,point,target_side,progress,int(last_hits[index]),reduced)
	if move=="clarent_crimson_cataclysm":
		_crimson_wave(player,spot,target_side,side,progress,1.0)
		return
	if fighter==Techniques.MORDRED and move in ["mordred_crush","mordred_cleave","mordred_ram","strike"]:
		if many and move=="mordred_cleave":
			for index in last_hits:
				if int(index)==target_index:continue
				var point:=_formation_point(int(index),base,target_side)-Vector2(0,target_side*.5)
				_crimson_impact(point,target_side*.80,hit*.65)
		_rays(spot,side*.63,14,-PI,TAU,progress,Color("#ff5964"),hit)
		_crescent(spot,side*.47,-2,1.8,side*.12,Color("#ae1530"),Color("#ffcbbe"),hit)
		return
	if move=="magics_true_nature":
		_true_nature(player,spot,target_side,side,progress,hit)
		return
	if Techniques.is_vyrden(fighter):
		if fighter==Techniques.STAFFLESS:
			var glow:=sin(progress*PI)
			if kind=="guard":
				_oval(player-Vector2(0,side*.45),Vector2(side*.42,side*.52),Color(IVORY,glow*.6),maxf(1,side*.012))
				_rays(player-Vector2(0,side*.45),side*.50,10,-PI,TAU,progress,Color.WHITE,glow)
			else:
				var orb:=player.lerp(spot,smoothstep(.20,.68,progress))-Vector2(0,side*.12)
				if move=="staffless_whitefire":
					draw_circle(orb,side*.17*glow,Color(IVORY,.30*glow))
					draw_circle(orb,side*.09*glow,Color(Color.WHITE,glow))
					_rays(spot,side*.60,15,-PI,TAU,progress,Color.WHITE,hit)
				elif move=="staffless_tempest":
					_crescent(orb,side*.35,-PI,PI*progress,side*.065,IVORY,Color.WHITE,glow)
		_butterflies(player.lerp(spot,smoothstep(.18,.69,progress))-Vector2(0,side*.17),side*.55,progress*4.0,sin(progress*PI),empowered or move=="activate")
		return
	if move=="fafnirs_tempest":
		_tempest_wall(player,base,side,progress,hit)
		return
	if move=="excalibur_radiance":
		_radiant_wave(player,spot,target_side,side,progress,hit)
		return
	if not Techniques.definition(move).is_empty():
		_technique_fx(move, player, spot, side, progress, hit)
		return
	match move:
		"strike":
			_strike(player, spot, side, progress, hit, gold)
		"guard":
			_guard(player, side, progress, hit, gold)
		"activate":
			_activation(player, side, progress, hit, gold)

# Inspired by the final Morgan duel: the last white manifestations of
# Vyrden’s will converge at his raised hand, become a white fireball, and
# burst around only the selected foe. Motion and sound are purely cosmetic.
func _true_nature(at:Vector2,spot:Vector2,target_span:float,span:float,p:float,hit:float)->void:
	var origin:=at+Vector2(.25,-.70)*span
	var silver:=Color("#dacbff")
	var gather:=smoothstep(.02,.23,p)*(1.0-smoothstep(.40,.48,p))
	var collapse:=smoothstep(.05,.44,p)
	_butterflies(origin,span*lerpf(.82,.14,collapse),p*5.0,gather,true)
	_oval(origin,Vector2(.32,.22)*span*(1.0-.65*collapse),Color(silver,gather*.55),maxf(1.0,span*.012))
	var flight:=smoothstep(.43,.60,p)
	var orb_alpha:=smoothstep(.09,.29,p)*(1.0-smoothstep(.58,.64,p))
	var orb:=origin.lerp(spot,flight)
	var radius:=span*lerpf(.04,.44,smoothstep(.10,.43,p))
	if orb_alpha>.01:
		for i in [2,1]:
			var trail:=origin.lerp(spot,clampf(flight-.13*i,0.0,1.0))
			if flight>0 and not reduced:
				draw_texture_rect(TRUE_NATURE_ORB,Rect2(trail-Vector2.ONE*radius*.76,Vector2.ONE*radius*1.52),false,Color(1,1,1,orb_alpha*.16))
		draw_texture_rect(TRUE_NATURE_ORB,Rect2(orb-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,orb_alpha))
	var blast:=smoothstep(.58,.66,p)*(1.0-smoothstep(.81,.995,p))
	# Keep effect centered on the individual target, even in a formation.
	# Deliberately no adjacent enemy hit flashes or damage.
	var reach:=target_span*lerpf(.30,1.10,smoothstep(.58,.72,p))
	if reduced:
		blast=.85
		reach=target_span*.95
	if blast>.01:
		draw_texture_rect(TRUE_NATURE_IMPACT,Rect2(spot-Vector2.ONE*reach*.68,Vector2.ONE*reach*1.36),false,Color(1,1,1,blast))
		_rays(spot,reach*.80,14,-PI,TAU,p,silver,blast*.7)
		_butterflies(spot,reach*.76,p*4.0,blast*.72,true)
		_diamond(spot,reach*.12*hit,Color(1,1,1,hit))

func _formation_point(index:int,base:float,target_side:float)->Vector2:
	# Stable horizontal slots, even when a middle dummy is knocked out.
	return Vector2(size.x*(.61+.15*float(index)),base-target_side*(.05 if index==1 else .0))

# Equal-area inferno: no selected target determines its geometry. A generated
# flame wall rises across the entire enemy half, with moving ground fire,
# layered plumes and drifting embers. All motion follows the existing cue.
func _tempest_wall(at:Vector2,base:float,span:float,p:float,hit:float)->void:
	var charge:=smoothstep(.02,.23,p)*(1.0-smoothstep(.29,.43,p))
	_flames(at,span*.95,p,charge*.7)
	if p<.20:return
	var left:=size.x*.51
	var right:=size.x*.99
	var width:=right-left
	var mid:=Vector2((left+right)*.5,base)
	var ignition:=smoothstep(.20,.38,p)*(1.0-smoothstep(.79,1.0,p))
	_oval(mid,Vector2(width*.49,span*.10),Color(FIRE_EDGE,.85*ignition),maxf(1,span*.018))
	var shock_width:=width*(.32+.68*smoothstep(.20,.43,p)) if not reduced else width
	var shock_h:=minf(span*.40,shock_width*.38)
	var shock_rect:=Rect2(mid+Vector2(-shock_width*.5,-shock_h),Vector2(shock_width,shock_h))
	draw_texture_rect(TEMPEST_IGNITION,shock_rect,false,Color(1,1,1,ignition))
	var swell:=smoothstep(.27,.53,p)
	var opacity:=smoothstep(.27,.40,p)*(1.0-smoothstep(.77,.99,p))
	var h:=minf(base*.97,span*(.52+.73*swell))
	var rect:=Rect2(Vector2(left,base-h),Vector2(width,h))
	draw_texture_rect(TEMPEST_FLAMES,rect,false,Color(1,1,1,opacity))
	if not reduced:
		for i in range(7):
			var x:=lerpf(left+width*.06,right-width*.06,float(i)/6.0)
			var local:=smoothstep(.27+float(i%3)*.032,.49+float(i%3)*.026,p)*(1.0-smoothstep(.71,.99,p))
			_flame_plume(Vector2(x,base),span*(.50+.13*sin(float(i)*2.1)),Vector2(sin(float(i)*2.0)*.25,-1),p+float(i)*.13,local*.74,4,.21)
		for i in range(26):
			var seed:=float(i)*2.399
			var u:=fposmod(float(i)*.618+p*.20,1.0)
			var y:=base-h*fposmod(float(i)*.237+p*1.16,1.0)
			var pos:=Vector2(left+width*u+sin(seed+p*9.0)*span*.035,y)
			draw_circle(pos,maxf(1.0,span*.012*(1.0+.5*sin(seed))),Color(FIRE_EDGE,opacity*.75))
	_rays(mid-Vector2(0,h*.40),width*.44,12,-PI,TAU,p,FIRE_EDGE,hit*.48)

# A textured, sword-shaped wave with hot leading edge and trailing light.
# Movement deliberately aims the leading edge at the selected enemy; cosmetic
# neighbor flashes are drawn only in real slots struck by the 20% splash.
func _radiant_wave(at:Vector2,spot:Vector2,target_span:float,span:float,p:float,hit:float)->void:
	var origin:=at+Vector2(.29,-.59)*span
	var charge:=smoothstep(.02,.25,p)*(1.0-smoothstep(.29,.43,p))
	_oval(origin,Vector2(.38,.20)*span,Color(GOLD,charge*.70),maxf(1,span*.018))
	_rays(origin,span*.40,16,-PI,TAU,1.0-charge,GOLD,charge)
	_diamond(origin,span*.10*charge,Color(IVORY,charge))
	if p<.26:return
	var flight:=smoothstep(.26,.61,p)
	var opacity:=smoothstep(.26,.35,p)*(1.0-smoothstep(.65,.88,p))
	var h:=minf(size.y*.94,span*lerpf(.66,1.28,smoothstep(.25,.55,p)))
	var w:=h*clampf(float(GOLDEN_HORIZON_WAVE.get_width())/float(GOLDEN_HORIZON_WAVE.get_height()),.35,1.40)
	var wave:=origin.lerp(spot,flight)-Vector2(w*.30,0)
	wave.y=clampf(wave.y,h*.5,size.y-h*.5)
	if reduced:
		wave=spot-Vector2(w*.30,0)
		wave.y=clampf(wave.y,h*.5,size.y-h*.5)
		opacity=.85
	if opacity>.01:
		if not reduced:
			for i in [2,1]:
				var trail:=wave-Vector2(span*.14*i,0)
				var trail_size:Vector2=Vector2(w,h)*(1.0-.10*i)
				draw_texture_rect(GOLDEN_HORIZON_WAVE,Rect2(trail-trail_size*.5,trail_size),false,Color(1,1,1,opacity*(.17 if i==2 else .32)))
		draw_texture_rect(GOLDEN_HORIZON_WAVE,Rect2(wave-Vector2(w,h)*.5,Vector2(w,h)),false,Color(1,1,1,opacity))
		if not reduced:
			for i in 18:
				var u:=float(i)/17.0
				var seed:=float(i)*2.399
				var x:=wave.x-span*.52*u
				var y:=wave.y+sin(seed+p*7.0)*h*.39*(.45+.55*u)
				_diamond(Vector2(x,y),span*(.008+.009*absf(sin(seed))),Color(GOLD,opacity*(1.0-u)*.86))
	var blast:=smoothstep(.56,.65,p)*(1.0-smoothstep(.82,.995,p))
	# The main impact is much larger than each neighboring splash.
	var impact_size:=target_span*lerpf(.45,1.52,smoothstep(.56,.73,p))
	if reduced:
		blast=.85
		impact_size=target_span*1.30
	if blast>.01:
		draw_texture_rect(GOLDEN_HORIZON_IMPACT,Rect2(spot-Vector2.ONE*impact_size*.50,Vector2.ONE*impact_size),false,Color(1,1,1,blast))
		_rays(spot,target_span*.82,18,-PI,TAU,flight,GOLD,blast*.75)
		_diamond(spot,target_span*.13*hit,Color(IVORY,hit))

## Each learned move has its own choreography and effect, emitted after the
## accepted turn. Geometry scales with the stage, not the device resolution.
func _technique_fx(id: String, at: Vector2, spot: Vector2, span: float, p: float, hit: float) -> void:
	var origin := at + Vector2(0.16, -0.48) * span
	var charge := smoothstep(0.02, 0.30, p) * (1.0 - smoothstep(0.36, 0.53, p))
	var travel := smoothstep(0.37, 0.62, p)
	if hit < 0.015 and charge < 0.015:
		return
	match id:
		"street_counter", "half_dragon_wing_guard", "corruption_wing":
			# Close-range strike-and-block: steel arc, compact two-hit shock.
			if p < 0.40:
				_guard(at, span, p, charge, false)
			_crescent(spot, span * 0.29, -1.4, 1.36, span * 0.10, STEEL, Color.WHITE, hit)
			_rays(spot, span * 0.35, 6, -2.0, 3.0, travel, STEEL, hit)
		"dragon_breath", "half_dragon_breath", "corruption_breath":
			# Exhale from the head (mouth aligned with authored sprite) in a
			# long curling jet; separate target flames rise on impact.
			var mouth := at + (Vector2(0.17, -0.75) if reduced else Vector2(0.39, -0.67)) * span
			if hit < 0.05:
				_flame_plume(mouth, span * 0.29, Vector2(0.72, -0.7), p, charge * 0.78, 4, 0.20)
				return
			var line := spot - mouth
			var reach := line.length() * (0.66 + 0.34 * travel)
			var aim := line.normalized()
			_flame_plume(mouth, reach * 1.66, aim, p + 0.18, hit, 7, 0.13, 0.47)
			_flames(spot + Vector2(0.0, 0.30) * span, span * 0.88, p + 0.4, hit * travel)
		"black_flame_wave", "half_dragon_inferno", "corruption_gram":
			# Wide Gram slash; dark fire rolls along the cut instead of rays.
			_flame_plume(origin, span * 0.65, Vector2(0.36, -1.0), p, charge * 0.84, 5, 0.3)
			_crescent(spot, span * 0.49, -2.92, -2.90 + 3.72 * travel,
				span * 0.19, FIRE_CORE, FIRE_EDGE, hit)
			_flame_plume(spot - Vector2(0.42, -0.07) * span, span * 1.12,
				Vector2(1.0, -0.31), p, hit, 7, 0.37, 0.82)
			_flames(spot + Vector2(0, 0.30) * span, span * 0.96, p, hit * 0.86)
		"claw_rush", "half_dragon_claw_dash", "corruption_claw":
			for i in 3:
				var offset := Vector2(-0.04 + i * 0.09, -0.18 + i * 0.11) * span
				_talon(spot + offset, Vector2(0.65, 0.52).normalized() * span * 0.79,
					span * 0.09, clampf(travel * 1.5 - i * 0.13, 0.0, 1.0), FIRE_CORE, Color("#e5d8ff"), hit)
			_rays(spot, span * 0.47, 8, -2.1, 3.0, travel, VIOLET, hit)
		"turning_kick", "jacket_roundhouse":
			# Broad horizontal shock arc placed at the extended boot.
			var foot := at + Vector2(0.43, -0.51) * span
			_crescent(foot, span * 0.30, -1.56, 1.58, span * 0.085, STEEL, Color.WHITE, hit)
			_rays(spot, span * 0.44, 8, -2.05, 3.2, travel, STEEL, hit)
		"calis_guidance", "jacket_cali_rally", "excalibur_parry":
			if p < 0.40:
				_guard(at, span, p, charge, true)
			_crescent(spot, span * 0.42, -1.5, 1.5, span * 0.075, GOLD, IVORY, hit)
			_rays(spot, span * 0.35, 7, -2.2, 3.3, travel, GOLD, hit)
		"excalibur_phoenix":
			var flight:=origin.lerp(spot,smoothstep(.22,.68,p))
			# A separate soaring golden-feather spread, rather than another sword slash.
			_phoenix_wings(flight+Vector2(0,span*.52),span*1.1,p,hit)
			_rays(spot,span*.64,16,-PI,TAU,travel,GOLD,hit)
		"radiant_break", "jacket_golden_slash", "excalibur_radiance":
			_rays(origin, span * 0.28, 7, -2.6, 4.8, 1.0 - charge, GOLD, charge)
			_crescent(spot, span * 0.57, -2.95, -2.90 + 3.77 * travel,
				span * 0.17, GOLD, IVORY, hit)
			_crescent(spot + Vector2(0.04,-0.05) * span, span * 0.66, -2.76,
				-2.71 + 3.60 * travel, span * 0.06, IVORY, GOLD, hit * 0.65)
			_rays(spot, span * 0.58, 12, -3.1, 5.8, travel, GOLD, hit)
			_diamond(spot, span * 0.10 * hit, Color(IVORY, hit))
		"phoenix_shelter", "jacket_phoenix_aegis", "excalibur_shelter":
			var bloom := maxf(charge * 0.5, hit)
			_oval(at, Vector2(0.38, 0.08) * span, Color(GOLD, bloom), maxf(1.0, span * 0.014))
			_crescent(spot, span * 0.29, -1.55, 1.55, span * 0.078, GOLD, IVORY, hit)
			_rays(spot, span * 0.39, 8, -2.0, 3.6, travel, GOLD, hit)


func _phoenix_wings(at: Vector2, span: float, p: float, hit: float) -> void:
	# Draw behind her actual pose so the guardian silhouette never masks
	# Calysta's eyes or blade. The separate front arc shows the counter.
	var center := at + Vector2(0.0, -0.52) * span
	var charge := smoothstep(0.02, 0.30, p) * (1.0 - smoothstep(0.36, 0.53, p))
	var bloom := maxf(charge * 0.5, hit)
	if bloom < 0.015:
		return
	for side in [-1.0, 1.0]:
		for i in 5:
			var feather := center + Vector2(side * (0.03 + i * 0.034), i * 0.033) * span
			var axis := Vector2(side * (0.47 + i * 0.12), -0.94 + i * 0.13)
			var length := span * (0.52 - i * 0.049) * (0.55 + 0.45 * bloom)
			var shape := flame_shape(feather, axis, length, span * 0.14, p * 9.0 + i, side * 0.55)
			draw_colored_polygon(shape, Color(GOLD, bloom * 0.86))
			draw_colored_polygon(flame_shape(feather, axis, length * 0.86, span * 0.075,
				p * 9.0 + i, side * 0.55), Color(IVORY, bloom * 0.83))


func _pose(at: Vector2, width: float, height: float, tilt: float, tint: Color, frame: int, progress: float) -> void:
	if tint.a < 0.005:
		return
	# Soft transforms accent movement without replacing the authored silhouettes.
	draw_set_transform(at, tilt * (0.38 if frame >= 0 else 1.0))
	var texture := pose_texture(frame, progress)
	var added_frame:=motion_frame_at(move,progress,reduced)
	if motion_atlas!=null and motion_atlas.get_size()==Vector2(1024,256) and frame>=0 and added_frame>=0 and (fighter!=Techniques.MORDRED or mordred_helmet):
		texture=motion_atlas;frame=added_frame
	if fighter in [Techniques.DRAGON,Techniques.JACKET,Techniques.CORRUPTED,Techniques.EXCALIBUR] and texture in [blade_sprite, blade_actions,motion_atlas]:
		# Larger wings need a wider cell; compensate for their extra
		# padding so Clover does not shrink during transformation.
		var factor:=1.34 if fighter in [Techniques.DRAGON,Techniques.CORRUPTED] else 1.22
		width *= factor
		height *= factor
	var dest := Rect2(Vector2(-width * 0.50, -height * 0.985), Vector2(width, height))
	if frame < 0:
		draw_texture_rect(texture, dest, false, tint)
	else:
		draw_texture_rect_region(texture, dest, Rect2(Vector2(float(frame) * frame_size.x, 0), frame_size), tint)
	draw_set_transform(Vector2.ZERO)

func _court(base: float, span: float) -> void:
	var horizon := base - span * 0.22
	for i in 12:
		var band := horizon / 12.0
		draw_rect(Rect2(0, i * band, size.x, band + 0.5),
			Color("#111326").lerp(Color("#37304d"), i / 11.0))
	var twin := size.x * 0.16
	for i in 5:
		var x := size.x * 0.18 + twin * i
		var radius := minf(twin * 0.31, span * 0.26)
		var lip := span * 0.25 + (i % 2) * span * 0.05
		draw_circle(Vector2(x, lip), radius, Color("#433955"), true, -1, true)
		draw_rect(Rect2(x - radius, lip, radius * 2, maxf(1.0, horizon - lip)), Color("#433955"))
		draw_circle(Vector2(x, lip), radius * 0.82, Color("#27253a"), true, -1, true)
		draw_rect(Rect2(x - radius * 0.82, lip, radius * 1.64, maxf(1.0, horizon - lip)), Color("#27253a"))
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), Color("#211e32"))
	for i in 7:
		var stripe := (size.y - horizon) / 7.0
		draw_rect(Rect2(0, horizon + i * stripe, size.x, stripe + 0.5),
			Color("#252237").lerp(Color("#373047"), i / 6.0))
	for i in range(-3, 4):
		var offset := float(i) * size.x * 0.185
		draw_line(Vector2(size.x * 0.5 + offset * 0.07, horizon), Vector2(size.x * 0.5 + offset, size.y),
			Color("#4f4358"), 1, true)
	for ratio in [0.15, 0.39, 0.72]:
		var y: float = lerpf(horizon, size.y, ratio)
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#4b4154"), 1, true)
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("#54476e"), false)

func _partner_idle(at: Vector2, span: float, energy: Color, gold: bool) -> void:
	var cycle := 0.0 if reduced else elapsed
	if not gold:
		# Low, continually changing tongues in Blade mode; no floating gems.
		_flames(at + Vector2(-span * 0.16, -span * 0.015),
			span * 0.66, cycle, 0.56)
		return
	_oval(at, Vector2(0.30, 0.073) * span, Color(energy, 0.72), 1.0)
	for i in 5:
		var t := fposmod(cycle * 0.47 + i * 0.21, 1.0)
		var point := at + Vector2(cos(t * TAU * 1.35 + i) * 0.30, -0.08 - t * 0.65) * span
		_diamond(point, span * (0.013 + (i % 2) * 0.005), Color(energy, 0.80 * sin(t * PI)))
	if gold:
		draw_arc(at - Vector2(0, span * 0.43), span * 0.39, -2.72, -1.92, 10, Color(IVORY, 0.45), 1.0, true)

func _strike(at: Vector2, spot: Vector2, span: float, p: float, hit: float, gold: bool) -> void:
	var energy := (GOLD if gold else VIOLET) if empowered else (STEEL if gold else Color("#b4a3d3"))
	var core := IVORY if gold else Color("#ecd7ff")
	if p < 0.41 and not reduced:
		var charge := smoothstep(0.06, 0.36, p)
		var hand := at + Vector2(0.17 if gold else -0.13, -0.45) * span
		if not gold and empowered:
			_flame_plume(hand, span * 0.57, Vector2(0.28, -1.0), p,
				charge * 0.91, 5, 0.24)
		else:
			_rays(hand, span * 0.24, 5, -1.1, 2.0, 1.0 - charge, energy, charge * 0.77)
			_diamond(hand, span * 0.06 * charge, Color(core, charge))
		return
	if hit < 0.01:
		return
	var spacing := span * (1.0 if empowered else 0.82)
	if gold:
		var s := smoothstep(0.39, 0.57, p)
		_crescent(spot, spacing * 0.47, -2.92, -2.90 + 3.67 * s, spacing * 0.14, energy, core, hit)
		if empowered:
			_crescent(spot + Vector2(span * 0.035, -span * 0.055), spacing * 0.60, -2.95,
				-2.90 + 3.49 * s, spacing * 0.075, GOLD, IVORY, hit * 0.61)
		_rays(spot, spacing * 0.53, 9, -2.70, 4.80, smoothstep(0.48, 1, p), energy, hit)
	else:
		if empowered:
			# The blade sends a curling sheet outward, then the point of
			# impact erupts upward. Separate ash fragments peel off the tips.
			var sweep := smoothstep(0.44, 0.63, p)
			var front := spot + Vector2(-0.47 + 0.26 * sweep, 0.10) * spacing
			_flame_plume(front, spacing * 1.27, Vector2(1.0, -0.29),
				p + 0.37, hit, 6, 0.36)
			_flames(spot + Vector2(0.07, 0.34) * span, span * 1.36, p, hit * 0.88)
		else:
			var s := smoothstep(0.43, 0.59, p)
			var slash := Vector2(0.66, 0.54).normalized() * spacing
			_talon(spot, slash, spacing * 0.12, s, INK, energy, hit)
			_talon(spot + Vector2(span * 0.09, span * 0.03), Vector2(0.63, -0.52).normalized() * spacing * 0.80,
				spacing * 0.085, maxf(0.0, s - 0.13), INK, core, hit)
			_rays(spot, spacing * 0.55, 10, -2.82, 3.12, smoothstep(0.48, 1, p), energy, hit)
	var edge := hit * (0.42 if reduced else 1.0)
	if gold or not empowered:
		_diamond(spot, span * (0.095 if empowered else 0.060) * edge, Color(core, edge))
	if not reduced and (gold or not empowered):
		var ground := spot + Vector2(0, span * 0.53)
		_oval(ground, Vector2(0.21 + p * 0.30, 0.029 + p * 0.017) * span, Color(energy, hit * 0.54), 1.25)

func _guard(at: Vector2, span: float, p: float, hit: float, gold: bool) -> void:
	var origin := at + Vector2(0.18, -0.43) * span
	var energy := GOLD if gold and empowered else STEEL
	if gold:
		var arc_radius := span * (0.26 + p * 0.12)
		draw_arc(origin, arc_radius, -1.17, 1.17, 20, Color(energy, minf(0.96, 0.55 + hit * 0.45)), maxf(1.0, span * 0.032), true)
		draw_arc(origin, arc_radius + span * 0.036, -0.78, 0.78, 15, Color(IVORY, hit * 0.76), 1.6, true)
		if empowered:
			_diamond(origin + Vector2(arc_radius, 0), span * 0.045, Color(IVORY, hit))
	else:
		for i in 2:
			var radius := span * (0.21 + i * 0.075 + p * 0.10)
			var points := PackedVector2Array([origin + Vector2(radius * 0.18, -radius), origin + Vector2(radius, 0),
				origin + Vector2(radius * 0.17, radius)])
			draw_polyline(points, Color(INK, 0.8 + hit * 0.2), maxf(1.5, span * 0.046), true)
			draw_polyline(points, Color(VIOLET if empowered else Color("#bbb3ce"), 0.45 + hit * 0.50), maxf(1.0, span * 0.016), true)
	_rays(origin + Vector2(span * 0.31, 0), span * 0.35, 6, -1.10, 2.10, p, energy, hit)

func _activation(at: Vector2, span: float, p: float, hit: float, gold: bool) -> void:
	var center := at - Vector2(0, span * 0.44)
	var warmup := smoothstep(0.0, 0.29, p) * (1.0 - smoothstep(0.72, 1.0, p))
	if gold:
		_oval(at, Vector2(0.23 + p * 0.36, 0.055 + p * 0.06) * span, Color(GOLD, warmup * 0.86), 1.7)
		# Excalibur's ward climbs before it opens into a split sunburst. No
		# fullscreen flash, no invented transformation or additional damage.
		for i in 3:
			var width := span * (0.23 + i * 0.08 + hit * 0.12)
			var z := center + Vector2(0, span * (0.24 - i * 0.17 - p * 0.32))
			_oval(z, Vector2(width, width * 0.21), Color(GOLD, warmup * (0.63 + i * 0.08)), 1.4)
		for face in [-1.0, 1.0]:
			var f: float = face
			var crown := center + Vector2(f * span * 0.17, -span * 0.09)
			_crescent(crown, span * 0.46, -2.40 if f < 0 else -1.60, -0.19 if f < 0 else 0.61,
				span * 0.09, GOLD, IVORY, hit * 0.9)
		_rays(center, span * 0.62, 11, -3.66, 4.14, p, GOLD, hit)
		_diamond(at + Vector2(0.44, -0.76) * span, span * 0.09 * hit, Color(IVORY, hit * 0.9))
	else:
		# A smaller lick climbs the actual sword side as the larger
		# black fire rises behind Clover. The face remains readable.
		var hand := at + Vector2(0.30, -0.37) * span
		_flame_plume(hand, span * 0.90, Vector2(0.33, -1.0), p + 0.23,
			hit * 0.90, 5, 0.24)


func _flames(at: Vector2, span: float, p: float, opacity: float) -> void:
	_flame_plume(at, span, Vector2.UP, p, opacity, 9, 0.74)


## A tongue is a gently curling, tapered ribbon, not a five-vertex spike.
## Sample both sides at the same axial height so the contour can't cross
## itself as it flickers; direction enables both fire jets and rising flames.
static func flame_shape(foot: Vector2, axis: Vector2, length: float,
		width: float, phase: float, curl: float, jet := false) -> PackedVector2Array:
	var along := axis.normalized()
	var across := along.orthogonal()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 15:
		var t := float(i) / 14.0
		var bend := (sin(t * TAU * 0.85 + phase) - sin(phase)) * width * 0.29 * t
		bend += curl * width * t * t
		var bulb := pow(maxf(0.0, sin(PI * (0.32 + 0.68 * t))), 0.76)
		var ripple := 0.86 + 0.14 * sin(phase * 1.14 + t * TAU * 1.2)
		if jet:
			bulb *= 0.12 + 0.88 * smoothstep(0.0, 0.36, t)
		var half_width := width * bulb * ripple * 0.5 if i < 14 else 0.0
		var center := foot + along * length * t + across * bend
		left.append(center - across * half_width)
		if i < 14: # shared single tip, not a zero-length polygon edge
			right.append(center + across * half_width)
	right.reverse()
	left.append_array(right)
	return left


func _flame_plume(at: Vector2, span: float, direction: Vector2, clock: float,
		opacity: float, count: int, spread: float, width_scale := 1.0) -> void:
	if opacity < 0.015 or span < 2.0:
		return
	var axis := direction.normalized()
	var across := axis.orthogonal()
	var time := clock * 14.0
	var jet := width_scale < 0.55
	# A shared bed of fire joins all the roots. This prevents the result
	# from resembling individually planted ribbons on the ground.
	var bed := PackedVector2Array()
	for i in 24:
		var angle := float(i) / 24.0 * TAU
		bed.append(at + across * cos(angle) * span * (spread * 0.51 + 0.07)
			+ axis * (0.036 + sin(angle) * 0.060) * span)
	if absf(axis.x) < 0.65:
		draw_colored_polygon(bed, Color(FIRE_MID, opacity * 0.95))
	# Broad overlapping tongues give the plume a solid black silhouette.
	for i in count:
		var lane := float(i) / maxf(1.0, float(count - 1)) * 2.0 - 1.0
		var seed := float(i) * 2.39
		var flicker := sin(time * (0.86 + 0.045 * i) + seed)
		var curl := sin(time * 0.71 + seed * 1.4) * 0.58 + lane * 0.40
		var foot := at + across * lane * span * spread * (0.12 if jet else 0.5)
		foot += axis * span * (0.005 if jet else (0.025 + 0.04 * absf(lane)))
		var length := span * (0.30 + 0.37 * (1.0 - absf(lane)) + flicker * 0.11)
		length *= 0.55 + opacity * 0.45
		var width := span * (0.22 + 0.045 * cos(seed)) * width_scale
		var outline := flame_shape(foot, axis, length, width, time + seed, curl, jet)
		draw_colored_polygon(outline, Color(FIRE_EDGE, opacity * 0.90))
		var body := flame_shape(foot, axis, length * 0.975, width * 0.90, time + seed, curl, jet)
		draw_colored_polygon(body, Color(FIRE_MID, opacity))
		var core := flame_shape(foot, axis, length * 0.92, width * 0.76, time + seed, curl, jet)
		draw_colored_polygon(core, Color(FIRE_CORE, opacity))
	# Little separated curls of burning ash rise and vanish instead of
	# radial straight lines or diamond-shaped magic sparkles.
	for i in count + 2:
		var life := fposmod(clock * 1.75 + i * 0.38197, 1.0)
		var fade := sin(life * PI) * opacity
		if fade < 0.045:
			continue
		var lateral := sin(i * 2.41 + life * 3.3) * span * (spread * 0.55 + life * 0.10)
		var foot := at + axis * span * (0.20 + life * 0.62) + across * lateral
		var height := span * (0.058 + (i % 3) * 0.014) * (1.0 - life * 0.55)
		var ash := flame_shape(foot, axis, height, height * 0.42, time + i, sin(i + life * 4.0))
		draw_colored_polygon(ash, Color(FIRE_EDGE, fade * 0.77))
		draw_colored_polygon(flame_shape(foot, axis, height * 0.83, height * 0.27,
			time + i, sin(i + life * 4.0)), Color(FIRE_CORE, fade))


func _talon(at: Vector2, slash: Vector2, thickness: float, reach: float, dark: Color, edge: Color, opacity: float) -> void:
	if reach < 0.02 or opacity < 0.015:
		return
	var start := at - slash * 0.5
	var tip := start + slash * reach
	var normal := slash.normalized().orthogonal()
	var taper := start.lerp(tip, 0.48)
	var cut := PackedVector2Array([start, taper + normal * thickness * 0.55, tip, taper - normal * thickness])
	draw_colored_polygon(cut, Color(dark, opacity))
	draw_polyline(PackedVector2Array([start, taper + normal * thickness * 0.55, tip]), Color(edge, opacity),
		maxf(1.0, thickness * 0.19), true)

func _crescent(at: Vector2, radius: float, start: float, end: float, width: float, edge: Color, core: Color, opacity: float) -> void:
	if end - start < 0.04 or opacity < 0.015:
		return
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var dir := Vector2.from_angle(lerpf(start, end, t))
		var taper := (0.04 + 0.96 * sin(t * PI)) * width
		outer.append(at + dir * radius)
		inner.append(at + dir * (radius - taper))
	var polygon := outer.duplicate()
	inner.reverse()
	polygon.append_array(inner)
	draw_colored_polygon(polygon, Color(edge, opacity * 0.85))
	draw_polyline(outer, Color(core, opacity * 0.97), maxf(1.0, width * 0.14), true)

func _rays(at: Vector2, radius: float, count: int, start: float, arc: float, travel: float, color: Color, opacity: float) -> void:
	if opacity < 0.015:
		return
	for i in count:
		var dir := Vector2.from_angle(start + arc * (i + 0.10 * (i % 3)) / float(count))
		var gap := radius * (0.18 + travel * (0.48 + (i % 3) * 0.11))
		var tail := at + dir * gap
		var tip := tail + dir * radius * (0.15 + (i % 3) * 0.07) * (1.0 - travel * 0.56)
		draw_line(tail, tip, Color(color, opacity * (0.52 + (i % 3) * 0.21)), maxf(1.0, radius * 0.026), true)
		if i % 2 == 0:
			_diamond(tip, radius * 0.038, Color(color.lightened(0.38), opacity * 0.84))

func _diamond(at: Vector2, radius: float, color: Color) -> void:
	if radius < 0.35 or color.a < 0.01:
		return
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius * 0.48, 0),
		at + Vector2(0, radius), at + Vector2(-radius * 0.48, 0)]), color)

func _oval(at: Vector2, radius: Vector2, color: Color, width: float) -> void:
	if color.a < 0.01:
		return
	var oval := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		oval.append(at + Vector2(cos(a), sin(a)) * radius)
	draw_polyline(oval, color, width, true)

func _shadow(at: Vector2, side: float, opacity: float) -> void:
	var oval := PackedVector2Array()
	for index in 20:
		var angle := TAU * float(index) / 20.0
		oval.append(at + Vector2(cos(angle) * side * 0.29, sin(angle) * side * 0.047))
	draw_colored_polygon(oval, Color(0, 0, 0, 0.57 * opacity))

func _dummy(at: Vector2, side: float, opacity: float, tilt: float) -> void:
	draw_set_transform(at, tilt)
	var wood := Color(Color("#80533f"), opacity)
	var straw := Color(Color("#b98a64"), opacity)
	var edge := Color(Color("#674338"), opacity)
	draw_rect(Rect2(-side * 0.11, -side * 0.022, side * 0.22, side * 0.044), edge)
	draw_rect(Rect2(-side * 0.049, -side * 0.57, side * 0.098, side * 0.57), wood)
	var torso := Rect2(-side * 0.17, -side * 0.64, side * 0.34, side * 0.34)
	draw_rect(torso.grow(maxf(1.0, side * 0.017)), edge)
	draw_rect(torso, straw)
	for i in 3:
		var y: float = -side * (0.62 - i * 0.055)
		draw_line(Vector2(-side * 0.155, y), Vector2(side * 0.155, y + side * 0.026), Color(Color("#624437"), opacity * 0.70), 1, true)
	draw_circle(Vector2(0, -side * 0.73), side * 0.097, Color(Color("#c4996c"), opacity), true, -1, true)
	draw_circle(torso.get_center(), side * 0.087, edge, false, maxf(1.0, side * 0.016), true)
	draw_circle(torso.get_center(), side * 0.025, edge, true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _butterflies(center:Vector2,radius:float,time:float,alpha:float,white:bool)->void:
	var tint:=Color(1,1,1,alpha*.9) if white else Color(.20,.18,.29,alpha*.95)
	for i in 10:
		var angle:=float(i)*TAU/10.0+time*.9
		var at:=center+Vector2(cos(angle),sin(angle)*.70)*radius*(.48+.40*sin(float(i)*3.0+time))
		var w:=maxf(2.0,radius*.085)*(.55+.45*absf(sin(time*9.0+i)))
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(-w,-w),at+Vector2(-w*1.35,0),at+Vector2(-w,w*.55)]),tint)
		draw_colored_polygon(PackedVector2Array([at,at+Vector2(w,-w),at+Vector2(w*1.35,0),at+Vector2(w,w*.55)]),tint)

func _helmet_burst(at:Vector2,span:float,p:float,start:float)->void:
	var t:=clampf((p-start)/maxf(.01,1.0-start),0,1)
	var bloom:=1.0-t
	_diamond(at,span*.22*bloom,Color(1,.92,.85,bloom))
	for i in range(10):
		var angle:=float(i)*TAU/10
		var pos:=at+Vector2.from_angle(angle)*span*(.10+.45*t)
		_diamond(pos,span*.045*(1.0-t*.65),Color(.24,.16,.24,bloom))
	_rays(at,span*.55,12,-PI,TAU,t,Color("#e8a0a6"),bloom)

func _crimson_wave(at:Vector2,spot:Vector2,target_span:float,span:float,p:float,direction:float)->void:
	var origin:=at+Vector2(.22*direction,-.60)*span
	var tint:=Color("#f23243")
	var gather:=smoothstep(.02,.25,p)*(1.0-smoothstep(.30,.43,p))
	_rays(origin,span*.52,14,-PI,TAU,p,tint,gather)
	_oval(origin,Vector2(span*.43,span*.20),Color(tint,gather),maxf(1,span*.02))
	var flight:=smoothstep(.28,.65,p)
	var opacity:=smoothstep(.26,.36,p)*(1.0-smoothstep(.68,.88,p))
	var wave_tex:Texture2D=load(CRIMSON_WAVE_PATH)
	var impact_tex:Texture2D=load(CRIMSON_IMPACT_PATH)
	if wave_tex==null or impact_tex==null:return
	var h:=minf(size.y*.95,span*1.38)
	var w:=h*clampf(float(wave_tex.get_width())/float(wave_tex.get_height()),.35,1.5)
	var center:=origin.lerp(spot,flight)
	center.y=clampf(center.y,h*.5,size.y-h*.5)
	if reduced:opacity=.90;center=spot;center.y=clampf(center.y,h*.5,size.y-h*.5)
	for i in [2,1,0]:
		var dest:=Rect2(center-Vector2(w*.5+span*.12*i*direction,h*.5),Vector2(w,h))
		draw_set_transform(dest.get_center(),0,Vector2(direction,1))
		draw_texture_rect(wave_tex,Rect2(-dest.size*.5,dest.size),false,Color(1,1,1,opacity*(1.0 if i==0 else .24)))
		draw_set_transform(Vector2.ZERO)
	var blast:=smoothstep(.57,.68,p)*(1.0-smoothstep(.83,.995,p))
	if reduced:blast=.85
	_crimson_impact(spot,target_span*1.55,blast,impact_tex)
func _crimson_impact(spot:Vector2,span:float,opacity:float,texture:Texture2D=null)->void:
	if texture==null:texture=load(CRIMSON_IMPACT_PATH)
	if texture==null or opacity<=.01:return
	draw_texture_rect(texture,Rect2(spot-Vector2.ONE*span*.5,Vector2.ONE*span),false,Color(1,1,1,opacity))
	_rays(spot,span*.48,14,-PI,TAU,1-opacity,Color("#ff545a"),opacity)

func _floating_hit(at:Vector2,amount:int,span:float,p:float,color:Color,start:float)->void:
	if amount<=0 or reduced or p<start or p>=1.0:return
	var life:=clampf((p-start)/maxf(.01,1.0-start),0,1)
	var alpha:=smoothstep(0,.13,life)*(1-smoothstep(.66,.99,life))
	if alpha<=.01:return
	var font:=ThemeDB.fallback_font
	var points:=clampi(roundi(span*.145),11,23)
	var label:=str(amount)
	var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	var loc:=Vector2(clampf(at.x-width*.5,2,maxf(2,size.x-width-2)),clampf(at.y-span*.20*life,points+1,maxf(points+1,size.y-3)))
	draw_string_outline(font,loc,label,HORIZONTAL_ALIGNMENT_LEFT,-1,points,3,Color(.06,.035,.08,alpha))
	draw_string(font,loc,label,HORIZONTAL_ALIGNMENT_LEFT,-1,points,Color(color,alpha))
func _impact_echo(at:Vector2,span:float,p:float,color:Color)->void:
	if reduced:return
	var burst:=smoothstep(.45,.52,p)*(1-smoothstep(.64,.92,p))
	if burst<=.015:return
	var growth:=smoothstep(.48,.85,p)
	_oval(at,Vector2(span*.25,span*.17)*(1+growth*.58),Color(color,burst*.66),maxf(1,span*.017))
	for i in range(9):
		var angle:=float(i)*TAU/9.0
		var pos:=at+Vector2.from_angle(angle)*span*(.13+.38*growth)
		_diamond(pos,maxf(1.0,span*.023*(1-growth*.5)),Color(color,burst*.72))
