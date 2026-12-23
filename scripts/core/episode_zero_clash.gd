extends Control
## Visual-only Episode 0 finisher. The caller owns and commits the duel result.
signal closed

const Audio := preload("res://scripts/core/combat_audio.gd")
const Frame := preload("res://scripts/core/ice_and_light_frame.gd")
const STORM := preload("res://assets/love_beyond/pixel_battles/thundercloud_battle.webp")
const ASMO_IDLE := preload("res://assets/love_beyond/pixel_battles/first_duel/asmodeus_idle.png")
const ASMO_CAST := preload("res://assets/love_beyond/pixel_battles/first_duel/asmodeus_cast.png")
const HANIEL_IDLE := preload("res://assets/love_beyond/pixel_battles/first_duel/haniel_idle.png")
const HANIEL_CAST := preload("res://assets/love_beyond/pixel_battles/first_duel/haniel_cast.png")
const ASMO_ART := "res://assets/love_beyond/dialogue_portraits/asmodeus/mad.webp"
const HANIEL_ART := "res://assets/love_beyond/dialogue_portraits/haniel/mad.webp"
const VnArchive := preload("res://scripts/core/vn_archive.gd")
var _vn_art_seen := false
const ART_PATH := "res://assets/love_beyond/bond_cutins/episode_zero_clash.webp"
const ICE := Color("#80b6ff")
const GOLD := Color("#ffe19a")
const INK := Color("#0b0a1b")
const LENGTH := 3.95
const RELEASE := 1.61
const IMPACT := 2.04

var reduced_motion := false
var elapsed := 0.0
var closing := false
var timer: Tween
var skip: Button
var title: Label
var subtitle: Label
var key_art: Texture2D
var fallback_art: Array[Texture2D] = []


func show_clash() -> void:
	if is_instance_valid(skip):
		return
	name = "EpisodeZeroClash"
	reduced_motion = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	if ResourceLoader.exists(ART_PATH, "Texture2D"):
		key_art = load(ART_PATH) as Texture2D
	if key_art == null:
		fallback_art = [_fallback(ASMO_ART, ASMO_CAST), _fallback(HANIEL_ART, HANIEL_CAST)]
	z_index = 115
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title = _caption("HEAVEN AGAINST HELL", Color("#fff5df"))
	title.name = "ClashTitle"
	subtitle = _caption("Black ice meets angelic light", Color("#dce4f7"))
	subtitle.name = "ClashSubtitle"
	skip = Button.new()
	skip.name = "SkipClash"
	skip.text = "Skip animation"
	add_child(skip)
	skip.pressed.connect(_finish)
	skip.grab_focus()
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Audio.play(self, "duel_storm", false, 0.94)
	timer = create_tween()
	timer.tween_method(_advance, 0.0, LENGTH, 2.45 if reduced_motion else LENGTH)
	timer.tween_callback(_finish)


func _fallback(path: String, sprite: Texture2D) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else sprite


