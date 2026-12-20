extends Control
## Visual only. A paid action is resolved and saved before this is shown.
signal closed
const Audio := preload("res://scripts/core/combat_audio.gd")
const CUTINS := "res://assets/love_beyond/bond_cutins/"
const STYLES := {
	"eclipse_heaven_hell": [Color("#82c9ff"), Color("#fff0b0"), "ice", "arrow"],
	"infernal_conspiracy": [Color("#cf4969"), Color("#ffb057"), "smoke", "ember"],
	"judgment_and_mercy": [Color("#b99af8"), Color("#b6ffde"), "gravity", "heal"],
	"like_father_like_son": [Color("#ffe2a5"), Color("#ff9757"), "sling", "hammer"],
}
const LENGTH := 3.35
var artwork: Texture2D
var lead: Texture2D
var partner: Texture2D
var foes: Array = []
var name_plate: Label
var summary: Label
var skip: Button
var timer: Tween
var elapsed := 0.0
var palette: Array = []
var result: Dictionary = {}
var technique := ""
var closing := false


func show_bond(definition: Dictionary, visuals: Dictionary, effects: Dictionary) -> void:
	technique = str(definition.get("animation", definition.get("id", "")))
	palette = STYLES.get(technique, STYLES["eclipse_heaven_hell"])
	var path := CUTINS + technique + ".webp"
	if ResourceLoader.exists(path, "Texture2D"):
		artwork = load(path)
	lead = visuals.get("lead")
	partner = visuals.get("partner")
	foes = visuals.get("foes", [])
	result = effects
	name = "BondCinematic"
	z_index = 80
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_plate = Label.new()
	name_plate.text = str(definition.get("name", "Bond Ultimate"))
	name_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_plate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_plate.add_theme_color_override("font_color", Color("#fff4d6"))
	name_plate.add_theme_color_override("font_outline_color", Color("#141220"))
	name_plate.add_theme_constant_override("outline_size", 6)
	add_child(name_plate)
	summary = Label.new()
	summary.name = "BondActualResults"
	summary.text = _summary(effects)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary.add_theme_color_override("font_color", Color("#fff4e3"))
	summary.add_theme_color_override("font_outline_color", Color("#141220"))
	summary.add_theme_constant_override("outline_size", 4)
	add_child(summary)
	skip = Button.new()
	skip.name = "SkipBondAnimation"
	skip.text = "Skip animation"
	skip.custom_minimum_size = Vector2(125, 44)
	skip.pressed.connect(_finish)
	add_child(skip)
	skip.grab_focus()
	resized.connect(_fit)
	_fit()
	timer = create_tween()
	timer.tween_method(_advance, 0.0, LENGTH, LENGTH)
	timer.tween_callback(_finish)
	Audio.play(self, str(palette[2]), false, 0.88)


func _fit() -> void:
	if not is_instance_valid(skip):
		return
	var compact := size.y <= 440.0 or size.x <= 620.0
	var pad := 8.0 if compact else 18.0
	skip.position = Vector2(size.x - 125.0 - pad, pad)
	skip.size = Vector2(125, 44)
	name_plate.add_theme_font_size_override("font_size", 18 if compact else 30)
	name_plate.position = Vector2(12, 57 if compact else 67)
	name_plate.size = Vector2(size.x - 24, 50)
	summary.add_theme_font_size_override("font_size", 13 if compact else 19)
	summary.position = Vector2(14, size.y - (63 if compact else 79))
	summary.size = Vector2(size.x - 28, 58)
	queue_redraw()


func _summary(effects: Dictionary) -> String:
	var entries: Array[String] = []
	for group in ["enemy", "ally"]:
		var changes: Variant = effects.get(group + "_deltas", {})
		var labels: Array = effects.get(group + "_labels", [])
		if changes is Dictionary:
			for key in changes:
				var change := int(changes[key])
				var idx := int(key)
				if change != 0 and idx >= 0 and idx < labels.size():
					entries.append("%s %+d HP" % [labels[idx], change])
		elif changes is Array:
			for idx in range(mini(changes.size(), labels.size())):
				var change: int = int(changes[idx])
				if change != 0:
					entries.append("%s %+d HP" % [labels[idx], change])
	return "  •  ".join(entries)


func _advance(value: float) -> void:
	if elapsed < 1.64 and value >= 1.64:
		Audio.play(self, str(palette[3]), false, 0.93)
	elapsed = value
	summary.visible = elapsed >= 1.64 and not summary.text.is_empty()
	queue_redraw()


func _fit_image(tex: Texture2D, target: Rect2, tone: Color, flip := false) -> void:
	if tex == null:
		return
	var src := tex.get_size()
	var ratio := minf(target.size.x / src.x, target.size.y / src.y)
	var span := src * ratio
	if flip:
		draw_set_transform(target.get_center(), 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, Rect2(-span * 0.5, span), false, tone)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(target.get_center() - span * 0.5, span), false, tone)


