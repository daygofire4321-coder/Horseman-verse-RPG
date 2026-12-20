extends RefCounted
## Draws short, non-interactive battle feedback. All inputs come from the
## already-accepted turn; this helper does not advance combat or write saves.
const ROOT := "res://assets/love_beyond/pixel_battles/actions/"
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
const IDLE_LOOP_META := &"party_idle_loop"
const IDLE_BASE_META := &"party_idle_base"
static var _offset_shader: Shader


class MoveGlyph:
	extends Node2D
	var glyph: String
	var tint: Color
	var core: Color
	var dark: Color

	func configure(style: String, color: Color) -> void:
		glyph = style
		tint = color
		core = Color.WHITE.lerp(color, 0.25)
		dark = color.darkened(0.7)

	func _draw() -> void:
		match glyph:
			"ice":
				for i in range(5):
					var tip := Vector2(-36 + i * 9, -8 - (i % 3) * 7)
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(11, 17), tip + Vector2(-1, 21), tip + Vector2(-6, 12)]), dark)
					draw_line(tip, tip + Vector2(11, 17), tint, 2.0, false)
					draw_rect(Rect2(tip + Vector2(6, 12), Vector2(3, 3)), core)
			"ember", "crimson":
				for i in range(7):
					var spark := Vector2(-33 + i * 9, -3 - (i * 7) % 26)
					draw_rect(Rect2(spark, Vector2(4, 5)), tint)
					if i % 2 == 0:
						draw_rect(Rect2(spark + Vector2(0, 5), Vector2(3, 4)), dark)
				draw_rect(Rect2(Vector2(-10, -6), Vector2(7, 5)), core)
			"arrow", "sling":
				var points := PackedVector2Array([Vector2(29, 6), Vector2(18, 2), Vector2(4, -2), Vector2(-21, -9)])
				draw_polyline(points, dark, 6.0, false)
				draw_polyline(points, tint, 3.0, false)
				if glyph == "arrow":
					draw_colored_polygon(PackedVector2Array([Vector2(-28, -11), Vector2(-16, -12), Vector2(-20, -4)]), core)
				else:
					draw_rect(Rect2(Vector2(-23, -10), Vector2(5, 5)), core)
			"ward":
				var points := PackedVector2Array([Vector2(0, -29), Vector2(23, -21), Vector2(19, 1), Vector2(0, 15), Vector2(-19, 1), Vector2(-23, -21), Vector2(0, -29)])
				draw_polyline(points, dark, 8.0, false)
				draw_polyline(points, tint, 4.0, false)
				draw_rect(Rect2(Vector2(-2, -16), Vector2(4, 12)), core)
			"brace":
				for side in [-1.0, 1.0]:
					var points := PackedVector2Array([Vector2(side * 20.0, -20), Vector2(side * 9.0, -4), Vector2(side * 20.0, 12)])
					draw_polyline(points, dark, 7.0, false)
					draw_polyline(points, tint, 3.0, false)
			"heal":
				for off in [Vector2(-17, 2), Vector2(0, -14), Vector2(17, 1)]:
					draw_rect(Rect2(off + Vector2(-5, -1), Vector2(11, 3)), tint)
					draw_rect(Rect2(off + Vector2(-1, -5), Vector2(3, 11)), tint)
					draw_rect(Rect2(off, Vector2(2, 2)), core)
			"gravity":
				for i in range(3):
					var r := 10.0 + i * 7.0
					var points := PackedVector2Array([Vector2(-r, 0), Vector2(0, -r * 0.60), Vector2(r, 0), Vector2(0, r * 0.60), Vector2(-r, 0)])
					draw_polyline(points, tint if i % 2 == 0 else dark, 3.0, false)
				draw_line(Vector2(0, -27), Vector2(0, 1), core, 2.0, false)
			"scythe":
				draw_colored_polygon(PackedVector2Array([Vector2(-30, -20), Vector2(-9, -24), Vector2(17, -15), Vector2(28, 10), Vector2(14, -5), Vector2(-5, -10), Vector2(-24, -9)]), tint)
				draw_line(Vector2(-30, -20), Vector2(-9, -24), core, 3.0, false)
				draw_line(Vector2(-9, -24), Vector2(17, -15), core, 3.0, false)
			"smoke":
				for i in range(6):
					var off := Vector2(-21 + (i * 9), -4 - (i * 11) % 20)
					draw_rect(Rect2(off, Vector2(12, 10)), dark)
					draw_rect(Rect2(off - Vector2(0, 2), Vector2(6, 3)), tint)
			_:
				var center := Vector2(-1, -8)
				for off in [Vector2(-23, -16), Vector2(22, -19), Vector2(-28, 7), Vector2(16, 11), Vector2(0, -30)]:
					draw_line(center + off * 0.44, center + off, dark, 6.0, false)
					draw_line(center + off * 0.44, center + off, tint, 3.0, false)
				draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 8)), core)


