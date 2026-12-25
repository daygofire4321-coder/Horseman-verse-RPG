extends "res://scripts/blades/practice_stage.gd"
## Retains real Blades hero art, weapon poses and FX from the practice stage,
## but uses the authored encounter location and a real opponent, not the dummy.
var scenery: Texture2D
var enemy_texture: Texture2D
var enemy_action_texture: Texture2D
var enemy_action_region := Rect2()
var enemy_windup_texture: Texture2D
var enemy_windup_region := Rect2()
var enemy_recover_texture:Texture2D
var enemy_recover_region:=Rect2()
var enemy_guard_texture: Texture2D
var enemy_guard_region := Rect2()
var enemy_region := Rect2()
var enemy_ko_texture: Texture2D
var enemy_ko_region := Rect2()
var enemy_ko_variants: Array[Texture2D] = []
var enemy_ko_regions: Array[Rect2] = []
var retain_knockout := false
var enemy_variants: Array[Texture2D] = []
var variant_regions: Array[Rect2] = []
var enemy_flipped := false
var enemy_name := ""
var countered := false
var player_defeated := false
var always_blade := false
var first_clash := false
var first_clash_fire := false
var morgan_duel := false
var morgan_spike := false
var finale_spell:Dictionary={}
var finale_reflected:=false
var finale_poison_hit:=0
var lead_hp_ratio := 1.0
var enemy_hp_ratio := 1.0
static var _regions: Dictionary = {}


