extends Node2D
## Short pixel-art motion between battlers. No Control, collision or input.

var style: String
var tint: Color
var origin: Vector2
var destination: Vector2
var painted: Texture2D
var salvos := 1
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
	if painted != null:
		var direction := -1.0 if along.x < 0.0 else 1.0
		var dim := painted.get_size()
		var extent := dim * minf(62.0 / dim.x, 46.0 / dim.y)
		for i in range(salvos):
			var skew := 0.0 if salvos == 1 else float(i - 1) * sin(progress * PI) * 15.0
			var tip := center + across * skew - along * float(i) * sin(progress * PI) * 7.0
			draw_set_transform(tip, 0.0, Vector2(direction, 1.0))
			draw_texture_rect(painted, Rect2(-extent * 0.5, extent), false, Color(1.0, 1.0, 1.0, 0.75))
		draw_set_transform(Vector2.ZERO)
	var bright := Color.WHITE.lerp(tint, 0.27)
	var shadow := Color("#151321").lerp(tint, 0.19)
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
	if style in ["ember", "crimson", "heal", "mercy", "grace", "ward"]:
		var fire := style in ["ember", "crimson"]
		var length := minf(40.0 if fire else 29.0, delta.length() * progress)
		for i in range(2 if fire else 3):
			var thread := PackedVector2Array()
			for step in range(10):
				var u := float(step) / 9.0
				var weave := sin(u * 6.5 - progress * 13.0 + float(i) * TAU / 3.0)
				thread.append((center - along * u * length + across * weave * u * (13.0 if fire else 8.0)).round())
			draw_polyline(thread, Color(shadow, 0.83), 7.0 if fire else 3.0)
			draw_polyline(thread, Color(tint if fire or i != 1 else bright, 0.87), 3.0 if fire else 2.0)
		var head := [center + along * 11.0, center + across * 6.0,
			center - along * 9.0, center - across * 6.0]
		draw_colored_polygon(PackedVector2Array(head), tint)
		draw_line(center - along * 5.0, center + along * 7.0, bright, 3.0)
		for i in range(6):
			var u := float(i + 1) / 7.0
			var dot := (center - along * u * length + across * sin(u * 10.0 + progress * 15.0) * 14.0 * u).round()
			draw_rect(Rect2(dot, Vector2.ONE * float(2 + i % 2)), Color(bright if i % 2 == 0 else tint, 1.0 - u * 0.65))
		return
	if style in ["grit", "smoke"]:
		for i in range(9):
			var u := float(i) / 9.0
			var dot := (center - along * minf(u * 34.0, delta.length() * progress) + across * sin(i * 2.4 + progress * 9.0) * u * 15.0).round()
			var r := float(3 + i % 3)
			draw_rect(Rect2(dot - Vector2.ONE * r, Vector2.ONE * r * 2.0), Color(shadow, 0.9 - u * 0.63))
			draw_rect(Rect2(dot - Vector2.ONE * (r - 1.0), Vector2.ONE * r), Color(tint, 0.82 - u * 0.56))
		return
	var tail := center - along * minf(streak, delta.length() * progress)
	draw_line(tail, center, shadow, 5.0)
	draw_line(tail, center, tint, 2.0)
	if style in ["piercing_arrow", "ice_lance", "quick_sling", "ricochet"]:
		var span := minf(streak * 0.92, delta.length() * progress)
		for i in [-1.0, 1.0]:
			var s: float = i * (7.0 if style == "piercing_arrow" else 5.0)
			draw_line(center - along * span + across * s * 1.9, center - along * 3.0 + across * s, Color(tint, 0.70), 2.0)
	if style == "ice_lance":
		draw_colored_polygon(PackedVector2Array([center + along * 15.0, center - along * 7.0 + across * 7.0,
			center - along * 22.0, center - along * 8.0 - across * 6.0]), shadow)
		draw_colored_polygon(PackedVector2Array([center + along * 14.0, center - along * 19.0, center - along * 7.0 + across * 5.0]), tint)
		draw_line(center - along * 18.0, center + along * 13.0, bright, 2.0)
	elif style in ["arrow", "piercing_arrow"]:
		draw_line(center - along * 15.0 + across * 4.0, center - along * 21.0, tint, 2)
		draw_line(center - along * 15.0 - across * 4.0, center - along * 21.0, tint, 2)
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