static func cue(actor: String, move_id: String, kind: String, move: Dictionary) -> Array:
	# Put important distinctions in geometry as well as hue.
	if kind == "guard" or int(move.get("ward_percent", 0)) > 0:
		if actor == "azazel":
			return ["smoke", RED]
		if actor in ["alric", "joren"]:
			return ["brace", PALE]
		return ["ward", ICE if actor in ["asmodeus", "haniel"] else PALE]
	if kind == "heal":
		return ["heal", GREEN]
	match actor:
		"asmodeus":
			return ["ember", RED] if "fire" in move_id else (
				["gravity", PURPLE] if "dread" in move_id else (
				["ice", ICE] if "ice" in move_id else ["impact", PALE]))
		"haniel":
			return ["arrow", ICE]
		"alric":
			return ["impact", PALE]
		"joren":
			return ["smoke", PALE] if "sand" in move_id else ["sling", PALE]
		"azazel":
			return ["crimson", RED] if "crimson" in move_id else ["impact", RED]
		"azrael":
			return ["gravity", PURPLE] if "gravity" in move_id else ["scythe", PURPLE]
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
	var alternate := _texture(actor, "idle_alt")
	if alternate == null:
		return
	_start_idle(sprite, base, alternate, FIGHTERS.find(actor))


static func _start_idle(sprite: TextureRect, base: Texture2D, alternate: Texture2D, phase: int) -> void:
	_stop_idle(sprite)
	if alternate == null or not sprite.is_inside_tree() or not sprite.is_visible_in_tree():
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
			actor == "azazel" and "crimson" not in move_id)):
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


static func _nudge_art(frame: Control, actor: String, windup: float) -> void:
	if frame == null:
		return
	var sprite := frame.get_node_or_null("BattlerSprite_" + actor) as TextureRect
	if sprite == null or sprite.texture == null or sprite.material != null:
		return
	# Shift rendered art only. The texture control (and any transparent
	# combat button sitting over its parent) never changes its rectangle.
	if _offset_shader == null:
		_offset_shader = Shader.new()
		_offset_shader.code = "shader_type canvas_item; uniform float offset_x = 0.0; void vertex() { VERTEX.x += offset_x; }"
	var material := ShaderMaterial.new()
	material.shader = _offset_shader
	sprite.material = material
	var direction := -1.0 if sprite.flip_h else 1.0
	var shift := func(px: float): material.set_shader_parameter("offset_x", px)
	var motion := sprite.create_tween()
	if windup > 0.0:
		motion.tween_method(shift, 0.0, -direction * 2.0, windup)
	motion.tween_method(shift, -direction * 2.0 if windup > 0.0 else 0.0, direction * 5.0, 0.067).set_ease(Tween.EASE_OUT)
	motion.tween_method(shift, direction * 5.0, 0.0, 0.16).set_ease(Tween.EASE_OUT)
	motion.tween_callback(func():
		if sprite.material == material:
			sprite.material = null)


static func play(actor_frame: Control, recipient_frame: Control, actor: String, move_id: String, kind: String, move: Dictionary) -> void:
	var delay := show_pose(actor_frame, actor, move_id, kind, move)
	if kind == "damage":
		_nudge_art(actor_frame, actor, delay)
	var target := recipient_frame if recipient_frame != null else actor_frame
	if target == null:
		return
	var layer := target.get_node_or_null("BattlerEffects")
	if layer == null:
		return
	var art := cue(actor, move_id, kind, move)
	var fx := MoveGlyph.new()
	fx.name = "CombatMoveGlyph"
	fx.configure(str(art[0]), art[1])
	fx.position = target.size * Vector2(0.5, 0.46)
	fx.scale = Vector2(0.66, 0.66)
	fx.modulate.a = 0.0 if delay > 0.0 else 0.94
	layer.add_child(fx)
	var time := fx.create_tween()
	time.set_parallel()
	time.tween_property(fx, "scale", Vector2.ONE, 0.28).set_delay(delay).set_ease(Tween.EASE_OUT)
	time.tween_property(fx, "modulate:a", 0.0, 0.38).from(0.94).set_delay(delay).set_ease(Tween.EASE_IN)
	time.chain().tween_callback(fx.queue_free)