func setup_story(battle: RefCounted, tint: Color, cue: String, was_powered := false,
		background: Texture2D = null) -> void:
	setup(battle.fighter, tint, cue, battle.active_turns > 0, battle.target_hp > 0, was_powered)
	if battle.fighter==Techniques.MORDRED:set_mordred_helmet(battle.helmet_intact,battle.helmet_just_broke and not cue.is_empty())
	name = "BladesStoryBattleStage"
	scenery = background
	enemy_name = battle.enemy
	first_clash=battle.is_first_clash()
	first_clash_fire=first_clash and battle.first_clash_attack(battle.turn)=="Black fireball"
	morgan_duel = battle.is_morgan_duel()
	morgan_spike = battle.turn % 2 == 0
	finale_spell=battle.finale_last_spell.duplicate() if battle.is_finale_holdout() and not cue.is_empty() else {}
	finale_reflected=battle.finale_reflected if battle.is_morgan_finale() else false
	finale_poison_hit=battle.finale_poison_hit
	countered = battle.last_counter > 0 and not cue.is_empty()
	if not cue.is_empty():display_damage=battle.last_damage;display_counter=battle.last_counter
	audio_counter = countered
	audio_result = ("victory" if battle.success() and str(battle.result) != "story_defeat" else "defeat") if battle.finished() and not cue.is_empty() else ""
	player_defeated = battle.hp <= 0
	always_blade = battle.spec.get("always_blade", false) == true and battle.allow_blade
	lead_hp_ratio = clampf(float(battle.hp) / maxf(1.0, battle.max_hp), 0.0, 1.0)
	enemy_hp_ratio = clampf(float(battle.target_hp) / maxf(1.0, battle.max_target_hp), 0.0, 1.0)
	enemy_flipped = bool(battle.spec.get("enemy_faces_right", false))
	retain_knockout = (fighter == "calysta" or battle.spec.get("id","")=="ch18_wampus") and bool(battle.spec.get("nonlethal_ko", false))
	# The climax can supply an alternate, unarmed canon form without changing
	# normal/practice sprites or the separate powered weapon form.
	var alternate_idle := _load_story_texture(battle.spec.get("player_sprite", ""))
	if alternate_idle != null and alternate_idle.get_size() == FRAME_SIZE:
		sprite = alternate_idle
		if battle.fighter == "arthur": blade_sprite = alternate_idle
	var alternate_actions := _load_story_texture(battle.spec.get("player_action_atlas", ""))
	if alternate_actions != null and alternate_actions.get_size() == Vector2(FRAME_SIZE.x * 4.0, FRAME_SIZE.y):
		actions = alternate_actions
		if battle.fighter == "arthur": blade_actions = alternate_actions
	if battle.fighter == "arthur":
		always_blade = true
		empowered = true
		audio_result = ""
	var path := _texture_path(battle.spec.get("enemy_sprite", ""))
	enemy_texture = _load_story_texture(path)
	if enemy_texture != null:
		enemy_region = _region_for(path, enemy_texture)
	var action_key:Variant=battle.spec.get("enemy_action_sprite","")
	if battle.is_morgan_finale() and not finale_spell.is_empty():action_key="morgan_cast_"+str(finale_spell.fx)
	if first_clash and not first_clash_fire:action_key=""
	var attack_path := _texture_path(action_key)
	enemy_action_texture = _load_story_texture(attack_path)
	if enemy_action_texture != null:
		enemy_action_region = _region_for(attack_path, enemy_action_texture)
	if battle.is_finale_holdout():
		var windup_key:="ch22_morgan_windup" if battle.is_morgan_finale() else "mordred_berserker_unmasked_windup"
		enemy_windup_texture=_load_story_texture(windup_key)
		if enemy_windup_texture!=null:enemy_windup_region=_region_for(_texture_path(windup_key),enemy_windup_texture)
	if battle.fighter == "arthur" or battle.is_morgan_duel():
		var windup_path := _texture_path("ch22_morgan_windup" if battle.is_morgan_duel() else "ch17_mordred_windup")
		var guard_path := _texture_path("ch22_morgan_guard" if battle.is_morgan_duel() else "ch17_mordred_guard")
		enemy_windup_texture = _load_story_texture(windup_path)
		enemy_guard_texture = _load_story_texture(guard_path)
		if enemy_windup_texture != null: enemy_windup_region = _region_for(windup_path, enemy_windup_texture)
		if enemy_guard_texture != null: enemy_guard_region = _region_for(guard_path, enemy_guard_texture)
	if not path.is_empty():
		var polished_windup:=path.get_basename()+"_polish_windup.png"
		var polished_attack:=path.get_basename()+"_polish_attack.png"
		var polished_recover:=path.get_basename()+"_polish_recover.png"
		var windup:=_load_story_texture(polished_windup)
		if windup!=null:enemy_windup_texture=windup;enemy_windup_region=_region_for(polished_windup,windup)
		if enemy_action_texture==null:
			var attack:=_load_story_texture(polished_attack)
			if attack!=null:enemy_action_texture=attack;enemy_action_region=_region_for(polished_attack,attack)
		enemy_recover_texture=_load_story_texture(polished_recover)
		if enemy_recover_texture!=null:enemy_recover_region=_region_for(polished_recover,enemy_recover_texture)
	if retain_knockout and not path.is_empty():
		var ko_path := path.get_basename() + "_ko.png"
		enemy_ko_texture = _load_story_texture(ko_path)
		if enemy_ko_texture != null:
			enemy_ko_region = _region_for(ko_path, enemy_ko_texture)
	enemy_variants.clear()
	variant_regions.clear()
	enemy_ko_variants.clear()
	enemy_ko_regions.clear()
	var variants: Variant = battle.spec.get("enemy_variants", [])
	if variants is Array:
		for raw in variants.slice(0, 2):
			var extra_path := _texture_path(raw)
			var extra := _load_story_texture(extra_path)
			if extra != null:
				enemy_variants.append(extra)
				variant_regions.append(_region_for(extra_path, extra))
				if retain_knockout:
					var ko_path := extra_path.get_basename() + "_ko.png"
					var ko := _load_story_texture(ko_path)
					enemy_ko_variants.append(ko)
					enemy_ko_regions.append(_region_for(ko_path, ko) if ko != null else Rect2())


