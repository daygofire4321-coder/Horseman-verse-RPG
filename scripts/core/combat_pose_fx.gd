extends RefCounted
## Draws short, non-interactive battle feedback. All inputs come from the
## already-accepted turn; this helper does not advance combat or write saves.
const ROOT := "res://assets/love_beyond/pixel_battles/actions/"
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const MoveTrail := preload("res://scripts/core/combat_move_trail.gd")
const OptionalArt = preload("res://scripts/core/optional_art_loader.gd")
const PALE := Color("#fff2bb")
const ICE := Color("#9ad8ff")
const PURPLE := Color("#bb9cff")
const RED := Color("#ff624e")
const GREEN := Color("#8bffce")

const FIGHTERS := ["asmodeus", "haniel", "alric", "joren", "azazel", "azrael"]
const IDLE_HOLD := [0.82, 1.10, 1.32, 0.91, 1.19, 1.36]
const WINDUP_SECONDS := 0.105
const STRIKE_SECONDS := 0.15
const RECOVERY_SECONDS := 0.13
const HEAVY_HOLD := 0.068
const IDLE_LOOP_META := &"party_idle_loop"
const IDLE_BASE_META := &"party_idle_base"
static var _offset_shader: Shader


class MoveGlyph:
	extends Node2D
	var glyph: String
	var tint: Color
	var core: Color
	var dark: Color
	var motion := 0.0:
		set(value):
			motion = value
			queue_redraw()

	func swipe(radius: float, from_angle: float, sweep: float, thickness: float) -> void:
		var edge := clampf(motion * 3.2, 0.1, 1.0)
		var tip := from_angle + sweep * edge
		var tail := from_angle + sweep * maxf(0.0, edge - 0.72)
		draw_arc(Vector2(0, -5), radius, tail, tip, 14, dark, thickness + 5.0)
		draw_arc(Vector2(0, -5), radius, tail, tip, 14, tint, thickness)
		draw_arc(Vector2(0, -5), radius - 1.0, lerpf(tail, tip, 0.45), tip, 9, core, 2.0)

	func sparks(spread: float, count: int, up: float = 0.0) -> void:
		for i in range(count):
			var angle := float(i) * TAU / float(count) + 0.35
			var point := (Vector2.from_angle(angle) * spread * sqrt(motion) + Vector2(0, -8.0 - up * motion)).round()
			var width := 2.0 + float(i % 3)
			draw_rect(Rect2(point, Vector2(width + 2.0, width + 2.0)), dark)
			draw_rect(Rect2(point, Vector2(width, width)), core if i % 3 == 0 else tint)

	func configure(style: String, color: Color) -> void:
		glyph = style
		tint = color
		core = Color.WHITE.lerp(color, 0.25)
		dark = color.darkened(0.7)

	func _draw() -> void:
		match glyph:
			"ice", "ice_lance":
				for i in range(5):
					var tip := Vector2(-32 + i * 9, 6 - (12.0 + (i % 3) * 7.0) * minf(1.0, motion * 3.6))
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(11, 17), tip + Vector2(-1, 21), tip + Vector2(-6, 12)]), dark)
					draw_line(tip, tip + Vector2(11, 17), tint, 2.0, false)
					draw_rect(Rect2(tip + Vector2(6, 12), Vector2(3, 3)), core)
				if glyph == "ice_lance":
					sparks(48.0, 9)
			"ember", "crimson":
				for i in range(7):
					var spark := Vector2(-33 + i * 9, 5 - (i * 7) % 26 - motion * 16.0)
					draw_rect(Rect2(spark, Vector2(4, 5)), tint)
					if i % 2 == 0:
						draw_rect(Rect2(spark + Vector2(0, 5), Vector2(3, 4)), dark)
				draw_rect(Rect2(Vector2(-10, -6), Vector2(7, 5)), core)
				if glyph == "crimson":
					draw_arc(Vector2(0, 7), 18.0 + motion * 11.0, motion, TAU + motion, 8, tint, 2.0)
				else:
					sparks(30.0, 8, 19.0)
			"arrow", "piercing_arrow", "sling", "quick_sling", "ricochet":
				sparks(38.0 if glyph == "piercing_arrow" else 27.0, 9 if glyph == "piercing_arrow" else 5)
				if glyph in ["arrow", "piercing_arrow"]:
					draw_line(Vector2(-10, 2) * (1.0 + motion), Vector2(9, -16) * (1.0 + motion), core, 3.0)
				else:
					draw_arc(Vector2(0, -7), 6.0 + motion * 23.0, 0.0, TAU, 10, tint, 2.0)
			"ward", "ice_ward":
				var points := PackedVector2Array([Vector2(0, -29), Vector2(23, -21), Vector2(19, 1), Vector2(0, 15), Vector2(-19, 1), Vector2(-23, -21), Vector2(0, -29)])
				for i in range(points.size()):
					points[i] *= 0.78 + 0.25 * minf(1.0, motion * 4.0)
				draw_polyline(points, dark, 8.0, false)
				draw_polyline(points, tint, 4.0, false)
				draw_rect(Rect2(Vector2(-2, -16), Vector2(4, 12)), core)
				if glyph == "ice_ward":
					for s in [-1.0, 1.0]:
						draw_colored_polygon(PackedVector2Array([Vector2(6.0 * s, 10), Vector2(24.0 * s, 9), Vector2(16.0 * s, -18)]), tint)
				sparks(24.0, 5, 9.0)
			"brace", "expose", "feint":
				for side in [-1.0, 1.0]:
					var separation: float = side * (11.0 * motion if glyph != "brace" else -4.0 * motion)
					var points := PackedVector2Array([Vector2(side * 20.0 + separation, -20), Vector2(side * 9.0 + separation, -4), Vector2(side * 20.0 + separation, 12)])
					draw_polyline(points, dark, 7.0, false)
					draw_polyline(points, tint, 3.0, false)
			"heal", "mercy", "grace":
				for base in [Vector2(-17, 2), Vector2(0, -14), Vector2(17, 1)]:
					var off: Vector2 = base - Vector2(0, motion * 20.0)
					draw_rect(Rect2(off + Vector2(-5, -1), Vector2(11, 3)), tint)
					draw_rect(Rect2(off + Vector2(-1, -5), Vector2(3, 11)), tint)
					draw_rect(Rect2(off, Vector2(2, 2)), core)
				if glyph == "mercy":
					draw_arc(Vector2(0, 5), 12.0 + motion * 25.0, 0.0, TAU, 16, tint, 2.0)
				elif glyph == "grace":
					sparks(20.0, 6, 24.0)
			"gravity", "dread":
				for i in range(3):
					var r := (10.0 + i * 7.0) * (1.38 - motion * 0.56)
					var points := PackedVector2Array([Vector2(-r, 0), Vector2(0, -r * 0.60), Vector2(r, 0), Vector2(0, r * 0.60), Vector2(-r, 0)])
					draw_polyline(points, tint if i % 2 == 0 else dark, 3.0, false)
				draw_line(Vector2(0, -27), Vector2(0, 1), core, 2.0, false)
			"scythe", "judgment", "restraint", "knife":
				var reach := 37.0 if glyph == "judgment" else (22.0 if glyph == "knife" else 31.0)
				swipe(reach, -2.9, 3.3, 10.0 if glyph == "judgment" else 6.0)
				if glyph == "restraint":
					sparks(40.0, 7)
			"claw":
				for i in range(3):
					var tip := Vector2(5 + i * 8, -22 + i * 5)
					var trail := tip + Vector2(-24, 26) * minf(1.0, 3.3 * motion)
					draw_line(tip, trail, dark, 8.0)
					draw_line(tip, trail, tint, 3.0)
			"charge":
				draw_arc(Vector2(0, 6), 12.0 + 29.0 * motion, 0.0, TAU, 12, dark, 4.0)
				sparks(34.0, 10)
			"duel_dash":
				swipe(29.0, -2.6, 3.22, 7.0)
				sparks(32.0, 7)
			"hammer", "heavy":
				swipe(31.0, -2.7, 2.8, 9.0 if glyph == "heavy" else 6.0)
				sparks(42.0 if glyph == "heavy" else 28.0, 9)
			"smoke", "grit":
				for i in range(7):
					var off := Vector2((-21.0 + i * 7.0) * (0.55 + motion), -4.0 - (i * 11) % 20 - motion * 9.0).round()
					draw_rect(Rect2(off, Vector2(12, 9)), dark)
					draw_rect(Rect2(off - Vector2(0, 2), Vector2(6, 3)), tint)
				if glyph == "grit":
					sparks(27.0, 10)
			_:
				var center := Vector2(-1, -8)
				sparks(27.0, 7)
				for off in [Vector2(-23, -16), Vector2(22, -19), Vector2(-28, 7), Vector2(16, 11), Vector2(0, -30)]:
					draw_line(center + off * 0.44, center + off, dark, 6.0, false)
					draw_line(center + off * 0.44, center + off, tint, 3.0, false)
				draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), core)


