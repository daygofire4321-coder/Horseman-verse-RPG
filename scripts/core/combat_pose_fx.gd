extends RefCounted
## Draws short, non-interactive battle feedback. All inputs come from the
## already-accepted turn; this helper does not advance combat or write saves.
const ROOT := "res://assets/love_beyond/pixel_battles/actions/"
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const EnemyMotion := preload("res://scripts/core/enemy_sprite_motion.gd")
const MoveTrail := preload("res://scripts/core/combat_move_trail.gd")
const OptionalArt = preload("res://scripts/core/optional_art_loader.gd")
const PALE := Color("#fff2bb")
const ICE := Color("#9ad8ff")
const PURPLE := Color("#bb9cff")
const RED := Color("#ff624e")
const GREEN := Color("#8bffce")

const Forms := preload("res://scripts/core/episode_zero_forms.gd")
const FIGHTERS := ["asmodeus", "haniel", "alric", "joren", "azazel", "azrael", "uriel", "michael", "infernal_devotee_ally", "household_wyvern", "tavia_guest"]
const IDLE_HOLD := [0.82, 1.10, 1.32, 0.91, 1.19, 1.36, 1.06, 1.13, 1.23, 1.02, 1.16]
const WINDUP_SECONDS := 0.105
const STRIKE_SECONDS := 0.15
const RECOVERY_SECONDS := 0.13
const HEAVY_HOLD := 0.068
const COUNTER_HIT := 0.18
const IDLE_LOOP_META := &"party_idle_loop"
const IDLE_BASE_META := &"party_idle_base"
static var _offset_shader: Shader


const Profile := preload("res://scripts/core/love_technique_profiles.gd")
const POSE_TWEEN := &"love_pose_tween"
const MoveGlyph := preload("res://scripts/core/combat_move_burst.gd")


# Per-move marks keep visually similar techniques readable by shape and timing,
# including a ward versus a true heal, or a stone versus a knife.
const STYLES := {
	"tavia_guest":{"valoryn_cut":["scythe",RED],"crimson_dragon":["crimson",RED],"vanguard_stance":["ward",RED]},
	"household_wyvern": {"wyvern_bite":["claw",Color("#e0c89c")],"wyvern_buffet":["restraint",ICE],
		"wyvern_guard":["brace",GREEN],"wyvern_dive":["scythe",Color("#e0c89c")],"wyvern_protect":["ward",GREEN],"wyvern_gale":["scythe",ICE]},
	"infernal_devotee_ally": {"devotee_cleave":["heavy",RED], "devotee_siphon":["dread",PURPLE],
		"devotee_guard":["brace",RED], "devotee_sunder":["expose",RED], "devotee_ember":["ember",RED],
		"devotee_resolve":["ward",RED], "devotee_reap":["dread",PURPLE], "devotee_breaker":["expose",RED], "devotee_tempest":["scythe",RED]},
	"uriel": {"lantern_ray": ["piercing_arrow", Color("#fff2a6")], "lantern_disruption": ["gravity", Color("#ffd96b")], "lantern_ward": ["grace", ICE]},
	"michael": {"ivory_slash": ["scythe", Color("#fff4dd")], "white_fire": ["ember", Color("#fff4dd")], "heavenly_guard": ["ward", Color("#fff4dd")]},
	"asmodeus": {"attack": ["impact", PALE], "black_ice": ["ice", ICE], "ice_guard": ["ice_ward", ICE],
		"black_ice_lance": ["ice_lance", ICE], "ice_aegis": ["ice_ward", ICE],
		"hellfire_ember": ["ember", RED], "dread_grasp": ["dread", Color("#c785ef")]},
	"haniel": {"attack": ["arrow", ICE], "divine_arrow": ["arrow", ICE], "heal": ["heal", GREEN],
		"focused_arrow": ["piercing_arrow", PALE], "angelic_ward": ["ward", ICE], "mercy_light": ["mercy", GREEN]},
	"alric": {"hammer": ["hammer", PALE], "hammer_guard": ["brace", PALE],
		"heavy_swing": ["heavy", Color("#efb874")], "brace_breaker": ["expose", PALE]},
	"joren": {"knife": ["knife", PALE], "sling_attack": ["sling", PALE], "sling_quick_shot": ["quick_sling", PALE],
		"pocket_sand": ["grit", Color("#dcb980")], "ricochet": ["ricochet", PALE],
		"precision_stone": ["quick_sling", Color("#f5c58c")]},
	"azazel": {"attack": ["impact", RED], "crimson_flame": ["crimson", RED], "crimson_seal": ["crimson", Color("#ff8a70")],
		"open_the_line": ["feint", RED], "scapegoats_cover": ["smoke", Color("#cfa5ed")]},
	"azrael": {"attack": ["scythe", PURPLE], "measured_cut": ["scythe", PURPLE],
		"gravity_well": ["gravity", PURPLE], "judgment_arc": ["judgment", PURPLE],
		"merciful_restraint": ["restraint", PALE], "grace_for_the_wounded": ["grace", ICE],
		"angelic_mend": ["grace", Color("#b4e3ff")]}
}