func _draw() -> void:
	if palette.is_empty() or size.x <= 0:
		return
	var fade := minf(clampf(elapsed * 8.0, 0.0, 1.0), clampf((LENGTH - elapsed) * 5.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.035, 0.075, 0.91 * fade))
	var mid := size * Vector2(0.5, 0.54)
	var artwork_alpha := minf(clampf((elapsed - 0.34) * 4.0, 0.0, 1.0), clampf((2.05 - elapsed) * 3.5, 0.0, 1.0))
	var area := Rect2(Vector2(20, 93), Vector2(maxf(20, size.x - 40), maxf(70, size.y - 152)))
	if artwork_alpha > 0.001 and artwork != null:
		_fit_image(artwork, area, Color(1, 1, 1, artwork_alpha * fade))
	var edge: Color = palette[0]
	var accent: Color = palette[1]
	var motion := clampf((elapsed - 0.94) / 0.7, 0.0, 1.0)
	var ripple := clampf((elapsed - 1.64) / 0.8, 0.0, 1.0)
	var sprite_alpha := fade * (1.0 - artwork_alpha * 0.76)
	var span := minf(area.size.y * 0.74, size.x * 0.37)
	var a := mid + Vector2(-span * (0.93 - motion * 0.30), 0)
	var b := mid + Vector2(-span * (0.16 + motion * 0.14), span * 0.14)
	_fit_image(lead, Rect2(a - Vector2.ONE * span * 0.49, Vector2.ONE * span), Color(1, 1, 1, sprite_alpha))
	_fit_image(partner, Rect2(b - Vector2.ONE * span * 0.49, Vector2.ONE * span), Color(1, 1, 1, sprite_alpha))
	var targets := maxi(1, foes.size())
	for idx in range(foes.size()):
		var point := mid + Vector2(span * 0.63, (float(idx) - float(targets - 1) * 0.5) * span * 0.4)
		_fit_image(foes[idx] as Texture2D, Rect2(point - Vector2.ONE * span * 0.36, Vector2.ONE * span * 0.70),
			Color(1, 1, 1, sprite_alpha), true)
	var pivot := mid + Vector2(span * 0.58, 0)
	var focus_alpha := fade * (0.38 + minf(motion, 1.0 - ripple) * 0.55)
	if elapsed > 0.18 and elapsed < 2.62:
		match technique:
			"eclipse_heaven_hell":
				draw_arc(pivot, span * (0.30 + ripple * 0.48), -2.5, 3.6, 38, Color(edge, focus_alpha), 3, true)
				for angle in [-0.38, 0.0, 0.38]:
					var direction := Vector2.from_angle(angle)
					draw_line(a.lerp(pivot, motion) - direction * span * 0.20, a.lerp(pivot, motion) + direction * span * 0.15, Color(accent, focus_alpha), 4, true)
			"infernal_conspiracy":
				for j in range(3):
					draw_arc(pivot, span * (0.19 + j * 0.085 + ripple * 0.20), elapsed * (0.5 + j), elapsed * (0.5 + j) + 5.25, 20,
						Color(edge if j % 2 == 0 else accent, focus_alpha), 2, true)
				draw_line(a.lerp(pivot, motion * 0.68), pivot, Color(accent, focus_alpha * motion), 6, true)
			"judgment_and_mercy":
				for j in range(3):
					var offset := Vector2(0, (j - 1) * span * 0.24)
					draw_arc(pivot + offset, span * (0.25 + ripple * 0.30), -2.8, 2.8, 26, Color(edge, focus_alpha), 3, true)
				draw_arc(mid - Vector2(span * 0.53, 0), span * (0.22 + ripple * 0.43), 0.0, TAU, 40, Color(accent, ripple * (1.0 - ripple) * 2.0), 3, true)
			_:
				var stone := a.lerp(b, minf(motion * 2.0, 1.0)).lerp(pivot, maxf(motion * 2.0 - 1.0, 0.0))
				draw_line(stone - Vector2(span * 0.21, -6), stone, Color(edge, focus_alpha), 4, true)
				draw_circle(stone, 4.6, Color(accent, focus_alpha), true)
				if ripple > 0:
					for j in range(9):
						var direction := Vector2.from_angle(float(j) / 9.0 * TAU)
						draw_line(pivot + direction * span * ripple * 0.14, pivot + direction * span * (ripple + 0.13) * 0.38, Color(edge, focus_alpha), 2, true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if closing:
		return
	closing = true
	if timer != null and timer.is_valid():
		timer.kill()
	hide()
	closed.emit()
	queue_free()
