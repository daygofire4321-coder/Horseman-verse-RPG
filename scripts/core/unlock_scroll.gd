extends CanvasLayer
const Audio := preload("res://scripts/core/combat_audio.gd")
## One quiet non-interactive announcement at a time. No save state lives here.
const ART_PATH := "res://assets/ui/unlock_scroll.webp"
const BLADES_ART_PATH := "res://assets/ui/blades_unlock_scroll.webp"
const PAPER_INK := Color("#392920")
const TITLE_INK := Color("#714831")
const DISPLAY_TIME := 2.65

var pending: Array[Dictionary] = []
var current: Dictionary = {}
var card: Control
var paper: TextureRect
var fallback: Panel
var lettering: Control
var caption: Label
var unlocked_name: Label
var dwell: Timer
var art: Texture2D
var love_art: Texture2D
var blades_art: Texture2D
var entrance: Tween


func _ready() -> void:
	name = "UnlockScrollLayer"
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(ART_PATH, "Texture2D"):
		love_art = load(ART_PATH)
	if ResourceLoader.exists(BLADES_ART_PATH, "Texture2D"):
		blades_art = load(BLADES_ART_PATH)
	art = love_art
	card = Control.new()
	card.name = "UnlockScroll"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	fallback = Panel.new()
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f2e5c2")
	style.border_color = Color("#a67850")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.05, 0.025, 0.015, 0.45)
	style.shadow_size = 6
	fallback.add_theme_stylebox_override("panel", style)
	card.add_child(fallback)
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.visible = art == null
	paper = TextureRect.new()
	paper.name = "UnlockParchment"
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.texture = art
	card.add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lettering = Control.new()
	lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lettering)
	caption = _label("UnlockKind", TITLE_INK)
	unlocked_name = _label("UnlockName", PAPER_INK)
	dwell = Timer.new()
	dwell.one_shot = true
	dwell.timeout.connect(_finish_current)
	add_child(dwell)
	get_viewport().size_changed.connect(_fit)
	card.hide()


func _label(id: String, ink: Color) -> Label:
	var node := Label.new()
	node.name = id
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_theme_color_override("font_color", ink)
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lettering.add_child(node)
	return node


func announce(entries: Array[Dictionary]) -> void:
	for entry in entries:
		pending.append(entry.duplicate())
	if current.is_empty():
		_show_next()


func _show_next() -> void:
	if pending.is_empty():
		card.hide()
		return
	current = pending.pop_front()
	# Theme belongs to the individual event, not the currently open campaign:
	# a queued notification is still correct if the player changes campaigns.
	var blades := str(current.get("theme","love_beyond"))=="blades"
	art = blades_art if blades else love_art
	paper.texture = art
	fallback.visible = art == null
	caption.text = str(current["kind"])
	unlocked_name.text = str(current["name"])
	_fit()
	card.show()
	Audio.play_ui(self,"ui_unlock")
	var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	card.modulate.a = 1.0 if reduced else 0.0
	if not reduced:
		entrance = card.create_tween()
		entrance.tween_property(card, "modulate:a", 1.0, 0.11)
	dwell.start(DISPLAY_TIME)


func _finish_current() -> void:
	dwell.stop()
	if entrance != null and entrance.is_valid():
		entrance.kill()
	current = {}
	_show_next()


func _fit() -> void:
	if card == null:
		return
	var viewport := get_viewport().get_visible_rect().size
	var compact := viewport.x < 600.0 or viewport.y < 475.0
	var width := minf(viewport.x - 18.0, 398.0 if compact else 484.0)
	var native_ratio := float(art.get_height()) / maxf(1.0, art.get_width()) if art != null else 0.245
	var height := width * native_ratio
	# Wide phone displays must keep most of the playfield unobstructed.
	var cap := minf(142.0 if compact else 180.0, viewport.y * 0.34)
	if height > cap:
		height = cap
		width = height / native_ratio
	# Leave the chapter title, subtitle and top-edge controls unobscured.
	var header_clearance := 62.0 if viewport.y < 475.0 else 96.0
	card.position = Vector2((viewport.x - width) * 0.5, header_clearance)
	card.size = Vector2(width, height)
	var safe_x := 0.19 if art != null else 0.13
	var safe_top := (0.47 if art==blades_art else 0.43) if art != null else 0.11
	var safe_bottom := (0.79 if art==blades_art else 0.81) if art != null else 0.89
	lettering.position = Vector2(safe_x * width, safe_top * height)
	lettering.size = Vector2(width * (1.0 - safe_x * 2.0), height * (safe_bottom - safe_top))
	var label_split := lettering.size.y * 0.45
	caption.position = Vector2.ZERO
	caption.size = Vector2(lettering.size.x, label_split)
	unlocked_name.position = Vector2(0, label_split)
	unlocked_name.size = Vector2(lettering.size.x, lettering.size.y - label_split)
	_size_text(caption, maxi(10, mini(14, floori(label_split * 0.79))))
	_size_text(unlocked_name, maxi(12, mini(21, floori((lettering.size.y - label_split) * 0.85))))


func _size_text(label: Label, font_size: int) -> void:
	var font := label.get_theme_font("font")
	while font_size > 10 and font.get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > label.size.x - 4.0:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)