# Per-move marks keep visually similar techniques readable by shape and timing,
# including a ward versus a true heal, or a stone versus a knife.
const STYLES := {
	"asmodeus": {"attack": ["impact", PALE], "black_ice": ["ice", ICE], "ice_guard": ["ice_ward", ICE],
		"black_ice_lance": ["ice_lance", ICE], "ice_aegis": ["ice_ward", ICE],
		"hellfire_ember": ["ember", RED], "dread_grasp": ["dread", Color("#c785ef")]},
	"haniel": {"attack": ["arrow", ICE], "divine_arrow": ["arrow", ICE], "heal": ["heal", GREEN],
		"focused_arrow": ["piercing_arrow", PALE], "angelic_ward": ["ward", ICE], "mercy_light": ["mercy", GREEN]},
	"alric": {"hammer": ["hammer", PALE], "hammer_guard": ["brace", PALE],
		"heavy_swing": ["heavy", Color("#efb874")], "brace_breaker": ["expose", PALE]},
	"joren": {"knife": ["knife", PALE], "sling_attack": ["sling", PALE], "sling_quick_shot": ["quick_sling", PALE],
		"pocket_sand": ["grit", Color("#dcb980")], "ricochet": ["ricochet", PALE]},
	"azazel": {"attack": ["impact", RED], "crimson_flame": ["crimson", RED], "crimson_seal": ["crimson", Color("#ff8a70")],
		"open_the_line": ["feint", RED], "scapegoats_cover": ["smoke", Color("#cfa5ed")]},
	"azrael": {"attack": ["scythe", PURPLE], "measured_cut": ["scythe", PURPLE],
		"gravity_well": ["gravity", PURPLE], "judgment_arc": ["judgment", PURPLE],
		"merciful_restraint": ["restraint", PALE], "grace_for_the_wounded": ["grace", ICE]}
}