static func cue(actor: String, move_id: String, kind: String, move: Dictionary) -> Array:
	var alternate: Array = []
	if move_id == "secret_guard":
		return ["brace", PALE] if actor in ["alric", "joren"] else ["ward", ICE]
	match move_id:
		"obsidian_cataclysm": alternate = ["ice_lance", Color("#acbaff")]
		"hellfire_crown": alternate = ["ember", Color("#ff8a60")]
		"heavenpiercer": alternate = ["piercing_arrow", Color("#fff39c")]
		"seraphic_volley": alternate = ["arrow", Color("#d9c2ff")]
	if not alternate.is_empty():
		return alternate
	var known: Array = STYLES.get(Forms.base_form(actor), {}).get(move_id, [])
	if not known.is_empty():
		return known
	if kind == "guard" or int(move.get("ward_percent", 0)) > 0:
		return ["ward", ICE]
	if kind == "heal":
		return ["heal", GREEN]
	return ["impact", PALE]


static func _texture(actor: String, pose: String) -> Texture2D:
	if actor in ["uriel", "michael"] and pose in ["attack", "idle_base"]:
		var secret_path := "res://assets/sprites/secret/%s_%s.png" % [actor, "idle" if pose == "idle_base" else pose]
		if ResourceLoader.exists(secret_path, "Texture2D"):
			return load(secret_path) as Texture2D
	var path := ROOT + Forms.base_form(actor) + "_" + pose + ".png"
	# Imported textures also resolve in exported games where original PNGs
	# need not be present. Keep the optional-art fallback for loose packs.
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return OptionalArt.texture(path)


static func start_idle(frame: Control, actor: String) -> void:
	if frame == null or not FIGHTERS.has(Forms.base_form(actor)):
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or sprite.texture == null:
		return
	var base := _texture(actor, "idle_base")
	if base == null:
		base = sprite.texture
	SpriteFacing.pose(sprite, base)
	start_guard_motion(frame, actor)
	var alternate := _texture(actor, "idle_alt")
	if alternate == null:
		alternate = _motion_frame(actor, ["idle_02"])
	_start_idle(sprite, base, alternate, FIGHTERS.find(Forms.base_form(actor)))


static func start_guard_motion(frame: Control, actor: String) -> void:
	if frame == null or not FIGHTERS.has(Forms.base_form(actor)) or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or sprite.texture == null:
		return
	sprite.set_meta(&"party_idle_phase", FIGHTERS.find(Forms.base_form(actor)))
	_put_motion(sprite, &"party_travel", Vector2.ZERO)


static func _start_idle(sprite: TextureRect, base: Texture2D, alternate: Texture2D, phase: int) -> void:
	_stop_idle(sprite)
	if alternate == null or not sprite.is_inside_tree() or not sprite.is_visible_in_tree() or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	sprite.set_meta(IDLE_BASE_META, base)
	var cycle := sprite.create_tween().set_loops()
	sprite.set_meta(IDLE_LOOP_META, cycle)
	# Different holds keep the party breathing out of sync. No tween ever
	# touches the combat panel, sprite geometry, or the input region.
	cycle.tween_interval(IDLE_HOLD[phase])
	cycle.tween_callback(func(): SpriteFacing.pose(sprite, alternate))
	cycle.tween_interval(0.76 + 0.08 * (phase % 3))
	var third := _motion_frame(str(sprite.name).trim_prefix("BattlerSprite_"), ["idle_02"])
	if third != null and third != alternate:
		cycle.tween_callback(func(): SpriteFacing.pose(sprite, third))
		cycle.tween_interval(0.34 + 0.04 * (phase % 3))
	cycle.tween_callback(func(): SpriteFacing.pose(sprite, base))


static func _stop_idle(sprite: TextureRect) -> void:
	if not sprite.has_meta(IDLE_LOOP_META):
		return
	var loop := sprite.get_meta(IDLE_LOOP_META) as Tween
	if loop != null:
		loop.kill()
	var base := sprite.get_meta(IDLE_BASE_META) as Texture2D
	SpriteFacing.pose(sprite, base)
	sprite.remove_meta(IDLE_LOOP_META)
	sprite.remove_meta(IDLE_BASE_META)


static func _motion_frame(actor: String, poses: Array) -> Texture2D:
	var id := Forms.base_form(actor)
	for pose in poses:
		var loaded := Profile.texture(Profile.POSES + id + "_" + str(pose) + ".png")
		if loaded != null:
			return loaded
	return null