static func _region_for(path: String, texture: Texture2D) -> Rect2:
	if _regions.has(path):
		return _regions[path]
	var bitmap := texture.get_image()
	if bitmap != null and bitmap.is_compressed():
		bitmap.decompress()
	var region := Rect2(bitmap.get_used_rect()) if bitmap != null else Rect2()
	if region.size.x < 1.0 or region.size.y < 1.0:
		region = Rect2(Vector2.ZERO, texture.get_size())
	_regions[path] = region
	return region


static func _texture_path(value: Variant) -> String:
	var path := str(value)
	if path.is_empty() or ".." in path or "\\" in path:
		return ""
	if not path.begins_with("res://"):
		# Relative keys refer to the existing Blades practice sprite directory.
		if "/" in path:
			return ""
		path = "res://assets/blades/practice/" + path
		if path.get_extension().is_empty():
			path += ".png"
	if not path.begins_with("res://assets/blades/") or path.get_extension() not in ["png", "webp"]:
		return ""
	return path


static func _load_story_texture(value: Variant) -> Texture2D:
	var path := _texture_path(value)
	if not path.is_empty() and ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return null


func pose_texture(frame: int, progress: float) -> Texture2D:
	# An already-drawn canon sword can remain in the hand without making its
	# underlying attack boost (or Calysta's ward) permanent.
	if always_blade:
		return blade_sprite if frame < 0 else blade_actions
	return super.pose_texture(frame, progress)


func _draw() -> void:
	super._draw()
	if morgan_duel and countered: _draw_morgan_counter()
	if first_clash_fire and countered:_draw_first_clash_fire()
	if not finale_spell.is_empty():_draw_finale_counter()
	if sprite == null or size.x < 10.0 or size.y < 10.0:
		return
	# Small unobtrusive meters over the settled formation. Numeric health
	# remains available in the HUD during motion; KO opponents lose their bar.
	var phase := beat(fighter, move, elapsed, reduced)
	if not reduced and phase.progress < 1.0:
		return
	var base := size.y - clampf(size.y * 0.046, 5.0, 13.0)
	var side := minf(size.y * 0.76, size.x * 0.42)
	var top := maxf(4.0, base - side * 1.04)
	if not player_defeated:
		_health_line(Vector2(size.x * 0.27, top), side, lead_hp_ratio, Color("#a7d8b1"))
	if target_present:
		_health_line(Vector2(size.x * 0.74, top), side, enemy_hp_ratio, Color("#eb957f"))


## Morgan's particles travel as black mineral shards; a condensed spike is
## deliberately distinct from ordinary raw-magic counter fire.
func _draw_first_clash_fire()->void:
	var phase:=beat(fighter,move,elapsed,reduced)
	var p:float=phase.progress
	var begin:=.32 if cue_kind(move)=="guard" else .55
	if p<begin or p>=.98:return
	var t:=clampf((p-begin)/(.98-begin),0.,1.)
	var side:=minf(size.y*.76,size.x*.42)
	var base:=size.y-clampf(size.y*.046,5.,13.)
	var source:=Vector2(size.x*.70,base-side*.69)
	var target:=Vector2(size.x*.27,base-side*.46)
	var alpha:=sin(t*PI)
	if reduced:t=.65;alpha=.8
	for i in 8:
		var delay:=float(i)*.055
		var travel:=clampf(t-delay,0.,1.)
		var point:=source.lerp(target,travel)+Vector2(0,sin(i*2.3+t*10.)*side*.055)
		var radius:=side*(.07+.05*sin(travel*PI))*(1.0-i*.055)
		draw_circle(point,radius*1.22,Color(.48,.10,.72,alpha*.55))
		draw_circle(point,radius,Color(.035,.018,.06,alpha*.95))
		draw_colored_polygon(PackedVector2Array([point+Vector2(radius*.8,-radius*.45),point+Vector2(radius*2.0,-radius*.8),point+Vector2(radius*1.25,radius*.36),point+Vector2(0,radius*.54)]),Color(.07,.025,.12,alpha*.84))
	if t>.58:
		var hit:=sin((t-.58)/.42*PI)
		draw_arc(target,side*.23,0.,TAU,24,Color(.72,.25,.96,hit*.9),maxf(1.,side*.018),true)

