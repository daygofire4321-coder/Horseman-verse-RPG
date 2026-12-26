extends RefCounted
## Animates the existing pixel art, not its Control or click target.
## One material per visible enemy; the GPU handles the quiet idle cycle.

const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const ART := "res://assets/love_beyond/pixel_battles/enemy_actions/"
const MOTION := "res://assets/love_beyond/pixel_battles/motion/"
static var _shader: Shader

static func configure(sprite: TextureRect, id: String, slot: int = 0, direction: float = -1.0, story_stage: bool = false) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or not sprite.visible:
		return
	var previous_actor := str(sprite.get_meta(&"sprite_actor_id", ""))
	if previous_actor != "" and id != previous_actor:
		var incoming := sprite.texture
		stop(sprite)
		sprite.texture = incoming
	SpriteFacing.set_direction(sprite, direction)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type canvas_item;
uniform float phase = 0.0;
uniform float pace = 1.0;
uniform float breath = 1.0;
uniform float shift = 2.0;
uniform float lift = 0.0;
uniform float facing = -1.0;
uniform float travel = 0.0;
uniform float lean = 0.0;
uniform float compression = 0.0;
uniform float hop = 0.0;
uniform float stagger = 0.0;
void vertex() {
	float upper = clamp(1.0 - UV.y, 0.0, 1.0);
	float tick = TIME * pace + phase;
	float idle = breath * (0.5 + 0.5 * sin(tick));
	float weight = shift * sin(tick * 0.5 + phase);
	VERTEX.x += round(facing * (travel + (lean + weight) * upper - stagger * (0.65 + 0.35 * upper)));
	VERTEX.y += round(hop + (compression - idle) * upper - lift * (0.5 + 0.5 * sin(tick * 0.5)) - abs(stagger) * upper * 0.17);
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
	var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	var size_factor := clampf(sprite.size.x / 110.0, 1.0, 2.2) if story_stage else 1.0
	var flying := id == "cliffside_wyvern"
	material.set_shader_parameter("breath", 0.0 if reduced else (5.0 if animal else 4.2) * size_factor)
	material.set_shader_parameter("shift", 0.0 if reduced else (4.6 if animal else 3.6) * size_factor)
	material.set_shader_parameter("lift", 0.0 if reduced else (5.0 if flying else 0.0))
	material.set_shader_parameter("facing", direction)
	sprite.set_meta(&"sprite_actor_id", id)
	sprite.set_meta(&"enemy_motion_style", "pounce" if id in ["gray_wolf", "forest_lynx"] else (
		"charge" if animal else ("ranged" if id in ["joren", "haniel", "forest_outlaw_hunter"] else "strike")))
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
	for channel in [&"story_pose_tween", &"story_ko_tween"]:
		if sprite.has_meta(channel):
			(sprite.get_meta(channel) as Tween).kill()
			sprite.remove_meta(channel)
	if sprite.has_meta(&"story_pose_base"):
		SpriteFacing.pose(sprite, sprite.get_meta(&"story_pose_base") as Texture2D)
		sprite.remove_meta(&"story_pose_base")
	sprite.self_modulate = Color.WHITE
	sprite.material = null


static func reply(sprite: TextureRect, delay: float = 0.0, healing: bool = false, acting_style: String = "") -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or not sprite.has_meta(&"enemy_motion_style"):
		return
	var material := sprite.material as ShaderMaterial
	if material == null or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	if sprite.has_meta(&"enemy_motion_tween"):
		(sprite.get_meta(&"enemy_motion_tween") as Tween).kill()
	var style := str(sprite.get_meta(&"enemy_motion_style"))
	if sprite.has_meta(&"story_stage_motion"):
		if not _story_attack_frames(sprite, delay, healing, acting_style):
			counter_frames(sprite, delay, 0.16)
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
		material.set_shader_parameter("compression", maxf(-11.0, pose.z))
		material.set_shader_parameter("hop", minf(0.0, pose.z) * 0.64)
	apply.call(Vector3.ZERO)
	var motion := sprite.create_tween()
	sprite.set_meta(&"enemy_motion_tween", motion)
	if delay > 0:
		motion.tween_interval(delay)
	motion.tween_method(apply, Vector3.ZERO, setup, 0.09).set_ease(Tween.EASE_OUT)
	motion.tween_method(apply, setup, impact, 0.07).set_ease(Tween.EASE_OUT)
	var landing := Vector3(impact.x * 0.46, 0.0, 6.0 if style in ["wolf", "lynx", "boar", "bear"] else 3.0)
	motion.tween_interval(0.025)
	motion.tween_method(apply, impact, landing, 0.077).set_ease(Tween.EASE_OUT)
	motion.tween_method(apply, landing, Vector3.ZERO, 0.103).set_ease(Tween.EASE_IN_OUT)
	motion.tween_callback(func(): sprite.remove_meta(&"enemy_motion_tween"))


## Separate pose channel: an enemy can reel from a hit, then start its own wind-up.
static func stagger(sprite: TextureRect, delay: float, heavy: bool = false) -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or not sprite.has_meta(&"story_stage_motion"):
		return
	# Avoid sudden vertex displacement in reduced-motion story battles.
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		var active := sprite.get_meta(&"story_stagger_tween", null) as Tween if sprite.has_meta(&"story_stagger_tween") else null
		if active != null:
			active.kill()
			sprite.remove_meta(&"story_stagger_tween")
		var still_material := sprite.material as ShaderMaterial
		if still_material != null:
			still_material.set_shader_parameter("stagger", 0.0)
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

## Use the existing on-model frames in old fights that formerly only moved
## the idle texture. Do not use an ice attack pose for another character.
static func _load_frame(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


static func _animate_frames(sprite: TextureRect, baseline: Texture2D, windup: Texture2D, impact: Texture2D, settle: Texture2D, delay: float, contact: float) -> void:
	if sprite.has_meta(&"story_pose_tween"):
		(sprite.get_meta(&"story_pose_tween") as Tween).kill()
		SpriteFacing.pose(sprite, baseline)
	sprite.set_meta(&"story_pose_base", baseline)
	var tween := sprite.create_tween()
	sprite.set_meta(&"story_pose_tween", tween)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func(): SpriteFacing.pose(sprite, windup))
	tween.tween_interval(contact)
	tween.tween_callback(func(): SpriteFacing.pose(sprite, impact))
	tween.tween_interval(0.104)
	tween.tween_callback(func(): SpriteFacing.pose(sprite, settle))
	tween.tween_interval(0.115)
	tween.tween_callback(func():
		SpriteFacing.pose(sprite, baseline)
		sprite.remove_meta(&"story_pose_base")
		sprite.remove_meta(&"story_pose_tween"))


static func _story_attack_frames(sprite: TextureRect, delay: float, healing: bool, style: String) -> bool:
	var id := str(sprite.get_meta(&"sprite_actor_id", ""))
	if id not in ["haniel", "asmodeus", "alric", "joren"] or SpriteFacing.direction(sprite) < 0.0:
		return false
	var baseline: Texture2D = sprite.get_meta(&"story_pose_base", sprite.texture) as Texture2D
	var folder := "res://assets/love_beyond/pixel_battles/actions/" + id
	var pose_name := "_guard.png" if healing or style == "guard" else "_attack.png"
	if id == "haniel" and healing:
		pose_name = "_healing_attack.png"
	var impact := _load_frame(folder + pose_name)
	if impact == null:
		return false
	var windup := _load_frame(folder + ("_healing_windup.png" if id == "haniel" and healing else "_windup.png"))
	if not healing:
		var fresh := _load_frame(MOTION + id + "_ready.png")
		if fresh != null:
			windup = fresh
		if style == "guard":
			fresh = _load_frame(MOTION + id + "_guard.png")
		elif not (id == "joren" and style != "ranged"):
			fresh = _load_frame(MOTION + id + "_release.png")
		else:
			fresh = null
		if fresh != null:
			impact = fresh
	var settle := _load_frame(MOTION + id + "_recover.png")
	_animate_frames(sprite, baseline, windup if windup != null else baseline, impact,
		settle if settle != null else baseline, delay, 0.09)
	return true


static func counter_frames(sprite: TextureRect, delay: float, contact: float) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null or bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		return
	var baseline: Texture2D = sprite.get_meta(&"story_pose_base", sprite.texture) as Texture2D
	var id := str(sprite.get_meta(&"sprite_actor_id", ""))
	var key := baseline.resource_path.get_file().get_basename()
	var stem := ART + key
	var windup := _load_frame(stem + "_windup.png")
	var impact := _load_frame(stem + "_attack.png")
	var recover := _load_frame(stem + "_recover.png")
	var added := MOTION + "enemy_" + id
	var incoming_ready := _load_frame(added + "_windup.png")
	var incoming_attack := _load_frame(added + "_attack.png")
	if id == "tavia_valoryn" and not bool(sprite.get_meta(&"tavia_signature",true)):
		incoming_attack = _load_frame(MOTION+"tavia_guest_attack.png")
	var incoming_recover := _load_frame(added + "_recover.png")
	if incoming_ready != null:
		windup = incoming_ready
	if incoming_attack != null:
		impact = incoming_attack
	if incoming_recover != null:
		recover = incoming_recover
	if id in ["azrael_trial", "azrael_boss"]:
		if _load_frame(MOTION + "azrael_attack.png") != null:
			return # Secret window plays authored frames on the hit clock.
		# Reuse his existing angelic brace without swapping in a different foe.
		windup = baseline
		impact = _load_frame("res://assets/love_beyond/pixel_battles/actions/azrael_guard.png")
	elif id == "joren" and SpriteFacing.direction(sprite) < 0.0:
		var joren := "res://assets/love_beyond/pixel_battles/actions/joren"
		windup = _load_frame(joren + "_windup.png")
		impact = _load_frame(joren + "_attack.png")
	if impact == null:
		return
	_animate_frames(sprite, baseline, windup if windup != null else baseline, impact,
		recover if recover != null else baseline, delay, contact)


static func leave_stage(sprite: TextureRect, delay: float) -> void:
	if not is_instance_valid(sprite) or sprite.texture == null:
		return
	sprite.show()
	sprite.self_modulate = Color.WHITE
	configure(sprite, str(sprite.get_meta(&"sprite_actor_id", "")), 0, -1.0, true)
	stagger(sprite, delay, true)
	var departure := sprite.create_tween()
	sprite.set_meta(&"story_ko_tween", departure)
	departure.tween_interval(delay)
	departure.tween_callback(func(): sprite.self_modulate = Color(1.0, 0.65, 0.66, 1.0))
	departure.tween_property(sprite, "self_modulate:a", 0.0, 0.32)
	departure.tween_callback(func():
		sprite.hide()
		sprite.self_modulate = Color.WHITE
		sprite.remove_meta(&"story_ko_tween"))