static func cue(actor: String, move_id: String, kind: String, move: Dictionary) -> Array:
	var known: Array = STYLES.get(actor, {}).get(move_id, [])
	if not known.is_empty():
		return known
	if kind == "guard" or int(move.get("ward_percent", 0)) > 0:
		return ["ward", ICE]
	if kind == "heal":
		return ["heal", GREEN]
	return ["impact", PALE]


static func _texture(actor: String, pose: String) -> Texture2D:
	var path := ROOT + actor + "_" + pose + ".png"
	# Imported textures also resolve in exported games where original PNGs
	# need not be present. Keep the optional-art fallback for loose packs.
	if ResourceLoader.exists(path, "Texture2D"):
		return load(path) as Texture2D
	return OptionalArt.texture(path)


static func start_idle(frame: Control, actor: String) -> void:
	if frame == null or not FIGHTERS.has(actor):
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or sprite.texture == null:
		return
	var base := _texture(actor, "idle_base")
	if base == null:
		base = sprite.texture
	sprite.texture = base
	start_guard_motion(frame, actor)
	var alternate := _texture(actor, "idle_alt")
	_start_idle(sprite, base, alternate, FIGHTERS.find(actor))


static func start_guard_motion(frame: Control, actor: String) -> void:
	if frame == null or not FIGHTERS.has(actor) or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or sprite.texture == null:
		return
	sprite.set_meta(&"party_idle_phase", FIGHTERS.find(actor))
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
	cycle.tween_callback(func(): sprite.texture = alternate)
	cycle.tween_interval(0.76 + 0.08 * (phase % 3))
	cycle.tween_callback(func(): sprite.texture = base)


