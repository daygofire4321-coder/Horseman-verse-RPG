extends RefCounted
## Tiny hit and knockout silhouettes using the on-model sprite itself.
## Only the non-interactive TextureRect transforms; hitboxes stay still.

static func _sprite(frame: Control) -> TextureRect:
	if frame != null:
		for node in frame.get_children():
			if node is TextureRect and str(node.name).begins_with("BattlerSprite_"):
				return node as TextureRect
	return null


static func recoil(frame: Control, enemy_side: bool) -> void:
	var sprite := _sprite(frame)
	if sprite == null or sprite.texture == null or sprite.has_meta("polish_ko"):
		return
	sprite.pivot_offset = sprite.size * 0.5
	var original := sprite.position
	var signum := -1.0 if enemy_side else 1.0
	var movement := sprite.create_tween()
	movement.tween_property(sprite, "position", original + Vector2(signum * 5.0, -1.0), 0.055)
	movement.parallel().tween_property(sprite, "rotation", signum * 0.105, 0.055)
	movement.tween_property(sprite, "position", original, 0.17).set_ease(Tween.EASE_OUT)
	movement.parallel().tween_property(sprite, "rotation", 0.0, 0.17).set_ease(Tween.EASE_OUT)


static func knock_out(frame: Control, enemy_side: bool) -> void:
	var sprite := _sprite(frame)
	if sprite == null or sprite.texture == null:
		return
	# Container sorting resets the transform of its direct children. Reserve
	# the same sprite slot in the panel and put the fallen art inside it.
	var slot := Control.new()
	slot.name = "KnockoutArtSlot"
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.custom_minimum_size = sprite.custom_minimum_size
	slot.size_flags_horizontal = sprite.size_flags_horizontal
	slot.size_flags_vertical = sprite.size_flags_vertical
	var index := sprite.get_index()
	frame.add_child(slot)
	frame.move_child(slot, index)
	sprite.reparent(slot, false)
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sprite.set_meta("polish_ko", true)
	sprite.resized.connect(_lay_down.bind(sprite, enemy_side), CONNECT_DEFERRED)
	_lay_down.call_deferred(sprite, enemy_side)


static func _lay_down(sprite: TextureRect, enemy_side: bool) -> void:
	var side := 1.0 if enemy_side else -1.0
	sprite.pivot_offset = Vector2(sprite.size.x * 0.50, sprite.size.y * 0.60)
	sprite.rotation = side * 1.20
	sprite.scale = Vector2(0.73, 0.73)

## The finished sprite fades but its separate hit number can finish its rise.
static func enemy_departure(frame: Control) -> void:
	var sprite := _sprite(frame)
	var timing := frame.create_tween()
	if sprite != null:
		sprite.pivot_offset = Vector2(sprite.size.x * 0.5, sprite.size.y * 0.88)
		timing.tween_interval(0.10)
		timing.tween_property(sprite, "modulate:a", 0.0, 0.30).set_ease(Tween.EASE_IN)
		if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
			timing.parallel().tween_property(sprite, "rotation", 0.16, 0.30).set_ease(Tween.EASE_OUT)
	else:
		var fallback := frame.find_children("*", "Label", false, false)
		for label in fallback:
			label.hide()
		timing.tween_interval(0.40)
	timing.tween_interval(0.36)
	timing.tween_callback(frame.hide)