func _draw_morgan_counter() -> void:
	var phase := beat(fighter,move,elapsed,reduced)
	var p:float = phase.progress
	var begin := .30 if cue_kind(move)=="guard" else .55
	if p<begin or p>=.98:return
	var t:=clampf((p-begin)/(.98-begin),0.,1.)
	var side:=minf(size.y*.76,size.x*.42)
	var base:=size.y-clampf(size.y*.046,5.,13.)
	var source:=Vector2(size.x*.70,base-side*.64)
	var target:=Vector2(size.x*.27,base-side*.47)
	var alpha:=sin(t*PI)
	if reduced:
		t=.60;alpha=.8
	var count:=14 if morgan_spike else 7
	for i in count:
		var offset:=Vector2(cos(float(i)*2.4),sin(float(i)*2.4))*side*.15*(1.0-t)
		var pos:=source.lerp(target,t)+offset
		var length:=side*(.12 if morgan_spike else .055)*(1.+.15*sin(i))
		var tip:=pos+Vector2(-length,0)
		var shard:=PackedVector2Array([tip,pos+Vector2(length*.24,-length*.20),pos+Vector2(length*.66,0),pos+Vector2(length*.24,length*.20)])
		draw_colored_polygon(shard,Color(.06,.035,.11,alpha))
		draw_line(tip,pos+Vector2(length*.24,-length*.20),Color(.71,.51,.92,alpha*.78),maxf(1.,side*.008),true)
	if morgan_spike and t>.48:
		var flash:=sin((t-.48)/.52*PI)
		draw_arc(target,side*.27,PI*.65,PI*1.35,16,Color(.82,.64,1.,flash*.78),maxf(1.,side*.022),true)

func _health_line(at: Vector2, side: float, fraction: float, fill: Color) -> void:
	var width := maxf(20.0, side * 0.40)
	var height := clampf(side * 0.025, 3.0, 6.0)
	var bar := Rect2(at.x - width * 0.5, at.y, width, height)
	draw_rect(bar.grow(1.0), Color("#171526"))
	draw_rect(bar, Color("#564255"))
	draw_rect(Rect2(bar.position, Vector2(width * fraction, height)), fill)


func _court(base: float, span: float) -> void:
	if scenery == null:
		# A missing texture does not make the fight unusable, but never
		# replace an authored opponent with the practice dummy.
		super._court(base, span)
		return
	var dimensions := scenery.get_size()
	var scale := maxf(size.x / dimensions.x, size.y / dimensions.y)
	var visible := size / scale
	var offset := Vector2((dimensions.x - visible.x) * 0.5,
		(dimensions.y - visible.y) * 0.67)
	draw_texture_rect_region(scenery, Rect2(Vector2.ZERO, size), Rect2(offset, visible))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.035, 0.07, 0.27))
	# Ground the sprites in a soft shadow gradient without obscuring the art.
	for i in 10:
		var fraction := float(i) / 10.0
		var strip_y := lerpf(base - span * 0.14, size.y, fraction)
		draw_rect(Rect2(0, strip_y, size.x, size.y / 35.0 + 1.0),
			Color(0.02, 0.02, 0.04, 0.018 + fraction * 0.022))
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color("#54476e"), false)


func keep_defeated_target() -> bool:
	return retain_knockout