static func _stop_idle(sprite: TextureRect) -> void:
	if not sprite.has_meta(IDLE_LOOP_META):
		return
	var loop := sprite.get_meta(IDLE_LOOP_META) as Tween
	if loop != null:
		loop.kill()
	var base := sprite.get_meta(IDLE_BASE_META) as Texture2D
	sprite.texture = base
	sprite.remove_meta(IDLE_LOOP_META)
	sprite.remove_meta(IDLE_BASE_META)


static func show_pose(frame: Control, actor: String, move_id: String, kind: String, move: Dictionary) -> float:
	if frame == null or not FIGHTERS.has(actor):
		return 0.0
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null:
		return 0.0
	var warding := kind == "guard" or int(move.get("ward_percent", 0)) > 0
	if not warding and kind != "damage":
		return 0.0
	# Keep an ice/crimson or ordinary weapon windup off incompatible moves.
	if not warding and ((actor == "asmodeus" and "ice" not in move_id) or (
			actor == "azazel" and "crimson" not in move_id) or (actor == "joren" and move_id == "knife")):
		return 0.0
	var braced := warding or (actor == "azrael" and move_id == "gravity_well") or (actor == "joren" and "sand" in move_id)
	var strike := _texture(actor, "guard" if braced else "attack")
	if strike == null:
		return 0.0
	var animate_idle := sprite.has_meta(IDLE_LOOP_META)
	_stop_idle(sprite)
	var base := sprite.texture
	var alternate := _texture(actor, "idle_alt") if animate_idle else null
	var windup := _texture(actor, "windup") if not braced else null
	var timing := sprite.create_tween()
	if windup != null:
		sprite.texture = windup
		timing.tween_interval(WINDUP_SECONDS)
		timing.tween_callback(func(): sprite.texture = strike)
	else:
		sprite.texture = strike
	timing.tween_interval(STRIKE_SECONDS if windup != null else 0.32)
	timing.tween_callback(func(): sprite.texture = base)
	if alternate != null:
		timing.tween_interval(RECOVERY_SECONDS)
		timing.tween_callback(_start_idle.bind(sprite, base, alternate, FIGHTERS.find(actor)))
	return WINDUP_SECONDS if windup != null else 0.0


# Party travel/recoil moves pixels only; the normal click regions stay fixed.
const CLOSE_RANGE := ["impact", "hammer", "heavy", "expose", "knife", "scythe", "judgment", "restraint"]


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
		var dir := -1.0 if sprite.flip_h else 1.0
		material.set_shader_parameter("travel", offset.x * dir)
		material.set_shader_parameter("compression", offset.y)
		material.set_shader_parameter("lean", attack.y * -0.28)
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
		material.set_shader_parameter("stance_weight", [6.0, 3.3, 5.8, 6.1, 4.5, 3.2][phase] if phase >= 0 else 0.0)
		material.set_shader_parameter("stance_lift", [4.2, 6.5, 3.4, 4.4, 5.0, 6.2][phase] if phase >= 0 else 0.0)
	material.set_shader_parameter("party_pixels", offset)


static func _approach(from: Control, to: Control, maximum: float, ratio: float) -> Vector2:
	if not is_instance_valid(to) or from == to:
		return Vector2.ZERO
	var local_target := from.get_global_transform().affine_inverse() * _center(to)
	var delta := local_target - from.size * Vector2(0.5, 0.46)
	return (delta * ratio).limit_length(maximum)


