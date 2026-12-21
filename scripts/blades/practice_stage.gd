extends Control
## Decorative combat feedback for the separate, no-save Blades practice drill.
const CALYSTA := preload("res://assets/blades/practice/calysta.png")
const CLOVER := preload("res://assets/blades/practice/clover.png")
var fighter: String
var sprite: Texture2D
var accent: Color
var move: String
var active: bool
var target_present: bool
var elapsed := 0.0
var reduced := false

func setup(who: String, tint: Color, cue: String, charged: bool, target_alive: bool) -> void:
	fighter = who
	sprite = CALYSTA if who == "calysta" else CLOVER
	accent = tint
	move = cue
	active = charged
	target_present = target_alive
	reduced = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	name = "BladesPracticeStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true

func _ready() -> void:
	set_process(not reduced)

func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()

func _draw() -> void:
	if sprite == null:
		return
	var base := size.y * 0.90
	var player := Vector2(size.x * 0.27, base)
	var dummy := Vector2(size.x * 0.74, base)
	var side := minf(size.y * 0.91, size.x * 0.41)
	var step := 0.0 if reduced else sin(elapsed * 3.1)
	var cue := 0.0 if reduced or move.is_empty() else clampf(1.0 - elapsed / 0.59, 0.0, 1.0)
	var hit := sin((1.0 - cue) * PI) if cue > 0.0 else 0.0
	if move == "strike":
		player.x += (dummy.x - player.x) * 0.52 * hit
	if move == "guard":
		player.x -= side * 0.07 * hit
	var border := Color(0.38, 0.38, 0.55, 0.75)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101322"))
	draw_rect(Rect2(Vector2(0, base - 3), Vector2(size.x, size.y - base + 3)), Color("#22253c"))
	draw_line(Vector2(0, base + 1), Vector2(size.x, base + 1), border)
	draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), border, false)
	_shadow(player, side)
	if target_present or (move == "strike" and cue > 0.0):
		_shadow(dummy, side)
		_dummy(dummy + Vector2(side * 0.13 * hit if move == "strike" else 0.0, 0), side,
				cue if move == "strike" and not target_present else 1.0)
	var height := side * (1.0 + step * 0.016 - (hit * 0.08 if move == "guard" else 0.0))
	draw_texture_rect(sprite, Rect2(Vector2(player.x - side * 0.5, base - height + side * 0.014), Vector2(side, height)), false)
	var center := player - Vector2(0, side * 0.43)
	var ring := side * 0.36
	if active or move == "activate" and cue > 0.0:
		var glow := Color(accent, 0.8 if reduced else (0.59 + 0.17 * step))
		var flare := hit * side * 0.10 if move == "activate" else 0.0
		if fighter == "calysta":
			draw_arc(center, ring + flare, 0, TAU, 32, glow, 1.5, true)
			draw_arc(center, ring * 0.87 + flare, -PI * 0.78, -PI * 0.22, 16, glow, 2, true)
		else:
			for index in 3:
				var stagger := float(index) * side * 0.14
				var tail := player - Vector2(side * 0.31, side * 0.17 + stagger)
				draw_polyline(PackedVector2Array([tail, tail + Vector2(-6 - flare, -6), tail + Vector2(2, -14)]), glow, 2, true)
	if hit <= 0.0:
		return
	if move == "strike":
		var spot := dummy - Vector2(side * 0.05, side * 0.40)
		draw_line(spot + Vector2(-side * 0.25, side * 0.15), spot + Vector2(side * 0.16, -side * 0.17), Color(accent, hit), 3, true)
		draw_line(spot - Vector2(0, side * 0.15), spot + Vector2(0, side * 0.13), Color(Color.WHITE, hit * 0.65), 1, true)
	elif move == "guard":
		draw_arc(center, ring, -PI * 0.43, PI * 0.43, 18, Color("#92c6ed"), 2.5, true)

func _shadow(at: Vector2, side: float) -> void:
	var oval := PackedVector2Array()
	for index in 20:
		var angle := TAU * float(index) / 20.0
		oval.append(at + Vector2(cos(angle) * side * 0.31, sin(angle) * side * 0.055))
	draw_colored_polygon(oval, Color(0, 0, 0, 0.5))

func _dummy(at: Vector2, side: float, opacity: float) -> void:
	var post := Rect2(at - Vector2(side * 0.065, side * 0.46), Vector2(side * 0.13, side * 0.46))
	var torso := Rect2(at - Vector2(side * 0.21, side * 0.62), Vector2(side * 0.42, side * 0.32))
	draw_rect(post, Color(Color("#80533f"), opacity))
	draw_rect(torso.grow(2), Color(Color("#674338"), opacity))
	draw_rect(torso, Color(Color("#b98a64"), opacity))
	draw_circle(at - Vector2(0, side * 0.72), side * 0.105, Color(Color("#c4996c"), opacity))
	draw_circle(torso.get_center(), side * 0.078, Color(Color("#674338"), opacity), false, 2.0, true)