func _dummy(at: Vector2, side: float, opacity: float, tilt: float) -> void:
	if enemy_name=="Wampus-cat":side*=1.45
	var phase: Dictionary = beat(fighter, move, elapsed, reduced)
	var p: float = phase.progress
	if not target_present and retain_knockout and (reduced or p > 0.49):
		var fall := 1.0 if reduced else smoothstep(0.49, 0.84, p)
		var spread := minf(side * 0.32, maxf(0.0, size.x - at.x - side * 0.45))
		for i in enemy_variants.size():
			var shift := -spread if i == 0 else spread
			_draw_knockout(at + Vector2(shift, -side * 0.08), side * 0.82, fall,
				enemy_variants[i], variant_regions[i], enemy_ko_variants[i], enemy_ko_regions[i])
		_draw_knockout(at, side, fall, enemy_texture, enemy_region, enemy_ko_texture, enemy_ko_region)
		return
	# Counterattacks use a separate recovery/approach beat. In reduced-motion
	# mode hold the stationary pose; the UI still reports the exact damage.
	if countered and not reduced and target_present and cue_kind(move) != "guard" and not morgan_duel and str(finale_spell.get("fx","")) not in ["fog","lightning","needles","crimson"]:
		var reach := smoothstep(0.56, 0.72, p) * (1.0 - smoothstep(0.72, 0.99, p))
		at.x -= side * 0.18 * reach
		tilt -= reach * 0.10
	if enemy_texture == null:
		# Last-resort neutral silhouette for an unavailable enemy resource;
		# the label and encounter rules are still the actual authored enemy.
		var tint := Color("#111427")
		tint.a = opacity
		draw_set_transform(at, tilt * 0.35)
		draw_circle(Vector2(0, -side * 0.78), side * 0.095, tint)
		draw_colored_polygon(PackedVector2Array([Vector2(-side * 0.16, -side * 0.68),
			Vector2(side * 0.15, -side * 0.68), Vector2(side * 0.10, -side * 0.35),
			Vector2(side * 0.14, 0), Vector2(side * 0.035, 0), Vector2(0, -side * 0.29),
			Vector2(-side * 0.10, 0), Vector2(-side * 0.20, 0),
			Vector2(-side * 0.10, -side * 0.35)]), tint)
		draw_set_transform(Vector2.ZERO)
		return
	# The warehouse's multiple aggressors share a single health pool /
	# counter action. Render the two supporting silhouettes behind the
	# foreground opponent, with full bounds respected even in phone layout.
	var spread := minf(side * 0.36, maxf(0.0, size.x - at.x - side * 0.29))
	for i in enemy_variants.size():
		var shift := -spread if i == 0 else spread
		var behind := at + Vector2(shift, -side * 0.055)
		_draw_enemy(behind, side * 0.85, opacity * 0.92, tilt,
			enemy_variants[i], variant_regions[i], p)
	var counter_start := 0.33 if cue_kind(move) == "guard" else 0.56
	var attacking := enemy_action_texture != null and countered and p >= counter_start and p < (0.78 if enemy_recover_texture!=null else 0.94)
	if attacking:
		_draw_enemy(at, side, opacity, tilt, enemy_action_texture, enemy_action_region, p)
	elif enemy_recover_texture!=null and countered and p>=.78 and p<.97:
		_draw_enemy(at,side,opacity,tilt,enemy_recover_texture,enemy_recover_region,p)
	elif enemy_windup_texture != null and countered and p >= counter_start - 0.19 and p < counter_start:
		_draw_enemy(at, side, opacity, tilt, enemy_windup_texture, enemy_windup_region, p)
	elif enemy_guard_texture != null and cue_kind(move) == "strike" and p >= 0.25 and p < counter_start:
		_draw_enemy(at, side, opacity, tilt, enemy_guard_texture, enemy_guard_region, p)
	else:
		_draw_enemy(at, side, opacity, tilt, enemy_texture, enemy_region, p)


