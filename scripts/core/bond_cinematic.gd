extends Control
## Visual only. A paid action is resolved and saved before this is shown.
signal closed
const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const Choreography := preload("res://scripts/core/bond_choreography.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const IceAndLightFrame := preload("res://scripts/core/ice_and_light_frame.gd")
const CUTINS := "res://assets/love_beyond/bond_cutins/"
const POSES := "res://assets/love_beyond/pixel_battles/actions/"
# Per move: left/right prepare, left/right release, final impact. Roles
# always follow the technique's partners, never whichever acted first.
const TIMING := {
	"eclipse_heaven_hell": [0.16, 0.43, 0.44, 1.36, 1.66],
	"infernal_conspiracy": [0.31, 0.15, 1.29, 0.46, 1.75],
	"judgment_and_mercy": [0.34, 0.16, 1.44, 0.47, 1.83],
	"like_father_like_son": [0.18, 0.56, 0.47, 1.39, 1.67],
}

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
var reduced_motion := false
var timing: Array = []
var pose_frames: Array[Dictionary] = [{}, {}]


func show_bond(definition: Dictionary, visuals: Dictionary, effects: Dictionary) -> void:
	reduced_motion = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	technique = str(definition.get("animation", definition.get("id", "")))
	palette = STYLES.get(technique, STYLES["eclipse_heaven_hell"])
	timing = TIMING.get(technique, TIMING["eclipse_heaven_hell"])
	var roles: Array = definition.get("partners", [])
	for slot in range(mini(2, roles.size())):
		for pose in ["idle_base", "windup", "attack", "idle_alt"]:
			var resource: String = POSES + str(roles[slot]) + "_" + pose + ".png"
			if ResourceLoader.exists(resource, "Texture2D"):
				pose_frames[slot][pose] = load(resource)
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
	summary.hide()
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
	get_viewport().size_changed.connect(_fit)
	_fit()
	timer = create_tween()
	timer.tween_method(_advance, 0.0, LENGTH, 1.8 if reduced_motion else LENGTH)
	timer.tween_callback(_finish)
	Audio.play(self, str(palette[2]), false, 0.88)


func _ui_scale() -> float:
	# The root canvas expands from 1280x720; in a narrow real window Control
	# units are smaller than screen pixels. A SubViewport test has unit scale.
	var window := get_viewport() as Window
	if window == null or window.content_scale_size.x <= 0 or window.content_scale_size.y <= 0:
		return 1.0
	var window_scale := Vector2(window.size) / Vector2(window.content_scale_size)
	return 1.0 / clampf(minf(window_scale.x, window_scale.y), 0.25, 1.0)


func _fit() -> void:
	if not is_instance_valid(skip):
		return
	var ui := _ui_scale()
	var extent := size / ui
	var compact := extent.y <= 440.0 or extent.x <= 620.0
	var pad := 8.0 if compact else 18.0
	var touch := Vector2(125, 44) * ui
	skip.custom_minimum_size = touch
	skip.add_theme_font_size_override("font_size", roundi(15.0 * ui))
	skip.position = Vector2(size.x - touch.x - (pad + 56.0) * ui, pad * ui)
	skip.size = touch
	name_plate.add_theme_font_size_override("font_size", roundi((18.0 if compact else 30.0) * ui))
	name_plate.position = Vector2(12, 57 if compact else 67) * ui
	name_plate.size = Vector2(size.x - 24.0 * ui, 50.0 * ui)
	summary.add_theme_font_size_override("font_size", roundi((13.0 if compact else 19.0) * ui))
	summary.position = Vector2(14.0 * ui, size.y - (63.0 if compact else 79.0) * ui)
	summary.size = Vector2(size.x - 28.0 * ui, 58.0 * ui)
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
	var release := minf(float(timing[2]), float(timing[3]))
	if elapsed < release and value >= release and not reduced_motion:
		Audio.play(self, str(palette[2]), true, 1.08)
	if elapsed < float(timing[4]) and value >= float(timing[4]):
		Audio.play(self, str(palette[3]), false, 0.93)
	elapsed = value
	summary.visible = elapsed >= float(timing[4]) and not summary.text.is_empty()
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


func pose_name_at(slot: int, at: float) -> String:
	if reduced_motion or timing.is_empty() or slot < 0 or slot >= 2:
		return "idle_base"
	var prepare := float(timing[slot])
	var release := float(timing[slot + 2])
	var impact := float(timing[4])
	if at < prepare or at >= 2.93:
		return "idle_base"
	if at < release:
		return "windup"
	# A distinct held contact pose stays readable at low frame rates.
	if at < release + 0.25 or (at >= impact and at < impact + 0.11):
		return "attack"
	return "idle_alt"


func pose_texture_at(slot: int, at: float) -> Texture2D:
	var fallback := lead if slot == 0 else partner
	if slot < 0 or slot >= 2:
		return fallback
	return pose_frames[slot].get(pose_name_at(slot, at), fallback) as Texture2D


func _ease(a: float, b: float) -> float:
	return smoothstep(a, b, elapsed)


func _actor_shift(slot: int, span: float) -> Vector2:
	if reduced_motion:
		return Vector2.ZERO
	var release := float(timing[slot + 2])
	var prep := _ease(float(timing[slot]), release) * (1.0 - _ease(release, release + 0.18))
	var step := _ease(release - 0.04, release + 0.16) * (1.0 - _ease(float(timing[4]) + 0.30, 2.86))
	match technique:
		"eclipse_heaven_hell":
			return Vector2(span * (step * (0.26 if slot == 0 else 0.07) - prep * 0.06), span * (0.03 * prep - 0.13 * step * slot))
		"infernal_conspiracy":
			return Vector2(span * (step * (0.27 if slot == 0 else 0.09) - prep * 0.08), span * 0.03 * prep)
		"judgment_and_mercy":
			return Vector2(span * (step * 0.13 - prep * 0.045), span * (0.016 * prep - step * (0.08 if slot == 0 else 0.20)))
		_:
			return Vector2(span * (step * (0.10 if slot == 0 else 0.32) - prep * 0.09), span * (0.045 * prep + 0.055 * step * slot))


func _actor_image(slot: int, at: Vector2, span: float, opacity: float) -> void:
	var tex := pose_texture_at(slot, elapsed)
	var bounds := Rect2(at - Vector2.ONE * span * 0.49, Vector2.ONE * span)
	var release := float(timing[slot + 2])
	var active := smoothstep(release, release + 0.048, elapsed) * (1.0 - smoothstep(release + 0.08, release + 0.21, elapsed))
	if not reduced_motion and active > 0.02:
		var color: Color = palette[slot]
		for ghost in [2, 1]:
			var trail := Vector2(-0.042, 0.011) * float(ghost) * span
			_fit_image(tex, Rect2(bounds.position + trail, bounds.size), Color(color, opacity * active * (0.28 / ghost)), SpriteFacing.flipped(tex, 1.0))
	_fit_image(tex, bounds, Color(1.0, 1.0, 1.0, opacity), SpriteFacing.flipped(tex, 1.0))


func _impact_burst(point: Vector2, span: float, edge: Color, accent: Color, fade: float) -> void:
	var hit := float(timing[4])
	var progress := clampf((elapsed - hit) / 0.48, 0.0, 1.0)
	if elapsed < hit or progress >= 1.0:
		return
	var opacity := (1.0 - progress) * fade
	var reach := span * (0.12 + progress * 0.41)
	draw_arc(point, reach, -2.85, 2.85, 32, Color(edge, opacity * 0.65), 2, true)
	for ray in range(7):
		var heading := (float(ray) / 7.0) * TAU + point.y * 0.02
		var direction := Vector2.from_angle(heading)
		var length := reach * (0.43 + float(ray % 3) * 0.13)
		draw_line(point + direction * (reach - length), point + direction * reach, Color(accent, opacity),
			3.2 if ray % 3 == 0 else 1.7, true)


func _stage_tone(area: Rect2, center: Vector2, edge: Color, accent: Color, opacity: float, impact: float) -> void:
	var breadth := minf(area.size.x * 0.28, area.size.y * 0.63)
	for i in range(5):
		var extent := breadth * (1.0 - i * 0.13)
		var glow := Color(edge.lerp(accent, i * 0.06), opacity * (0.016 + i * 0.005 + impact * 0.016))
		draw_circle(center, extent, glow, true, -1.0, true)
	if reduced_motion or impact <= 0.01:
		return
	# Staggered edge streaks emphasize contact without a full-screen flash.
	for i in range(12):
		var side := -1.0 if i < 6 else 1.0
		var rim := Vector2(area.get_center().x + side * area.size.x * 0.48, area.position.y + area.size.y * (0.12 + (i % 6) * 0.15))
		var inner := rim.lerp(center, 0.13 + i % 3 * 0.039)
		var core := rim.lerp(inner, 0.42)
		draw_line(rim, inner, Color(edge, opacity * impact * 0.31), 1.2, true)
		draw_line(rim, core, Color(accent, opacity * impact * 0.58), 1.7, true)


func _draw() -> void:
	if palette.is_empty() or size.x <= 0:
		return
	var fade := minf(clampf(elapsed * 8.0, 0.0, 1.0), clampf((LENGTH - elapsed) * 5.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.035, 0.075, 0.91 * fade))
	var edge: Color = palette[0]
	var accent: Color = palette[1]
	var ui := _ui_scale()
	var extent := size / ui
	var compact := extent.y <= 440.0 or extent.x <= 620.0
	var top := (104.0 if compact else 116.0) * ui
	var bottom := maxf(top + 40.0, size.y - (66.0 if compact else 83.0) * ui)
	var area := Rect2(Vector2(12.0, top), Vector2(maxf(20.0, size.x - 24.0), bottom - top))
	var span := minf(area.size.y * 0.70, area.size.x * 0.31)
	var mid := area.get_center()
	var hit := float(timing[4])
	var impact := smoothstep(hit - 0.02, hit + 0.035, elapsed) * (1.0 - smoothstep(hit + 0.035, hit + 0.24, elapsed))
	var sway := Vector2.ZERO if reduced_motion else Vector2(sin(elapsed * 43.0), cos(elapsed * 29.0) * 0.42) * minf(7.0, span * 0.024) * impact
	var rim := Color(edge, fade * 0.22)
	draw_rect(area, Color(edge.darkened(0.86), fade * 0.17))
	draw_line(Vector2(12.0, top), Vector2(size.x - 12.0, top), rim, 1.0)
	draw_line(Vector2(12.0, bottom), Vector2(size.x - 12.0, bottom), rim, 1.0)
	var a := mid + Vector2(-span * 1.03, -span * 0.04) + _actor_shift(0, span) + sway
	var b := mid + Vector2(-span * 0.43, span * 0.14) + _actor_shift(1, span) + sway
	var pivot := mid + Vector2(span * 0.84, 0) + sway
	_stage_tone(area, pivot, edge, accent, fade, 0.0 if reduced_motion else impact)
	var artwork_alpha := (
		minf(_ease(0.57, 0.76), 1.0 - _ease(1.02, 1.27)) if not reduced_motion
		else minf(_ease(0.14, 0.46), 1.0 - _ease(2.03, 2.34)))
	var sprite_alpha := fade * (1.0 - artwork_alpha * 0.91)
	Choreography.ground(self, pivot + Vector2.DOWN * span * 0.32, span, 0.0 if reduced_motion else elapsed, edge, sprite_alpha)
	Choreography.ground(self, a + Vector2.DOWN * span * 0.37, span * 0.65, 0.0 if reduced_motion else elapsed, accent, sprite_alpha * 0.69)
	_actor_image(0, a, span, sprite_alpha)
	_actor_image(1, b, span, sprite_alpha)
	var targets := maxi(1, foes.size())
	for idx in range(foes.size()):
		var lane := float(idx) - float(targets - 1) * 0.5
		var point := pivot + Vector2(absf(lane) * span * 0.075, lane * span * minf(0.48, 1.24 / targets))
		var time_shift := float(idx) * 0.04
		var jolt := _ease(hit + time_shift, hit + time_shift + 0.09) * (1.0 - _ease(hit + time_shift + 0.10, hit + time_shift + 0.44))
		var lift := _ease(0.43, 1.08) * (1.0 - _ease(hit, hit + 0.31)) if technique == "judgment_and_mercy" else 0.0
		if not reduced_motion:
			point += Vector2(span * jolt * 0.24, -span * (lift * 0.28 + jolt * 0.06))
		var impact_tint := Color(1.0, 1.0 - jolt * 0.22, 1.0 - jolt * 0.15, sprite_alpha)
		var foe_texture := foes[idx] as Texture2D
		_fit_image(foe_texture, Rect2(point - Vector2.ONE * span * 0.34, Vector2.ONE * span * 0.68),
			impact_tint, SpriteFacing.flipped(foe_texture, -1.0))
		if not reduced_motion:
			_impact_burst(point, span * 0.78, edge, accent, sprite_alpha)
	Choreography.render(self, technique, elapsed, timing, a, b, pivot, span, edge, accent, sprite_alpha, reduced_motion)
	if impact > 0.0 and not reduced_motion:
		draw_line(Vector2(12.0, bottom), Vector2(size.x - 12.0, bottom), Color(accent, impact * 0.48 * fade), 2.0, true)
	if artwork_alpha > 0.001 and artwork != null:
		var mat := area.grow(-3.0)
		draw_rect(mat, Color(0.018, 0.013, 0.029, fade * artwork_alpha * 0.91))
		_fit_image(artwork, mat.grow(-3.0), Color(1, 1, 1, artwork_alpha * fade))
		draw_rect(mat, Color(accent, artwork_alpha * fade * 0.65), false, 1.5)
		if technique == "eclipse_heaven_hell":
			IceAndLightFrame.paint(self, mat, artwork_alpha * fade, true)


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