static func show_pose(frame: Control, actor: String, move_id: String, kind: String, move: Dictionary, launch := -1.0, contact := -1.0) -> float:
	if frame == null or not FIGHTERS.has(Forms.base_form(actor)):
		return 0.0
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return 0.0
	var original := Forms.base_form(actor)
	var profile := Profile.get_move(original, move_id)
	var role := str(profile[2]) if not profile.is_empty() else ("guard" if kind == "guard" else "attack")
	var windup_delay := maxf(0.06, launch if launch >= 0.0 else (float(profile[1]) if not profile.is_empty() else WINDUP_SECONDS))
	var warding := kind == "guard" or int(move.get("ward_percent", 0)) > 0
	var special := "hellfire_" if original == "asmodeus" and role == "fire" else ("healing_" if original == "haniel" and kind == "heal" else "")
	var strike: Texture2D
	var prepare: Texture2D
	if not special.is_empty():
		strike = _texture(actor, special + "attack")
		prepare = _texture(actor, special + "windup")
	if strike == null:
		var keys := [role, "guard"] if warding else [role]
		if role in ["attack", "bow", "hammer", "sling", "scythe", "cleaver_sweep", "ice", "cast"]:
			keys.append_array(["release", "attack"])
		elif role == "breaker":
			keys.append_array(["hammer", "release", "attack"])
		elif role in ["restraint", "gravity", "heal"]:
			keys.append("guard")
		strike = _motion_frame(actor, keys)
	if strike == null:
		# Never borrow a drawn sling for a knife, or a frozen gauntlet for a fist.
		var plain := (original == "joren" and role == "knife") or (original in ["asmodeus", "azazel"] and role in ["melee", "feint", "cast"])
		if not plain:
			strike = _texture(actor, "guard" if warding or role in ["gravity", "sand", "heal"] else "attack")
	if strike == null:
		return windup_delay
	if prepare == null:
		prepare = _motion_frame(actor, [role + "_ready", "ready", "windup"])
	if prepare == null and not warding:
		prepare = _texture(actor, "windup")
	var follow := _motion_frame(actor, [role + "_follow", "recover", "recovery"])
	if sprite.has_meta(POSE_TWEEN):
		var old := sprite.get_meta(POSE_TWEEN) as Tween
		if old != null:
			old.kill()
	var base: Texture2D = sprite.get_meta(&"love_pose_base", sprite.get_meta(IDLE_BASE_META, sprite.texture))
	var resume_idle := sprite.has_meta(IDLE_LOOP_META) or not warding
	_stop_idle(sprite)
	sprite.set_meta(&"love_pose_base", base)
	var timing := sprite.create_tween()
	sprite.set_meta(POSE_TWEEN, timing)
	SpriteFacing.pose(sprite, prepare if prepare != null else base)
	var close_action := role in ["melee", "hammer", "breaker", "knife", "scythe", "cleaver_sweep", "restraint", "feint"]
	var release_at := maxf(windup_delay, contact - 0.055) if contact >= 0.0 and close_action else windup_delay
	var drive := _motion_frame(actor, [role + "_drive", "drive"] if role in ["hammer", "breaker", "scythe", "cleaver_sweep"] else [role + "_drive"])
	if drive != null and close_action:
		timing.tween_interval(release_at * 0.66)
		timing.tween_callback(func(): SpriteFacing.pose(sprite, drive))
		timing.tween_interval(release_at * 0.34)
	else:
		timing.tween_interval(release_at)
	timing.tween_callback(func(): SpriteFacing.pose(sprite, strike))
	timing.tween_interval(0.145 if warding else 0.13)
	timing.tween_callback(func(): SpriteFacing.pose(sprite, follow if follow != null else base))
	timing.tween_interval(float(profile[4]) if not profile.is_empty() else RECOVERY_SECONDS)
	timing.tween_callback(func():
		sprite.remove_meta(POSE_TWEEN)
		sprite.remove_meta(&"love_pose_base")
		SpriteFacing.pose(sprite, base)
		if not resume_idle:
			return
		var idle := _texture(actor, "idle_alt")
		_start_idle(sprite, base, idle if idle != null else _motion_frame(actor, ["idle_02"]), FIGHTERS.find(original)))
	return windup_delay


static func _painted_beat(frame: Control, family: String, beat: String, when: float, duration: float, emphasis: float, facing: float, origin := Vector2(0.5, 0.46)) -> void:
	if not is_instance_valid(frame) or family.is_empty() or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var layer := frame.get_node_or_null("BattlerEffects")
	var texture := Profile.texture(Profile.EFFECTS + family + "/" + beat + ".png")
	if layer == null or texture == null:
		return
	var effect := TextureRect.new()
	effect.name = "LovePainted_" + beat
	effect.texture = texture
	effect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	effect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.flip_h = facing < 0.0
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	effect.z_index = 3
	var span := minf(clampf(frame.size.y, 78.0, 160.0) * emphasis, frame.get_viewport_rect().size.x * 0.43)
	effect.size = Vector2(span, span)
	effect.position = frame.size * origin - effect.size * 0.5
	effect.modulate.a = 0.0
	effect.pivot_offset = effect.size * 0.5
	effect.scale = Vector2.ONE * (0.70 if beat == "charge" else 0.85)
	layer.add_child(effect)
	var timeline := effect.create_tween()
	if when > 0.0:
		timeline.tween_interval(when)
	timeline.tween_property(effect, "modulate:a", 0.72 if beat == "charge" else 0.90, minf(duration * 0.32, 0.06))
	timeline.parallel().tween_property(effect, "scale", Vector2.ONE, duration * 0.37).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	timeline.tween_property(effect, "modulate:a", 0.0, duration * 0.63).set_ease(Tween.EASE_IN)
	timeline.tween_callback(effect.queue_free)


