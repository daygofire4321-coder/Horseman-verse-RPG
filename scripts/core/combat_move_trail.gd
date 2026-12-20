extends Node2D
## Short pixel-art motion between battlers. No Control, collision or input.

var style: String
var tint: Color
var origin: Vector2
var destination: Vector2
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()

func _draw() -> void:
	var delta := destination - origin
	var along := delta.normalized()
	var across := along.orthogonal()
	var bow := 0.0
	match style:
		"sling", "ricochet": bow = 19.0
		"ember", "grit": bow = 11.0
		"heal", "mercy", "grace", "ward", "smoke": bow = 15.0
	var center := (origin.lerp(destination, progress) + Vector2(0.0, -bow * sin(progress * PI))).round()
	var bright := Color.WHITE.lerp(tint, 0.27)
	var shadow := tint.darkened(0.67)
	var streak := 22.0
	match style:
		"piercing_arrow", "ice_lance": streak = 38.0
		"arrow": streak = 28.0
		"sling", "ricochet": streak = 16.0
		"quick_sling": streak = 31.0
		"ember", "grit", "smoke", "crimson": streak = 14.0
		"heal", "mercy", "grace", "ward": streak = 11.0
	if style == "duel_dash":
		for i in range(-1, 2):
			var offset := across * float(i) * 6.0
			var run := minf(29.0 - absf(float(i)) * 8.0, delta.length() * progress)
			draw_line(center + offset - along * run, center + offset, Color(tint, 0.60), 2.0)
		return
	if style in ["ember", "grit", "smoke", "crimson", "heal", "mercy", "grace", "ward"]:
		for i in range(7):
			var fade := 1.0 - float(i) / 8.0
			var pixel := (center - along * (float(i) * 4.0) + across * (float(i % 3) - 1.0) * float(i + 2)).round()
			var width := 2.0 + float((i + 1) % 3)
			draw_rect(Rect2(pixel - Vector2.ONE * width, Vector2.ONE * width * 2.0), Color(shadow, fade))
			draw_rect(Rect2(pixel - Vector2(width, width + 1.0), Vector2.ONE * width), Color(bright if i < 2 else tint, fade))
		return
	var tail := center - along * minf(streak, delta.length() * progress)
	draw_line(tail, center, shadow, 5.0)
	draw_line(tail, center, tint, 2.0)
	if style in ["arrow", "piercing_arrow", "ice_lance"]:
		draw_colored_polygon(PackedVector2Array([center + along * 6.0, center - along * 5.0 + across * 5.0, center - along * 5.0 - across * 5.0]), bright)
	elif style in ["sling", "quick_sling", "ricochet"]:
		draw_rect(Rect2(center - Vector2(4, 3), Vector2(8, 7)), shadow)
		draw_rect(Rect2(center - Vector2(3, 2), Vector2(5, 4)), bright)
	else:
		draw_rect(Rect2(center - Vector2(2, 2), Vector2(5, 5)), tint)

static func duration(style: String) -> float:
	match style:
		"duel_dash", "quick_sling", "piercing_arrow": return 0.085
		"arrow", "sling", "ricochet", "ember", "ice_lance", "grit", "crimson": return 0.145
		"heal", "mercy", "grace", "ward", "smoke": return 0.18
	return 0.0