static func _party_advance(sprite: TextureRect, prep: Vector2, contact: Vector2, hit: float,
		wait: float = 0.0, settle: float = 0.16, counter: bool = false) -> void:
	if sprite == null or sprite.texture == null:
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
	motion.tween_method(pose, contact, Vector2.ZERO, settle).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	if counter:
		motion.tween_callback(func(): sprite.remove_meta(&"enemy_motion_tween"))


static func _party_attack_motion(frame: Control, target: Control, style: String, actor: String, hit: float) -> void:
	var sprite := _party_sprite(frame)
	if sprite == null:
		return
	var dir := -1.0 if sprite.flip_h else 1.0
	var prep := Vector2(-dir * 6.0, 1.0)
	var contact := Vector2(-dir * 9.0, 0.0)
	var settle := 0.15
	if CLOSE_RANGE.has(style):
		contact = _approach(frame, target, 156.0, 0.58)
		contact.y += -11.0 if actor in ["asmodeus", "azrael"] else (-6.0 if actor == "joren" else 2.0)
		prep = Vector2(-dir * (10.0 if actor == "alric" else 6.0), 5.0)
		settle = 0.20 if actor == "alric" else 0.15
	elif style in ["ice", "ice_lance", "gravity", "dread"]:
		prep.y = 4.0
		contact = Vector2(dir * 13.0, -7.0 if actor == "azrael" else 1.0)
	elif style in ["heal", "mercy", "grace", "ward", "ice_ward", "brace", "smoke", "feint"]:
		prep = Vector2(0.0, 4.0)
		contact = Vector2(0.0, -7.0)
	_party_advance(sprite, prep, contact, maxf(hit, 0.09), 0.0, settle)