## A hit tips the opponent down toward the floor; then the matched hand-
## painted KO pose remains motionless, with no HP or legal target.
func _draw_knockout(at: Vector2, side: float, fall: float, standing: Texture2D,
		standing_region: Rect2, prone: Texture2D, prone_region: Rect2) -> void:
	if fall >= 0.995 and prone != null:
		var extent := prone_region.size
		var fit := minf(side * 0.99 / extent.x, side * 0.37 / extent.y)
		var width := extent.x * fit
		var height := extent.y * fit
		draw_texture_rect_region(prone, Rect2(at.x - width * 0.5, at.y - height, width, height), prone_region)
		return
	if standing == null:
		# Rare missing-art fallback remains visibly grounded.
		draw_rect(Rect2(at.x - side * 0.34, at.y - side * 0.18, side * 0.68, side * 0.18), Color("#171526"))
		return
	var extent := standing_region.size
	var fit := minf(side * 0.94 / extent.y, side * 1.02 / extent.x)
	var width := extent.x * fit
	var height := extent.y * fit
	var rotation := fall * PI * 0.5
	var half_height := (absf(cos(rotation)) * height + absf(sin(rotation)) * width) * 0.5
	draw_set_transform(at - Vector2(0, half_height), rotation,
		Vector2(-1.0 if enemy_flipped else 1.0, 1.0))
	draw_texture_rect_region(standing, Rect2(-width * 0.5, -height * 0.5, width, height), standing_region)
	draw_set_transform(Vector2.ZERO)


func _draw_enemy(at: Vector2, side: float, opacity: float, tilt: float,
		texture: Texture2D, region: Rect2, progress: float) -> void:
	var extent := region.size
	var fit := minf(side * 0.94 / extent.y, side * 1.02 / extent.x)
	var width := extent.x * fit
	var height := extent.y * fit
	var idle := 0.0 if reduced or progress < 1.0 else sin(elapsed * 2.8) * 0.011
	height *= 1.0 + idle
	draw_set_transform(at, tilt * 0.35, Vector2(-1.0 if enemy_flipped else 1.0, 1.0))
	draw_texture_rect_region(texture, Rect2(-width * 0.5, -height, width, height),
		region, Color(1.0, 1.0, 1.0, opacity))
	draw_set_transform(Vector2.ZERO)


func _pose(at: Vector2, width: float, height: float, tilt: float, tint: Color,
		frame: int, progress: float) -> void:
	# Keep the last empowered strike intact, but settle a defeated lead after
	# the beat rather than having the standing sprite keep bouncing.
	if player_defeated and progress >= 0.88:
		tilt -= 0.25
		height *= 0.77
		tint.a *= 0.58
	super._pose(at, width, height, tilt, tint, frame, progress)

func _draw_finale_counter()->void:
	var p:float=beat(fighter,move,elapsed,reduced).progress
	if p>=1.0 and not reduced:return
	var span:=minf(size.y*.76,size.x*.42)
	var home:=Vector2(size.x*.27,size.y*.94-span*.40)
	var foe:=Vector2(size.x*.74,size.y*.94)
	var opacity:=sin(clampf((p-.45)/.55,0,1)*PI) if not reduced else .80
	var kind:=str(finale_spell.get("fx",""))
	if kind=="crimson":
		_crimson_wave(foe,home,span,span,clampf((p-.42)/.58,0,1),-1)
		return
	if kind in ["fog","needles","lightning"]:
		var key:="res://assets/blades/practice/morgan_spell_"+kind+".webp"
		var tex:Texture2D=load(key)
		if tex==null:return
		var at:=foe-Vector2(0,span*.4) if kind=="needles" and finale_reflected else home
		var tint:=Color(.65,1,.4,opacity) if str(finale_spell.get("status",""))=="poison" else Color(1,1,1,opacity)
		draw_texture_rect(tex,Rect2(at-Vector2.ONE*span*.6,Vector2.ONE*span*1.2),false,tint)
	else:_rays(home,span*.5,12,-PI,TAU,p,Color("#ff4759"),opacity)
