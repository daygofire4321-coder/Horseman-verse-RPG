extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Facing := preload("res://scripts/core/sprite_facing.gd")
const Motion := preload("res://scripts/core/enemy_sprite_motion.gd")
const ART := "res://assets/love_beyond/pixel_battles/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _authored_enemy_frames() -> void:
	var sprites: Array[TextureRect] = []
	var bases := ["bandit_knife", "gray_wolf", "wild_boar"]
	var actor_ids := ["bandit_thug", "gray_wolf", "wild_boar"]
	for i in bases.size():
		var sprite := TextureRect.new()
		sprite.texture = load(ART + bases[i] + ".png") as Texture2D
		root.add_child(sprite)
		Motion.configure(sprite, actor_ids[i], i, -1.0)
		Motion.counter_frames(sprite, 0.02, 0.18)
		sprites.append(sprite)
	for i in sprites.size():
		var scene_sprite := sprites[i]
		var tween := scene_sprite.get_meta(&"story_pose_tween", null) as Tween
		_expect(tween != null, "Each enemy family schedules authored windup and strike frames.")
		if tween == null:
			scene_sprite.free()
			continue
		tween.pause()
		tween.custom_step(0.075)
		_expect(scene_sprite.texture.resource_path.ends_with(bases[i] + "_windup.png") and not scene_sprite.flip_h,
			"Windup art is kept native-left on the enemy side.")
		tween.custom_step(0.15)
		_expect(scene_sprite.texture.resource_path.ends_with(bases[i] + "_attack.png") and not scene_sprite.flip_h,
			"Strike art is kept native-left on the enemy side.")
		if i > 0:
			tween.custom_step(0.10)
			_expect(scene_sprite.texture.resource_path.ends_with(bases[i] + "_recover.png") and not scene_sprite.flip_h,
				"The new animal recovery stays native-left.")
		tween.custom_step(0.4)
		_expect(scene_sprite.texture.resource_path.ends_with("/" + bases[i] + ".png") and
			not scene_sprite.has_meta(&"story_pose_tween"), "After the strike, the original idle returns with no pose tween left.")
		scene_sprite.free()
	await process_frame


func _run() -> void:
	var sprite := TextureRect.new()
	root.add_child(sprite)
	var wolf := load(ART + "gray_wolf.png") as Texture2D
	var wyvern := load(ART + "bosses/wyvern_idle.webp") as Texture2D
	sprite.texture = wolf
	Facing.set_direction(sprite, -1.0)
	_expect(not sprite.flip_h, "The wolf's original art already faces inward; do not mirror it away.")
	Facing.pose(sprite, wyvern)
	_expect(sprite.flip_h and Facing.direction(sprite) == -1.0,
		"Changing to a right-authored pose mirrors that texture without changing on-screen direction.")
	sprite.texture = load(ART + "actions/azazel_idle_base.png")
	Facing.set_direction(sprite, 1.0)
	_expect(sprite.flip_h, "Azazel's left-facing book pose should be mirrored on the party side.")
	Facing.pose(sprite, load(ART + "actions/azazel_attack.png"))
	_expect(not sprite.flip_h and Facing.direction(sprite) == 1.0,
		"Azazel's authored release already faces right, so mirroring changes within the animation.")
	sprite.free()
	await _authored_enemy_frames()

	for size in [Vector2i(1280, 720), Vector2i(420, 780)]:
		var view := SubViewport.new()
		view.size = size
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		game.call("_start_battle_preview")
		var enemy := game.get("enemy_sprite") as TextureRect
		var actor := game.get("actor_sprite") as TextureRect
		_expect(enemy.texture.resource_path.ends_with("wild_boar.png") and not enemy.flip_h,
			"Legacy boar faces left in a real preview at %s." % size)
		_expect(actor.texture.resource_path.ends_with("asmodeus.png") and actor.flip_h,
			"Legacy Asmodeus needs the opposite mirror to face that boar.")
		game.call("_preview_turn", "black_ice")
		var tween := actor.get_meta(&"story_pose_tween", null) as Tween
		_expect(tween != null, "The real preview scheduled a cast.")
		if tween != null:
			# Advance using authored animation time; CI load cannot skip a frame.
			tween.pause()
			tween.custom_step(0.116)
			_expect(actor.texture.resource_path.ends_with("asmodeus_release.png")
				and not actor.flip_h and Facing.direction(actor) == 1.0,
				"He still faces the boar after switching to the right-authored attack frame.")
			tween.custom_step(0.38)
			_expect(actor.flip_h and actor.texture.resource_path.ends_with("/asmodeus.png"),
				"After recovery he uses the original left-authored idle, mirrored inward.")
		game.call("_exit_preview")
		view.free()
		await process_frame

	if failures == 0:
		print("SPRITE FACING PASS: actual enemy art, mixed source frames, legacy attack and recovery, desktop and phone viewport.")
	quit(0 if failures == 0 else 1)