static func _party_start_recoil(sprite: TextureRect, weight: float) -> void:
	if sprite.has_meta(&"party_recoil_tween"):
		(sprite.get_meta(&"party_recoil_tween") as Tween).kill()
	var motion := sprite.create_tween()
	sprite.set_meta(&"party_recoil_tween", motion)
	var away := 1.0 if sprite.flip_h else -1.0
	var recoil := Vector2(away * 17.0 * weight, -5.0 * weight)
	var pose := func(value: Vector2): _put_motion(sprite, &"party_recoil", value)
	var current: Vector2 = sprite.get_meta(&"party_recoil", Vector2.ZERO)
	motion.tween_method(pose, current, recoil, 0.042).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	motion.tween_method(pose, recoil, Vector2.ZERO, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	motion.tween_callback(func(): sprite.remove_meta(&"party_recoil_tween"))


static func _party_hit_recoil(target: Control, after: float, weight: float = 1.0) -> void:
	var sprite := _party_sprite(target)
	if sprite == null or sprite.texture == null:
		return
	var delay := sprite.create_tween()
	if after > 0.0:
		delay.tween_interval(after)
	delay.tween_callback(_party_start_recoil.bind(sprite, weight))


static func party_enemy_reply(frame: Control, target: Control, id: String, delay: float) -> void:
	var sprite := _party_sprite(frame)
	if sprite != null and sprite.has_meta(&"enemy_motion_style"):
		var style := str(sprite.get_meta(&"enemy_motion_style"))
		var dir := -1.0 if sprite.flip_h else 1.0
		var prep := Vector2(-dir * 9.0, 6.0)
		var contact := _approach(frame, target, 148.0, 0.53)
		if style == "wyvern":
			prep = Vector2(-dir * 13.0, -16.0)
			contact = _approach(frame, target, 172.0, 0.62) + Vector2(0.0, 8.0)
		elif style == "pounce":
			prep.y = 13.0
			contact = _approach(frame, target, 165.0, 0.62) + Vector2(0.0, -18.0)
		elif style == "charge":
			prep.y = 9.0
			contact = _approach(frame, target, 161.0, 0.59)
		elif style == "ranged":
			contact = Vector2(-dir * 10.0, -3.0)
		_party_advance(sprite, prep, contact, 0.15, delay, 0.19, true)
	enemy_impact(target, id, delay)
	_party_hit_recoil(target, delay + 0.15, 0.92)


static func _center(frame: Control) -> Vector2:
	return frame.get_global_transform() * (frame.size * Vector2(0.5, 0.46))


static func _travel(from: Control, target: Control, style: String, tint: Color, after: float, origin_ratio: Vector2 = Vector2(-1, -1)) -> float:
	var flight := MoveTrail.duration(style)
	if from == null or target == null or from == target or flight <= 0.0:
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


static func _impact(target: Control, style: String, tint: Color, after: float, secondary: bool = false, node_name: String = "", presentation_scale: float = 1.0) -> void:
	if target == null:
		return
	var layer := target.get_node_or_null("BattlerEffects")
	if layer == null:
		return
	var fx := MoveGlyph.new()
	fx.name = node_name if not node_name.is_empty() else ("CombatMoveSpill" if secondary else "CombatMoveGlyph")
	fx.configure(style, tint)
	fx.position = target.size * Vector2(0.5, 0.46)
	fx.z_index = 2
	var extent := (0.74 if secondary else 1.0) * presentation_scale
	fx.scale = Vector2.ONE * extent * 0.72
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
	time.chain().tween_property(fx, "scale", Vector2.ONE * extent, 0.22).set_ease(Tween.EASE_OUT)
	time.parallel().tween_property(fx, "motion", 1.0, 0.32)
	time.parallel().tween_property(fx, "modulate:a", 0.0, 0.32).set_ease(Tween.EASE_IN)
	time.chain().tween_callback(fx.queue_free)


static func play(actor_frame: Control, recipient_frame: Control, actor: String, move_id: String, kind: String, move: Dictionary, spill: Control = null) -> Vector2:
	var delay := show_pose(actor_frame, actor, move_id, kind, move)
	var target := recipient_frame if recipient_frame != null else actor_frame
	var art := cue(actor, move_id, kind, move)
	var style := str(art[0])
	var tint: Color = art[1]
	var hit_time := delay + _travel(actor_frame, target, style, tint, delay)
	if CLOSE_RANGE.has(style) or style in ["ice", "gravity", "dread"]:
		hit_time = maxf(0.15, hit_time)
	_party_attack_motion(actor_frame, target, style, actor, hit_time)
	_impact(target, style, tint, hit_time)
	if kind == "damage":
		_party_hit_recoil(target, hit_time, 1.25 if CLOSE_RANGE.has(style) else 0.82)
	if spill != null and target != null and spill != target:
		var spill_delay := hit_time + 0.065
		if style == "ricochet":
			spill_delay += _travel(target, spill, style, tint, spill_delay)
		_impact(spill, style, tint, spill_delay, true)
		_party_hit_recoil(spill, spill_delay, 0.64)
		return Vector2(hit_time, spill_delay)
	return Vector2(hit_time, hit_time)


static func enemy_impact(target: Control, id: String, windup: float) -> void:
	var art: Array
	match id:
		"cliffside_wyvern": art = ["charge", Color("#ffcd96")]
		"azrael_trial", "azrael_boss": art = ["gravity", Color("#c7a4fb")]
		"gray_wolf", "forest_lynx", "grizzly_bear": art = ["claw", Color("#f8ae91")]
		"wild_boar", "bandit_shield": art = ["charge", Color("#e9b184")]
		"bandit_heavy", "bandit_club": art = ["heavy", Color("#e9b184")]
		"bandit_thug", "bandit_dagger", "bandit_veteran": art = ["knife", Color("#f8ae91")]
		_: art = ["impact", Color("#f8ae91")]
	_impact(target, art[0], art[1], windup + 0.15, true, "EnemyMoveImpact")


static func first_duel_effect(actor_frame: Control, target: Control, style: String, tint: Color, start: float, compact: bool, origin_ratio: Vector2 = Vector2(-1, -1)) -> float:
	var hit_time := start + _travel(actor_frame, target, style, tint, start, origin_ratio)
	_impact(target, style, tint, hit_time, false, "IntroDuelImpact", 0.63 if compact else 1.18)
	return hit_time
