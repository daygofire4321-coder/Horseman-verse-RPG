extends RefCounted
## Dock the actual painted bottom of a portrait, not the center of an oversized slot.

static func dock(picture: TextureRect, center_x: float, foot: float, width: float, height: float) -> void:
	if picture == null or picture.texture == null:
		return
	var native := picture.texture.get_size()
	var fit := minf(maxf(width, 1.0) / native.x, maxf(height, 1.0) / native.y)
	var drawn := (native * fit).floor().max(Vector2.ONE)
	var top_left := Vector2(center_x - drawn.x * 0.5, foot - drawn.y)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		picture.set_anchor(side, 0.0)
	picture.position = top_left.round()
	picture.size = drawn
	picture.pivot_offset = Vector2(drawn.x * 0.5, drawn.y)


static func breathe(picture: TextureRect, quieter: bool = false) -> void:
	if picture == null or not picture.visible or picture.texture == null:
		return
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		stop(picture)
		return
	var old: Tween = picture.get_meta("story_breath") if picture.has_meta("story_breath") else null
	if old != null and old.is_valid():
		return
	var motion := picture.create_tween().set_loops()
	var peak := Vector2(1.006, 1.018) if quieter else Vector2(1.01, 1.026)
	motion.tween_property(picture, "scale", peak, 1.28 if quieter else 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_property(picture, "scale", Vector2.ONE, 1.40 if quieter else 1.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	picture.set_meta("story_breath", motion)


static func stop(picture: TextureRect) -> void:
	if picture == null:
		return
	var old: Tween = picture.get_meta("story_breath") if picture.has_meta("story_breath") else null
	if old != null and old.is_valid():
		old.kill()
	if picture.has_meta("story_breath"):
		picture.remove_meta("story_breath")
	picture.scale = Vector2.ONE