# Party travel/recoil moves pixels only; the normal click regions stay fixed.
const CLOSE_RANGE := ["impact", "hammer", "heavy", "expose", "knife", "scythe", "judgment", "restraint", "claw"]


static func _party_sprite(frame: Control) -> TextureRect:
	if not is_instance_valid(frame):
		return null
	for node in frame.get_children():
		if node is TextureRect and str(node.name).begins_with("BattlerSprite_"):
			return node
	return null


static func _put_motion(sprite: TextureRect, channel: StringName, amount: Vector2) -> void:
	if amount == Vector2.ZERO:
		if sprite.has_meta(channel):
			sprite.remove_meta(channel)
	else:
		sprite.set_meta(channel, amount)
	var attack: Vector2 = sprite.get_meta(&"party_travel", Vector2.ZERO)
	var recoil: Vector2 = sprite.get_meta(&"party_recoil", Vector2.ZERO)
	var offset := attack + recoil
	var material := sprite.material as ShaderMaterial
	if material != null and sprite.has_meta(&"enemy_motion_style"):
		var dir := SpriteFacing.direction(sprite)
		material.set_shader_parameter("travel", offset.x * dir)
		material.set_shader_parameter("compression", maxf(-10.0, offset.y))
		material.set_shader_parameter("hop", minf(0.0, attack.y) * 0.69)
		material.set_shader_parameter("lean", (attack.y * -0.27) + clampf(attack.x * dir / 19.0, -10.0, 12.0))
		return
	var phase := int(sprite.get_meta(&"party_idle_phase", -1))
	if offset == Vector2.ZERO and phase < 0:
		if material != null and material.shader == _offset_shader:
			sprite.material = null
		return
	if _offset_shader == null:
		_offset_shader = Shader.new()
		_offset_shader.code = """
shader_type canvas_item;
uniform vec2 party_pixels;
uniform float stance_phase = 0.0;
uniform float stance_weight = 0.0;
uniform float stance_lift = 0.0;
void vertex() {
	float wave = sin(TIME * 2.8 + stance_phase);
	float step = sin(TIME * 1.45 + stance_phase * 0.7);
	float top = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX += round(party_pixels + vec2(stance_weight * (wave * 0.20 + step * top), -stance_lift * (0.5 + wave * 0.5) * top));
}
"""
	if material == null or material.shader != _offset_shader:
		material = ShaderMaterial.new()
		material.shader = _offset_shader
		sprite.material = material
		material.set_shader_parameter("stance_phase", float(phase + 1) * 1.81)
		material.set_shader_parameter("stance_weight", [6.0, 3.3, 5.8, 6.1, 4.5, 3.2, 3.6, 4.5, 5.3, 3.8][clampi(phase,0,9)] if phase >= 0 else 0.0)
		material.set_shader_parameter("stance_lift", [4.2, 6.5, 3.4, 4.4, 5.0, 6.2, 5.2, 4.1, 4.3, 6.0][clampi(phase,0,9)] if phase >= 0 else 0.0)
	material.set_shader_parameter("party_pixels", offset)


static func _approach(from: Control, to: Control, maximum: float, ratio: float) -> Vector2:
	if not is_instance_valid(to) or from == to:
		return Vector2.ZERO
	var local_target := from.get_global_transform().affine_inverse() * _center(to)
	var delta := local_target - from.size * Vector2(0.5, 0.46)
	return (delta * ratio).limit_length(maximum)


static func _party_advance(sprite: TextureRect, prep: Vector2, contact: Vector2, hit: float,
		wait: float = 0.0, settle: float = 0.16, counter: bool = false) -> void:
	if sprite == null or sprite.texture == null or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var motion := sprite.create_tween()
	if counter:
		if sprite.has_meta(&"enemy_motion_tween"):
			(sprite.get_meta(&"enemy_motion_tween") as Tween).kill()
		sprite.set_meta(&"enemy_motion_tween", motion)
	if wait > 0.0:
		motion.tween_interval(wait)
	# Another counter can begin before the previous one finishes. Start
	# from the live offset at dispatch, rather than teleporting to zero.
	var last_travel := [Vector2.ZERO]
	motion.tween_callback(func(): last_travel[0] = sprite.get_meta(&"party_travel", Vector2.ZERO))
	motion.tween_method(func(t: float): _put_motion(sprite, &"party_travel", (last_travel[0] as Vector2).lerp(prep, t)),
		0.0, 1.0, hit * 0.48).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var pose := func(value: Vector2): _put_motion(sprite, &"party_travel", value)
	motion.tween_method(pose, prep, contact, hit * 0.52).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	motion.tween_interval(0.032)
	if counter:
		# Land/brake before returning, rather than reversing on the first hit frame.
		var landing := contact * Vector2(0.34, 0.07) + Vector2(0.0, 6.0)
		motion.tween_method(pose, contact, landing, settle * 0.41).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		motion.tween_method(pose, landing, Vector2.ZERO, settle * 0.59).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	else:
		motion.tween_method(pose, contact, Vector2.ZERO, settle).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	if counter:
		motion.tween_callback(func(): sprite.remove_meta(&"enemy_motion_tween"))