func _caption(words: String, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	return label


func _ui() -> float:
	var window := get_viewport() as Window
	if window == null or window.content_scale_size.x <= 0 or window.content_scale_size.y <= 0:
		return 1.0
	var scale_xy := Vector2(window.size) / Vector2(window.content_scale_size)
	return 1.0 / clampf(minf(scale_xy.x, scale_xy.y), 0.23, 1.0)


func _fit() -> void:
	if not is_instance_valid(skip):
		return
	var ui := _ui()
	var tight := size.x / ui < 680.0 or size.y / ui < 450.0
	var button_size := Vector2(125.0, 44.0) * ui
	skip.custom_minimum_size = button_size
	skip.add_theme_font_size_override("font_size", roundi(15.0 * ui))
	skip.size = button_size
	skip.position = Vector2(size.x - button_size.x - 68.0 * ui, 9.0 * ui)
	title.add_theme_font_size_override("font_size", roundi((18.0 if tight else 33.0) * ui))
	var area := _scene_area()
	var title_height := (33.0 if tight else 49.0) * ui
	title.position = Vector2(8.0 * ui, maxf(53.0 * ui, area.position.y - title_height - 7.0 * ui))
	title.size = Vector2(maxf(1.0, size.x - 16.0 * ui), title_height)
	subtitle.add_theme_font_size_override("font_size", roundi((13.0 if tight else 18.0) * ui))
	subtitle.position = Vector2(8.0 * ui, minf(size.y - 42.0 * ui, area.end.y + 12.0 * ui))
	subtitle.size = Vector2(maxf(1.0, size.x - 16.0 * ui), 29.0 * ui)
	queue_redraw()


func _scene_area() -> Rect2:
	var ui := _ui()
	var compact := size.x / ui < 680.0 or size.y / ui < 450.0
	var top := (90.0 if compact else 109.0) * ui
	var bottom := maxf(top + 20, size.y - 54.0 * ui)
	var width := maxf(1.0, size.x - 24.0 * ui)
	var height := minf(bottom - top, width * 0.85)
	return Rect2(Vector2(12.0 * ui, (top + bottom - height) * 0.5), Vector2(width, height))


func _advance(value: float) -> void:
	if elapsed < RELEASE and value >= RELEASE and not reduced_motion:
		Audio.play(self, "ice_lance", false, 0.77)
		Audio.play(self, "piercing_arrow", false, 1.1)
	if elapsed < IMPACT and value >= IMPACT:
		Audio.play(self, "impact", false, 0.83)
	elapsed = value
	subtitle.text = "Neither yields" if value >= 2.72 else "Black ice meets angelic light"
	queue_redraw()


func _window(area: Rect2, tex: Texture2D, opacity: float, flip := false) -> void:
	var native := tex.get_size()
	var span := native * minf(area.size.x / native.x, area.size.y / native.y)
	var center := area.get_center()
	if flip:
		draw_set_transform(center, 0.0, Vector2(-1.0, 1.0))
		draw_texture_rect(tex, Rect2(-span * 0.5, span), false, Color(1, 1, 1, opacity))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(center - span * 0.5, span), false, Color(1, 1, 1, opacity))


func _cover(area: Rect2, tex: Texture2D, opacity: float) -> void:
	var native := tex.get_size()
	var scale_factor := maxf(area.size.x / native.x, area.size.y / native.y)
	var crop := area.size / scale_factor
	draw_texture_rect_region(tex, area, Rect2((native - crop) * 0.5, crop), Color(1, 1, 1, opacity))


func _actor(tex: Texture2D, pivot: Vector2, span: float, right: bool, alpha: float) -> void:
	_window(Rect2(pivot - Vector2.ONE * span * 0.5, Vector2.ONE * span), tex, alpha, right)


func _gleam(center: Vector2, radius: float, tone: Color, strength: float) -> void:
	for layer in 5:
		draw_circle(center, radius * (1.0 - layer * 0.17),
			Color(tone, strength * (0.026 + layer * 0.014)), true, -1.0, true)


func _spear(at: Vector2, span: float, angle: float, opacity: float) -> void:
	var direction := Vector2.from_angle(angle)
	var width := direction.orthogonal()
	var shape := PackedVector2Array([at + direction * span * 0.29, at + width * span * 0.075 - direction * span * 0.11,
		at - direction * span * 0.36, at - width * span * 0.065 - direction * span * 0.08])
	draw_colored_polygon(shape, Color(INK.lightened(0.09), opacity))
	shape.append(shape[0])
	draw_polyline(shape, Color(ICE, opacity), maxf(1.0, span * 0.013), true)
	draw_line(at - direction * span * 0.31, at + direction * span * 0.285, Color("#bcdbff", opacity * 0.8), 1.35, true)
	draw_line(at + width * span * 0.075 - direction * span * 0.11, at - direction * span * 0.07,
		Color(ICE, opacity * 0.63), 1.0, true)


func _arrow(at: Vector2, length: float, angle: float, opacity: float) -> void:
	var direction := Vector2.from_angle(angle)
	var width := direction.orthogonal()
	var head := at + direction * length * 0.34
	var tail := at - direction * length * 0.50
	var feather := at - direction * length * 0.26
	draw_line(tail, head, Color(GOLD, opacity * 0.24), maxf(2.0, length * 0.107), true)
	draw_line(tail, head, Color(GOLD, opacity), maxf(1.5, length * 0.037), true)
	draw_line(feather, head, Color("#fffaf0", opacity), maxf(1.0, length * 0.014), true)
	for side in [-1.0, 1.0]:
		draw_line(head, head - direction * length * 0.23 + side * width * length * 0.10, Color(GOLD, opacity), maxf(1.5, length * 0.024), true)
		draw_line(feather, tail + side * width * length * 0.10, Color(GOLD, opacity * 0.77), 1.5, true)


