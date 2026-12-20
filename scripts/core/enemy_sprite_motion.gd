extends RefCounted
## Animates the existing pixel art, not its Control or click target.
## One material per visible enemy; the GPU handles the quiet idle cycle.

static var _shader: Shader

static func configure(sprite: TextureRect, id: String, slot: int = 0, direction: float = -1.0) -> void:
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
void vertex() {
	float upper = clamp(1.0 - UV.y, 0.0, 1.0);
	float idle = floor(0.5 + breath * (0.5 + 0.5 * sin(TIME * pace + phase)));
	VERTEX.x += round(facing * (travel + (lean + idle) * upper));
	VERTEX.y += round((compression - idle) * upper);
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
	sprite.material = null


static func reply(sprite: TextureRect, delay: float = 0.0, healing: bool = false) -> void:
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
