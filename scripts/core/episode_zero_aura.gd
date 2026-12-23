extends Node2D
## A small, non-interactive form marker. Drawn around the fighter's feet.
var tint := Color("#c4b7ff")
var phase := 0.0
var extent := Vector2(108.0, 105.0)
var reduced := false


func fit(bounds: Vector2) -> void:
	extent = bounds
	position = bounds * Vector2(0.5, 0.82)
	queue_redraw()


func _ready() -> void:
	reduced = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	set_process(not reduced)


func _process(delta: float) -> void:
	phase = fposmod(phase + delta * 2.0, TAU)
	queue_redraw()


func _draw() -> void:
	var radius := clampf(extent.x * 0.30, 13.0, 43.0)
	var pulse := 0.83 + sin(phase) * 0.17 if not reduced else 0.83
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.25))
	draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 32, Color(tint, 0.12 * pulse), 7.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(tint, 0.6 * pulse), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in range(3):
		var offset := float(i - 1) * radius * 0.57
		var lift := sin(phase * 2.0 + float(i) * 1.7) * 4.0 if not reduced else 0.0
		var spark := Vector2(offset, -6.0 - lift)
		draw_line(spark - Vector2(0.0, 2.5), spark + Vector2(0.0, 2.5), Color(tint, 0.62 * pulse), 1.4, true)
