extends RefCounted
## Animates the existing pixel art, not its Control or click target.
## One material per visible enemy; the GPU handles the quiet idle cycle.

static var _shader: Shader

static func configure(sprite: TextureRect, id: String, slot: int = 0, direction: float = -1.0, story_stage: bool = false) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or not sprite.visible:
		return
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type canvas_item;
uniform float phase = 0.0;
uniform float pace = 1.0;
uniform float breath = 1.0;
uniform float facing = -1.0;
uniform float travel = 0.0;
uniform float lean = 0.0;
uniform float compression = 0.0;
uniform float stagger = 0.0;
void vertex() {
	float upper = clamp(1.0 - UV.y, 0.0, 1.0);
	float idle = floor(0.5 + breath * (0.5 + 0.5 * sin(TIME * pace + phase)));
	VERTEX.x += round(facing * (travel + (lean + idle) * upper - stagger * (0.65 + 0.35 * upper)));
	VERTEX.y += round((compression - idle) * upper - abs(stagger) * upper * 0.17);
}
"""
	var material := sprite.material as ShaderMaterial
	if material == null or material.shader != _shader:
		material = ShaderMaterial.new()
		material.shader = _shader
		sprite.material = material
	var animal := id in ["wild_boar", "gray_wolf", "forest_lynx", "grizzly_bear", "deer"]
	material.set_shader_parameter("phase", float(id.hash() % 19) * 0.27 + float(slot) * 2.1)
	material.set_shader_parameter("pace", 4.7 if id == "forest_lynx" else (2.8 if id == "grizzly_bear" else 3.7))
	material.set_shader_parameter("breath", 2.2 if animal else 1.55)
	material.set_shader_parameter("facing", direction)
	sprite.set_meta(&"enemy_motion_style", "pounce" if id in ["gray_wolf", "forest_lynx"] else (
		"charge" if animal else ("ranged" if id in ["joren", "haniel"] else "strike")))
	if story_stage:
		match id:
			"grizzly_bear": sprite.set_meta(&"enemy_motion_style", "bear")
			"wild_boar": sprite.set_meta(&"enemy_motion_style", "boar")
			"forest_lynx": sprite.set_meta(&"enemy_motion_style", "lynx")
			"gray_wolf": sprite.set_meta(&"enemy_motion_style", "wolf")
			"deer": sprite.set_meta(&"enemy_motion_style", "deer")
		sprite.set_meta(&"story_stage_motion", true)
	elif sprite.has_meta(&"story_stage_motion"):
		sprite.remove_meta(&"story_stage_motion")


static func stop(sprite: TextureRect) -> void:
	if not is_instance_valid(sprite):
		return
	var tween := sprite.get_meta(&"enemy_motion_tween", null) as Tween if sprite.has_meta(&"enemy_motion_tween") else null
	if tween != null:
		tween.kill()
	if sprite.has_meta(&"enemy_motion_tween"):
		sprite.remove_meta(&"enemy_motion_tween")
	if sprite.has_meta(&"enemy_motion_style"):
		sprite.remove_meta(&"enemy_motion_style")
	if sprite.has_meta(&"story_stage_motion"):
		sprite.remove_meta(&"story_stage_motion")
	if sprite.has_meta(&"story_stagger_tween"):
		(sprite.get_meta(&"story_stagger_tween") as Tween).kill()
		sprite.remove_meta(&"story_stagger_tween")
	sprite.material = null


static func reply(sprite: TextureRect, delay: float = 0.0, healing: bool = false, acting_style: String = "") -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or not sprite.has_meta(&"enemy_motion_style"):
		return
	var material := sprite.material as ShaderMaterial
	if material == null:
		return
	if sprite.has_meta(&"enemy_motion_tween"):
		(sprite.get_meta(&"enemy_motion_tween") as Tween).kill()
	var style := str(sprite.get_meta(&"enemy_motion_style"))
	var reach := 9.0 if style in ["pounce", "charge"] else (2.0 if style == "ranged" else 6.0)
	var setup := Vector3(-3.0, -3.0, 4.0 if style == "pounce" else 2.0)
	var impact := Vector3(reach, 4.0, -5.0 if style == "pounce" else -2.0)
	if healing:
		setup = Vector3(0.0, -2.0, 2.0)
		impact = Vector3(0.0, 2.0, -4.0)
	if sprite.has_meta(&"story_stage_motion"):
		var step := clampf(sprite.size.x * 0.16, 10.0, 46.0)
		match acting_style if not acting_style.is_empty() else style:
			"bear":
				setup = Vector3(-step * 0.20, -3.0, 12.0)
				impact = Vector3(step * 1.20, 11.0, 6.0)
			"boar":
				setup = Vector3(-step * 0.28, -5.0, 6.0)
				impact = Vector3(step * 1.45, 7.0, 3.0)
			"wolf":
				setup = Vector3(-step * 0.38, -5.0, 8.0)
				impact = Vector3(step * 1.14, 5.0, -11.0)
			"lynx":
				setup = Vector3(-step * 0.45, -4.0, 10.0)
				impact = Vector3(step * 0.95, 6.0, -17.0)
			"deer":
				setup = Vector3(-step * 0.12, 2.0, 5.0)
				impact = Vector3(step * 0.76, 2.0, -9.0)
			"ranged":
				setup = Vector3(-step * 0.20, -8.0, 3.0)
				impact = Vector3(-step * 0.24, 3.0, -3.0)
			"cast":
				setup = Vector3(-step * 0.19, -6.0, 5.0)
				impact = Vector3(step * 0.08, 12.0, -3.0)
			"guard":
				setup = Vector3(-step * 0.08, -4.0, 3.0)
				impact = Vector3(-step * 0.14, 1.0, 9.0)
			"hammer":
				setup = Vector3(-step * 0.30, -8.0, -9.0)
				impact = Vector3(step * 0.99, 11.0, 6.0)
			_:
				setup = Vector3(-step * 0.24, -5.0, 3.0)
				impact = Vector3(step * 1.08, 8.0, -3.0)
		if healing:
			setup = Vector3(0.0, -2.0, 5.0)
			impact = Vector3(0.0, 3.0, -7.0)
	var apply := func(pose: Vector3):
		material.set_shader_parameter("travel", pose.x)
		material.set_shader_parameter("lean", pose.y)
		material.set_shader_parameter("compression", pose.z)
	apply.call(Vector3.ZERO)
	var motion := sprite.create_tween()
	sprite.set_meta(&"enemy_motion_tween", motion)
	if delay > 0:
		motion.tween_interval(delay)
	motion.tween_method(apply, Vector3.ZERO, setup, 0.09).set_ease(Tween.EASE_OUT)
	motion.tween_method(apply, setup, impact, 0.07).set_ease(Tween.EASE_OUT)
	motion.tween_method(apply, impact, Vector3.ZERO, 0.16).set_ease(Tween.EASE_OUT)
	motion.tween_callback(func(): sprite.remove_meta(&"enemy_motion_tween"))


## Separate pose channel: an enemy can reel from a hit, then start its own wind-up.
static func stagger(sprite: TextureRect, delay: float, heavy: bool = false) -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or not sprite.has_meta(&"story_stage_motion"):
		return
	var material := sprite.material as ShaderMaterial
	if material == null:
		return
	if sprite.has_meta(&"story_stagger_tween"):
		(sprite.get_meta(&"story_stagger_tween") as Tween).kill()
	var apply := func(weight: float): material.set_shader_parameter("stagger", weight)
	apply.call(0.0)
	var span := clampf(sprite.size.x * (0.087 if heavy else 0.054), 5.0, 23.0)
	var movement := sprite.create_tween()
	sprite.set_meta(&"story_stagger_tween", movement)
	if delay > 0.0:
		movement.tween_interval(delay)
	movement.tween_method(apply, 0.0, span, 0.044).set_ease(Tween.EASE_OUT)
	movement.tween_method(apply, span, 0.0, 0.124).set_ease(Tween.EASE_OUT)
	movement.tween_callback(func(): sprite.remove_meta(&"story_stagger_tween"))