static func _echo_strike(frame: Control, sprite: TextureRect, contact: Vector2, hit: float, tint: Color) -> void:
	if sprite.texture == null or contact.length() < 23.0 or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var layer := frame.get_node_or_null("BattlerEffects") as Control
	if layer == null:
		return
	# Copy the attack pose only, not the sprite shader, frame, or hitbox.
	# Two briefly staggered silhouettes make dashes readable at 30 fps.
	for i in range(2):
		var ghost := TextureRect.new()
		ghost.name = "AttackAfterimage"
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ghost.stretch_mode = sprite.stretch_mode
		ghost.texture_filter = sprite.texture_filter
		ghost.flip_h = sprite.flip_h
		ghost.visible = false
		ghost.modulate = Color(tint, 0.18 if i == 0 else 0.31)
		layer.add_child(ghost)
		ghost.position = layer.get_global_transform().affine_inverse() * sprite.global_position + contact * (0.22 + float(i) * 0.36)
		ghost.size = sprite.size
		var tween := ghost.create_tween()
		tween.tween_interval(maxf(0.035, hit - 0.071 + float(i) * 0.034))
		tween.tween_callback(func():
			ghost.texture = sprite.texture
			ghost.flip_h = sprite.flip_h
			ghost.show())
		tween.tween_property(ghost, "modulate:a", 0.0, 0.105)
		tween.tween_callback(ghost.queue_free)


static func _party_attack_motion(frame: Control, target: Control, style: String, actor: String, hit: float, tint: Color) -> void:
	var sprite := _party_sprite(frame)
	if sprite == null:
		return
	var dir := SpriteFacing.direction(sprite)
	var prep := Vector2(-dir * 6.0, 1.0)
	var contact := Vector2(-dir * 9.0, 0.0)
	var settle := 0.15
	if CLOSE_RANGE.has(style):
		# On wide stages a fixed 150 px lunge left the hammer swinging in
		# empty space. End at the target's near edge, regardless of screen width.
		if is_instance_valid(target) and target != frame:
			var local_target := frame.get_global_transform().affine_inverse() * _center(target)
			var gap := local_target - frame.size * Vector2(0.5, 0.46)
			var reach := clampf(frame.size.x * 0.51, 27.0, 79.0)
			contact = gap - gap.normalized() * minf(reach, gap.length() * 0.50)
			contact.y *= 0.79
		contact.y += -11.0 if actor in ["asmodeus", "azrael"] else (-6.0 if actor == "joren" else 2.0)
		prep = Vector2(-dir * (10.0 if actor == "alric" else 6.0), 5.0)
		settle = 0.21 if actor == "alric" else 0.15
		if style in ["judgment", "scythe", "knife", "heavy", "duel_dash"]:
			_echo_strike(frame, sprite, contact, hit, tint)
	elif style in ["arrow", "piercing_arrow"]:
		prep = Vector2(-dir * (9.0 if style == "piercing_arrow" else 6.0), 2.0)
		contact = Vector2(-dir * (14.0 if style == "piercing_arrow" else 10.0), -3.0)
	elif style in ["sling", "quick_sling", "ricochet"]:
		prep = Vector2(-dir * 9.0, -4.0)
		contact = Vector2(dir * (13.0 if style == "quick_sling" else 9.0), 4.0)
	elif style in ["ember", "crimson"]:
		prep = Vector2(-dir * 8.0, 6.0)
		contact = Vector2(dir * 13.0, -5.0)
	elif style in ["ice", "ice_lance", "gravity", "dread"]:
		prep.y = 4.0
		contact = Vector2(dir * 13.0, -7.0 if actor == "azrael" else 1.0)
	elif style == "feint":
		prep = Vector2(-dir * 12.0, -2.0)
		contact = Vector2(dir * 18.0, 6.0) + _approach(frame, target, 25.0, 0.21)
		settle = 0.19
	elif style == "grit":
		prep = Vector2(dir * 10.0, 6.0)
		contact = Vector2(-dir * 18.0, -7.0)
	elif style in ["heal", "mercy", "grace", "ward", "ice_ward", "brace", "smoke"]:
		prep = Vector2(0.0, 4.0)
		contact = Vector2(0.0, -7.0)
	_party_advance(sprite, prep, contact, maxf(hit, 0.09), 0.0, settle)