func _clash_burst(center: Vector2, span: float, life: float, alpha: float) -> void:
	if life < 0.0 or life >= 1.0:
		return
	var energy := (1.0 - life) * alpha
	var core := energy * (1.0 - smoothstep(0.0, 0.32, life))
	_gleam(center, span * (0.19 + 0.34 * life), GOLD.lerp(ICE, 0.40), energy * 1.6)
	draw_circle(center, span * (0.032 + life * 0.04), Color("#fffae8", core * 0.87), true, -1.0, true)
	# Interleaved blue and gold lightning forks leave a jagged, local burst
	# rather than flooding the whole screen with a bright luminance change.
	if core > 0.001:
		for fork in 10:
			var direction := Vector2.from_angle(TAU * fork / 10.0 + 0.14)
			var branch := direction.orthogonal()
			var length := span * (0.15 + life * 0.28 + float(fork % 3) * 0.033)
			var tips := PackedVector2Array([center, center + direction * length * 0.36 + branch * length * 0.15,
				center + direction * length * 0.63 - branch * length * 0.085, center + direction * length])
			draw_polyline(tips, Color(GOLD if fork % 2 == 0 else ICE, core * 0.75), 5.8, true)
			draw_polyline(tips, Color("#fff8de", core * 0.91), 2.2, true)
	for idx in 3:
		var p := clampf(life * (1.1 + idx * 0.18), 0.0, 1.0)
		var radius := span * (0.05 + p * (0.39 - idx * 0.08))
		draw_arc(center, radius, -2.92 + idx * 0.62, 2.96 + idx * 0.34, 40,
			Color(ICE if idx == 1 else GOLD, energy * (0.68 - idx * 0.12)), 1.5 + idx * 0.47, true)
	for idx in 25:
		var dir := Vector2.from_angle(TAU * idx / 25.0 + (idx % 3) * 0.073)
		var travel := span * (0.08 + life * (0.22 + float(idx % 6) * 0.042))
		var ray := span * (0.026 + (5 - idx % 5) * 0.007) * (1.0 - life * 0.47)
		var pos := center + dir * travel
		draw_line(pos - dir * ray, pos + dir * ray * 0.52,
			Color(ICE if idx % 2 == 0 else GOLD, energy * 0.82), 1.4 + float(idx % 3) * 0.7, true)


func _splash(area: Rect2, opacity: float) -> void:
	if opacity < 0.003:
		return
	var pane := area.grow(-2.0)
	if key_art != null:
		var art_size := key_art.get_size()
		var fit := minf(pane.size.x / art_size.x, pane.size.y / art_size.y)
		var dimensions := art_size * fit
		pane = Rect2(area.get_center() - dimensions * 0.5, dimensions)
	draw_rect(area, Color(INK, opacity * 0.68))
	draw_rect(pane, Color(INK, opacity))
	if key_art != null:
		if opacity > 0.2 and not _vn_art_seen:
			_vn_art_seen = true
			VnArchive.note_art("love_beyond", ART_PATH, "Episode 0 · The clash")
		_window(pane.grow(-3.0), key_art, opacity)
	else:
		var left := Rect2(pane.position, Vector2(pane.size.x * 0.5, pane.size.y))
		var right := Rect2(pane.get_center().x, pane.position.y, left.size.x, left.size.y)
		draw_rect(left, Color(ICE.darkened(0.79), opacity))
		draw_rect(right, Color(GOLD.darkened(0.79), opacity))
		_window(left.grow(-7.0), fallback_art[0], opacity)
		_window(right.grow(-7.0), fallback_art[1], opacity, true)
		var at := pane.get_center()
		draw_line(Vector2(at.x + 9, pane.position.y), Vector2(at.x - 9, pane.end.y), Color(GOLD, opacity * 0.91), 2.0, true)
	draw_rect(pane, Color(GOLD, opacity * 0.48), false, 1.6)
	Frame.paint(self, pane, opacity)


