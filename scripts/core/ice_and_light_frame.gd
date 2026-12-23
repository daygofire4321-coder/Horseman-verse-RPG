extends RefCounted
## A paired visual motif: opposed borders in the duel, joined in Eclipse.

const ICE := Color("#80b6ff")
const GOLD := Color("#ffe19a")


static func paint(canvas: Control, bounds: Rect2, opacity: float, together: bool = false) -> void:
	if opacity < 0.001 or minf(bounds.size.x, bounds.size.y) < 16.0:
		return
	var line := minf(bounds.size.x, bounds.size.y) * 0.09
	for i in 2:
		var right := i == 1
		var color := Color(GOLD if right else ICE, opacity * 0.86)
		var edge := 1.0 if right else -1.0
		var x := bounds.end.x if right else bounds.position.x
		for j in 2:
			var vertical := 1.0 if j == 0 else -1.0
			var y := bounds.position.y if j == 0 else bounds.end.y
			var p := Vector2(x - edge * 3.5, y + vertical * 3.5)
			canvas.draw_polyline(PackedVector2Array([p + Vector2(-edge * line, 0.0), p,
				p + Vector2(0.0, vertical * line * 0.46)]), color, 2.1, true)
	# Two fine strokes stop short of each other in the duel. The same marks
	# become one point of light when the pair fire Eclipse at a common target.
	var mid := Vector2(bounds.get_center().x, bounds.end.y - 4.0)
	var gap := 0.0 if together else 5.0
	canvas.draw_line(mid - Vector2(line * 0.62, 0), mid - Vector2(gap, 0), Color(ICE, opacity * 0.84), 1.8, true)
	canvas.draw_line(mid + Vector2(line * 0.62, 0), mid + Vector2(gap, 0), Color(GOLD, opacity * 0.84), 1.8, true)
	if together:
		canvas.draw_circle(mid, 2.7, Color("#fff8dd", opacity), true, -1.0, true)