static func _party_start_recoil(sprite: TextureRect, weight: float) -> void:
	if sprite.has_meta(&"party_recoil_tween"):
		(sprite.get_meta(&"party_recoil_tween") as Tween).kill()
	var motion := sprite.create_tween()
	sprite.set_meta(&"party_recoil_tween", motion)
	var actor := str(sprite.name).trim_prefix("BattlerSprite_")
	var hit_frame := _motion_frame(actor, ["hit"])
	if hit_frame != null and not sprite.has_meta(POSE_TWEEN) and sprite.has_meta(IDLE_BASE_META):
		var base: Texture2D = sprite.get_meta(IDLE_BASE_META)
		_stop_idle(sprite)
		sprite.set_meta(&"love_pose_base", base)
		SpriteFacing.pose(sprite, hit_frame)
		var reaction := sprite.create_tween()
		sprite.set_meta(POSE_TWEEN, reaction)
		reaction.tween_interval(0.115)
		reaction.tween_callback(func():
			if sprite.has_meta(POSE_TWEEN) and sprite.get_meta(POSE_TWEEN) == reaction:
				sprite.remove_meta(POSE_TWEEN)
				sprite.remove_meta(&"love_pose_base")
				SpriteFacing.pose(sprite, base)
				var idle := _texture(actor, "idle_alt")
				_start_idle(sprite, base, idle if idle != null else _motion_frame(actor, ["idle_02"]), FIGHTERS.find(Forms.base_form(actor))))
	var away := -SpriteFacing.direction(sprite)
	var recoil := Vector2(away * 17.0 * weight, -5.0 * weight)
	var pose := func(value: Vector2): _put_motion(sprite, &"party_recoil", value)
	var current: Vector2 = sprite.get_meta(&"party_recoil", Vector2.ZERO)
	motion.tween_method(pose, current, recoil, 0.042).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	motion.tween_method(pose, recoil, Vector2.ZERO, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	motion.tween_callback(func(): sprite.remove_meta(&"party_recoil_tween"))


static func _party_hit_recoil(target: Control, after: float, weight: float = 1.0) -> void:
	var sprite := _party_sprite(target)
	if sprite == null or sprite.texture == null or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var delay := sprite.create_tween()
	if after > 0.0:
		delay.tween_interval(after)
	delay.tween_callback(_party_start_recoil.bind(sprite, weight))


static func _approach_edge(frame: Control, target: Control, reach: float) -> Vector2:
	if not is_instance_valid(target) or frame == target:
		return Vector2.ZERO
	var space := frame.get_global_transform().affine_inverse()
	var gap := space * _center(target) - frame.size * Vector2(0.5, 0.46)
	return gap - gap.normalized() * minf(reach, gap.length() * 0.5)


static func party_enemy_reply(frame: Control, target: Control, id: String, delay: float) -> void:
	var sprite := _party_sprite(frame)
	if sprite != null and sprite.has_meta(&"enemy_motion_style"):
		var style := str(sprite.get_meta(&"enemy_motion_style"))
		var dir := SpriteFacing.direction(sprite)
		var near_edge := _approach_edge(frame, target, clampf(frame.size.x * 0.52, 31.0, 91.0))
		var prep := Vector2(-dir * 12.0, 7.0)
		var contact := near_edge * 0.93
		var settle := 0.19
		match style:
			"wyvern":
				prep = Vector2(-dir * 22.0, -28.0)
				contact = near_edge + Vector2(0.0, 10.0)
				settle = 0.24
			"pounce":
				prep = Vector2(-dir * 14.0, 15.0)
				contact = near_edge + Vector2(0.0, -23.0)
			"charge":
				prep = Vector2(-dir * 10.0, 13.0)
				contact = near_edge + Vector2(0.0, -4.0)
				settle = 0.24
			"ranged":
				prep = Vector2(-dir * 6.0, 5.0)
				contact = Vector2(dir * 17.0, -9.0)
		EnemyMotion.counter_frames(sprite, delay, COUNTER_HIT)
		if id == "forest_outlaw_hunter":
			_travel(frame, target, "quick_sling", Color("#dfbea0"), delay + COUNTER_HIT - MoveTrail.duration("quick_sling"), Vector2(0.31, 0.43))
		_party_advance(sprite, prep, contact, COUNTER_HIT, delay, settle, true)
	enemy_impact(target, id, delay, COUNTER_HIT)
	_party_hit_recoil(target, delay + COUNTER_HIT, 0.92)


static func _center(frame: Control) -> Vector2:
	return frame.get_global_transform() * (frame.size * Vector2(0.5, 0.46))


static func _travel(from: Control, target: Control, style: String, tint: Color, after: float, origin_ratio: Vector2 = Vector2(-1, -1), family := "", salvos := 1) -> float:
	var flight := MoveTrail.duration(style)
	if from == null or target == null or from == target or flight <= 0.0 or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return 0.0
	var layer := target.get_node_or_null("BattlerEffects") as Control
	if layer == null:
		return 0.0
	var space := layer.get_global_transform().affine_inverse()
	var launch := _center(from)
	if origin_ratio.x >= 0.0:
		launch = from.get_global_transform() * (from.size * origin_ratio)
	var length := space * launch - space * _center(target)
	if length.length() < 22.0:
		return 0.0
	var trail := MoveTrail.new()
	trail.name = "CombatMoveTrail"
	trail.style = style
	trail.tint = tint
	trail.painted = Profile.texture(Profile.EFFECTS + family + "/travel.png") if not family.is_empty() else null
	trail.salvos = salvos
	trail.destination = space * _center(target)
	trail.origin = space * launch - length.normalized() * (11.0 if origin_ratio.x < 0.0 else 0.0)
	trail.visible = false
	trail.z_index = 2
	layer.add_child(trail)
	var time := trail.create_tween()
	if after > 0.0:
		time.tween_interval(after)
	time.tween_callback(trail.show)
	time.tween_property(trail, "progress", 1.0, flight)
	time.tween_callback(trail.queue_free)
	return flight


static func impact_hold(style: String) -> float:
	return HEAVY_HOLD if style in ["ice", "ice_lance", "hammer", "heavy"] else 0.0


static func _impact(target: Control, style: String, tint: Color, after: float, secondary: bool = false, node_name: String = "", presentation_scale: float = 1.0, detail: String = "", facing: float = 1.0) -> void:
	if target == null:
		return
	var layer := target.get_node_or_null("BattlerEffects")
	if layer == null:
		return
	var fx := MoveGlyph.new()
	fx.name = node_name if not node_name.is_empty() else ("CombatMoveSpill" if secondary else "CombatMoveGlyph")
	fx.configure(style, tint)
	fx.detail = detail
	fx.facing = facing
	fx.position = target.size * Vector2(0.5, 0.46)
	fx.z_index = 2
	var lift := 1.27 if target.size.y >= 103.0 and not secondary and not fx.reduced else 1.0
	var extent := (0.78 if secondary else 1.0) * presentation_scale * lift * clampf(target.size.y / 144.0, 0.64, 1.16)
	fx.scale = Vector2.ONE * extent * (1.0 if fx.reduced else 0.86)
	fx.modulate.a = 0.0 if after > 0.0 else 0.94
	layer.add_child(fx)
	# The same presentation delay drives sound and the visible strike. The
	# audio player is a child of the battlefield, not a persistent global queue.
	var pitch := 0.92 if style in ["heavy", "gravity", "judgment"] else (1.13 if style in ["ice_lance", "quick_sling", "piercing_arrow"] else 1.0)
	if after <= 0.0:
		CombatAudio.play(layer, style, secondary, pitch)
	else:
		var sound := fx.create_tween()
		sound.tween_interval(after)
		sound.tween_callback(CombatAudio.play.bind(layer, style, secondary, pitch))
	var hold := impact_hold(style) if not secondary else 0.0
	fx.set_meta(&"impact_hold", hold)
	var time := fx.create_tween()
	if after > 0.0:
		time.tween_interval(after)
	time.tween_callback(func(): fx.modulate.a = 0.94)
	if hold > 0.0:
		# Freeze a readable impact pose, not the scene, inputs, or game clock.
		time.tween_callback(func():
			fx.scale = Vector2.ONE * extent * 0.91
			fx.motion = 0.28)
		time.tween_interval(hold)
	time.set_parallel(true)
	var tail := 0.39 if not secondary else 0.31
	if fx.reduced:
		time.chain().tween_property(fx, "modulate:a", 0.0, 0.24).set_ease(Tween.EASE_IN)
	else:
		time.chain().tween_property(fx, "scale", Vector2.ONE * extent, 0.19).set_ease(Tween.EASE_OUT)
		time.parallel().tween_property(fx, "motion", 1.0, tail).set_trans(Tween.TRANS_LINEAR)
		time.parallel().tween_property(fx, "modulate:a", 0.0, tail).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	time.chain().tween_callback(fx.queue_free)


static func _launch_origin(style: String, facing: float) -> Vector2:
	var reach := 0.21 if style in ["arrow", "piercing_arrow", "sling", "quick_sling", "ricochet"] else 0.11
	return Vector2(0.5 + reach * facing, 0.46)


static func _facing(from: Control, to: Control) -> float:
	if not is_instance_valid(from) or not is_instance_valid(to) or from == to:
		var sprite := _party_sprite(from)
		return SpriteFacing.direction(sprite)
	return -1.0 if _center(to).x < _center(from).x else 1.0


static func _windup(frame: Control, style: String, tint: Color, launch: float, facing: float, lead: float = 0.0, origin_ratio: Vector2 = Vector2(0.5, 0.46)) -> void:
	if not is_instance_valid(frame) or launch - lead < 0.06 or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var layer := frame.get_node_or_null("BattlerEffects")
	if layer == null:
		return
	var fx := MoveGlyph.new()
	fx.name = "CombatMoveWindup"
	fx.configure(style, tint)
	fx.windup = true
	fx.facing = facing
	fx.position = frame.size * origin_ratio + Vector2(10.0 * facing, -5.0)
	fx.scale = Vector2.ONE * clampf(frame.size.y / 144.0, 0.62, 1.0)
	fx.z_index = 2
	fx.visible = false
	layer.add_child(fx)
	var tween := fx.create_tween()
	if lead > 0.0:
		tween.tween_interval(lead)
	tween.tween_callback(fx.show)
	tween.tween_property(fx, "motion", 1.0, launch - lead).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(fx, "modulate:a", 0.0, 0.052)
	tween.tween_callback(fx.queue_free)


static func play(actor_frame: Control, recipient_frame: Control, actor: String, move_id: String, kind: String, move: Dictionary, spill: Control = null) -> Vector2:
	var profile := Profile.get_move(Forms.base_form(actor), move_id)
	var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	var delay := (0.06 if reduced else (float(profile[1]) if not profile.is_empty() else 0.105))
	var family := str(profile[0]) if not profile.is_empty() else ""
	var emphasis := float(profile[3]) if not profile.is_empty() else 1.0
	var target := recipient_frame if recipient_frame != null else actor_frame
	var art := cue(actor, move_id, kind, move)
	var style := str(art[0])
	var tint: Color = art[1]
	var direction := _facing(actor_frame, target)
	# A readable anticipation even on fighters without a compatible pose sheet.
	delay = maxf(delay, 0.08) if not reduced else delay
	var launch := _launch_origin(style, direction)
	_windup(actor_frame, style, tint, delay, direction, 0.0, launch)
	var hit_time := delay + _travel(actor_frame, target, style, tint, delay, launch, family, 3 if move_id == "seraphic_volley" else 1)
	if CLOSE_RANGE.has(style):
		hit_time = maxf(0.245 if style in ["hammer", "heavy", "judgment"] else 0.21, hit_time)
	elif style in ["ice", "gravity", "dread"]:
		hit_time = maxf(0.15, hit_time)
	_party_attack_motion(actor_frame, target, style, actor, hit_time, tint)
	show_pose(actor_frame, actor, move_id, kind, move, delay, hit_time)
	_painted_beat(actor_frame, family, "charge", 0.0, delay + 0.04, emphasis * 0.80, direction, launch)
	_painted_beat(target, family, "impact", hit_time, 0.30, emphasis * 1.26, direction)
	_impact(target, style, tint, hit_time, false, "", emphasis, move_id, direction)
	if kind == "damage":
		_party_hit_recoil(target, hit_time, 1.25 if CLOSE_RANGE.has(style) else 0.82)
	if spill != null and target != null and spill != target:
		var spill_delay := hit_time + 0.065
		if style == "ricochet":
			spill_delay += _travel(target, spill, style, tint, spill_delay, Vector2(-1, -1), family)
		_painted_beat(spill, family, "impact", spill_delay, 0.23, emphasis * 0.86, _facing(target, spill))
		_impact(spill, style, tint, spill_delay, true, "", 1.0, move_id, _facing(target, spill))
		_party_hit_recoil(spill, spill_delay, 0.64)
		return Vector2(hit_time, spill_delay)
	return Vector2(hit_time, hit_time)


# Older story encounters and wildlife use persistent TextureRects instead of
# party frames. Effects get detached anchors, so they never change that layout.
static func legacy_anchor(stage: Control, sprite: TextureRect) -> Control:
	if not is_instance_valid(sprite) or not is_instance_valid(stage):
		return null
	var anchor := Control.new()
	anchor.name = "LegacyTechniqueAnchor"
	anchor.add_to_group(&"legacy_technique_fx")
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(anchor)
	anchor.set_as_top_level(true)
	anchor.global_position = sprite.global_position
	anchor.size = sprite.size
	var layer := Control.new()
	layer.name = "BattlerEffects"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(layer)
	var cleanup := anchor.create_tween()
	cleanup.tween_interval(0.95)
	cleanup.tween_callback(anchor.queue_free)
	return anchor


static func legacy_action(stage: Control, actor: TextureRect, target: TextureRect, id: String, move_id: String, kind: String, start: float = 0.0) -> float:
	var from := legacy_anchor(stage, actor)
	var to := legacy_anchor(stage, target) if target != actor else from
	var art := cue(id, move_id, kind, {})
	var dir := _facing(from, to)
	var launch := _launch_origin(art[0], dir)
	_windup(from, art[0], art[1], start + 0.105, dir, start, launch)
	var contact := start + 0.12 + _travel(from, to, art[0], art[1], start + 0.105, launch)
	_impact(to, art[0], art[1], contact, false, "LegacyMoveImpact", 1.0, move_id, dir)
	return contact


static func enemy_impact(target: Control, id: String, windup: float, contact: float = 0.15) -> void:
	var art: Array
	match id:
		"cliffside_wyvern": art = ["charge", Color("#ffcd96")]
		"azrael_trial", "azrael_boss": art = ["gravity", Color("#c7a4fb")]
		"gray_wolf", "forest_lynx", "grizzly_bear": art = ["claw", Color("#f8ae91")]
		"wild_boar", "bandit_shield": art = ["charge", Color("#e9b184")]
		"bandit_heavy", "bandit_club": art = ["heavy", Color("#e9b184")]
		"bandit_thug", "bandit_dagger", "bandit_veteran", "forest_outlaw_hunter": art = ["knife", Color("#f8ae91")]
		_: art = ["impact", Color("#f8ae91")]
	_impact(target, art[0], art[1], windup + contact, true, "EnemyMoveImpact", 1.0, "", -1.0)


static func first_duel_effect(actor_frame: Control, target: Control, style: String, tint: Color, start: float, compact: bool, origin_ratio: Vector2 = Vector2(-1, -1), emphasis := 1.0) -> float:
	var direction := _facing(actor_frame, target)
	var origin := origin_ratio if origin_ratio.x >= 0.0 else _launch_origin(style, direction)
	_windup(actor_frame, style, tint, start, direction, maxf(0.0, start - 0.105), origin)
	var hit_time := start + _travel(actor_frame, target, style, tint, start, origin_ratio)
	_impact(target, style, tint, hit_time, false, "IntroDuelImpact", (0.78 if compact else 1.12) * emphasis, "", direction)
	return hit_time