func _draw() -> void:
	if not is_instance_valid(skip) or size.x < 1.0:
		return
	var area := _scene_area()
	var middle := area.get_center()
	var span := minf(area.size.x * 0.45, area.size.y * 0.71)
	var alpha := 1.0 if reduced_motion else minf(smoothstep(0.0, 0.15, elapsed), 1.0 - smoothstep(3.76, LENGTH, elapsed))
	draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.96 * alpha))
	_cover(area, STORM, 0.82 * alpha)
	draw_rect(area, Color(ICE, 0.40 * alpha), false, 1.0)

	if reduced_motion:
		if elapsed < 2.72:
			_splash(area, alpha)
		else:
			_actor(ASMO_IDLE, middle - Vector2(area.size.x * 0.27, 0.0), span, false, alpha)
			_actor(HANIEL_IDLE, middle + Vector2(area.size.x * 0.27, 0.0), span, true, alpha)
		return

	var stage := middle + Vector2.DOWN * span * 0.09
	var push := smoothstep(1.57, 1.91, elapsed) * (1.0 - smoothstep(2.04, 2.46, elapsed))
	var recoil := smoothstep(IMPACT, IMPACT + 0.13, elapsed) * (1.0 - smoothstep(2.34, 3.02, elapsed))
	var nudge := span * (push * 0.17 - recoil * 0.23)
	var lead := stage - Vector2(area.size.x * 0.27 - nudge, 0.0)
	var rival := stage + Vector2(area.size.x * 0.27 - nudge, 0.0)
	var charging := smoothstep(0.18, 1.55, elapsed) * (1.0 - smoothstep(2.02, 2.72, elapsed))
	var casting := elapsed >= 1.34 and elapsed < 2.32
	var ice_from := lead + Vector2(span * 0.32, -span * 0.032)
	var gold_from := rival - Vector2(span * 0.40, span * 0.072)
	var contact := (ice_from + gold_from) * 0.5
	_gleam(ice_from, span * 0.36, ICE, charging * alpha)
	_gleam(gold_from, span * 0.36, GOLD, charging * alpha)
	_actor(ASMO_CAST if casting else ASMO_IDLE, lead, span, false, alpha)
	_actor(HANIEL_CAST if casting else HANIEL_IDLE, rival, span, true, alpha)

	var travel := smoothstep(RELEASE, IMPACT, elapsed)
	var flight_alpha := smoothstep(1.22, 1.51, elapsed) * (1.0 - smoothstep(IMPACT - 0.02, IMPACT + 0.16, elapsed)) * alpha
	if flight_alpha > 0.001:
		var ice_at := ice_from.lerp(contact - Vector2.RIGHT * span * 0.12, travel)
		var arrow_at := gold_from.lerp(contact + Vector2.RIGHT * span * 0.107, travel)
		for j in [3, 2, 1]:
			if travel > 0.08:
				var ghost := Vector2.RIGHT * span * float(j) * 0.062
				_spear(ice_at - ghost, span * 0.40, 0.0, flight_alpha * 0.15 / float(j))
				_arrow(arrow_at + ghost, span * 0.39, PI, flight_alpha * 0.14 / float(j))
		_spear(ice_at, span * 0.45, 0.0, flight_alpha)
		_arrow(arrow_at, span * 0.43, PI, flight_alpha)
	for idx in 16:
		var side := -1.0 if idx % 2 == 0 else 1.0
		var origin := ice_from if side < 0.0 else gold_from
		var drift := Vector2.from_angle(idx * 2.4 + elapsed * side) * span * (0.08 + float(idx % 4) * 0.049)
		var pos := origin + drift
		draw_line(pos, pos + drift.orthogonal().normalized() * span * 0.022,
			Color(ICE if side < 0.0 else GOLD, alpha * charging * (0.38 + 0.08 * (idx % 4))), 1.6, true)
	_clash_burst(contact, span, (elapsed - IMPACT) / 0.83, alpha)
	var splash_alpha := smoothstep(0.12, 0.42, elapsed) * (1.0 - smoothstep(1.18, 1.46, elapsed))
	_splash(area, splash_alpha * alpha)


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
