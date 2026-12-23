extends Node2D
## Pixel-snapped, deterministic layered VFX. Local coordinates are intentionally
## small: the same choreography fits the desktop and phone battle formations.

var glyph: String
var detail: String
var tint: Color
var core: Color
var dark: Color
var windup := false
var facing := 1.0
var reduced := false
var motion := 0.0:
	set(value):
		motion = value
		queue_redraw()

const ICE := ["ice", "ice_lance", "ice_ward"]
const FIRE := ["ember", "crimson"]
const HOLY := ["heal", "mercy", "grace", "ward"]
const GRAVITY := ["gravity", "dread"]
const ARC := ["scythe", "judgment", "restraint", "knife", "hammer", "heavy", "duel_dash", "claw"]
const SHOT := ["arrow", "piercing_arrow", "sling", "quick_sling", "ricochet"]
const DUST := ["smoke", "grit", "charge"]

func configure(style: String, color: Color) -> void:
	glyph = style
	tint = color
	core = Color.WHITE.lerp(color, 0.24)
	dark = Color("#151424").lerp(color, 0.15)
	reduced = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))

func _family() -> String:
	if glyph in ICE: return "ice"
	if glyph in FIRE: return "fire"
	if glyph in HOLY: return "holy"
	if glyph in GRAVITY: return "gravity"
	if glyph in ARC: return "arc"
	if glyph in SHOT: return "shot"
	if glyph in DUST: return "dust"
	return "stance"

func _poly(points: Array, color: Color) -> void:
	var snapped := PackedVector2Array()
	for p: Vector2 in points:
		var pixel := p.round()
		if snapped.is_empty() or snapped[-1] != pixel:
			snapped.append(pixel)
	if snapped.size() > 2 and snapped[0] == snapped[-1]:
		snapped.resize(snapped.size() - 1)
	# At the very first or last step some tapered tips collapse onto the
	# next pixel. Do not hand a zero-area or crossed outline to the renderer.
	if snapped.size() >= 3 and not Geometry2D.triangulate_polygon(snapped).is_empty():
		draw_colored_polygon(snapped, color)

func _star(p: Vector2, r: float, color: Color, stretch: float = 1.0) -> void:
	if r < 1.5:
		return
	var x := Vector2(r, 0)
	var y := Vector2(0, r * stretch)
	var c := r * 0.19
	_poly([p - y, p + Vector2(c, -c), p + x, p + Vector2(c, c), p + y,
		p + Vector2(-c, c), p - x, p + Vector2(-c, -c)], color)

func _ellipse(p: Vector2, rx: float, ry: float, a: float, sweep: float, color: Color, width: float) -> void:
	if absf(sweep) < 0.03:
		return
	var pts := PackedVector2Array()
	for i in range(25):
		var angle := a + sweep * float(i) / 24.0
		pts.append((p + Vector2(cos(angle) * rx, sin(angle) * ry)).round())
	draw_polyline(pts, color, width)

func _shards(p: Vector2, t: float, count: int, spread: float, lift: float, color: Color) -> void:
	for i in range(count):
		var a := float(i) * 2.39996
		var dist := (0.42 + float((i * 7) % 13) / 22.0) * spread
		var d := Vector2.from_angle(a)
		var travel := 1.0 - pow(1.0 - t, 2.3)
		var pos := (p + d * (5.0 + travel * dist) - Vector2(0, t * lift)).round()
		var shape := (2.0 + float(i % 4)) * (1.0 - 0.71 * t)
		var alpha := 1.0 - smoothstep(0.44, 1.0, t)
		_star(pos, shape + 1.0, Color(dark, alpha))
		_star(pos, shape, Color(core if i % 3 == 0 else color, alpha), 1.4)

func _ice(p: Vector2, t: float) -> void:
	var shield := glyph == "ice_ward"
	var lance := glyph == "ice_lance"
	var size_factor := 1.16 if lance or detail == "ice_aegis" else 1.0
	var cracking := smoothstep(0.46, 0.94, t)
	if shield:
		var radius := 22.0 + t * 14.0
		var dome := p + Vector2(0, 24)
		var outline := PackedVector2Array()
		for i in range(8):
			var a := PI + float(i) / 7.0 * PI
			outline.append((dome + Vector2(cos(a) * radius, sin(a) * radius * 1.65)).round())
		draw_colored_polygon(outline, Color(tint, 0.12))
		draw_polyline(outline, dark, 8)
		draw_polyline(outline, tint, 3)
		draw_line(outline[2], (dome + Vector2(0, -22)).round(), core, 2)
		draw_line(outline[5], (dome + Vector2(0, -22)).round(), core, 2)
		draw_line((dome + Vector2(0, -22)).round(), (dome + Vector2(0, 6)).round(), tint, 2)
		_ellipse(dome, radius * 1.1, 7.0 + t * 4.5, 0, TAU, tint, 2)
		for i in range(1, 7, 2):
			_star(outline[i], 4.0 + sin(t * PI) * 3.0, core)
		_shards(p, t, 7, 47.0, 9.0, tint)
		return
	var fissure := PackedVector2Array([p + Vector2(-52, 28), p + Vector2(-22, 22),
		p + Vector2(-10, 29), p + Vector2(12, 19), p + Vector2(23, 22), p + Vector2(50, 14)])
	draw_polyline(fissure, dark, 5)
	draw_polyline(fissure, Color(tint, 0.85 - 0.65 * t), 2)
	for i in range(7):
		var lane := float(i - 3)
		var emerge := smoothstep(0.0, 0.34, clampf(t * 1.6 + 0.21 - absf(lane) * 0.060, 0, 1))
		var base := p + Vector2(lane * 11.5, 22.0 + absf(lane) * 2.2)
		var top := base + Vector2(lane * 5.2, -emerge * (61.0 - absf(lane) * 9.0) * size_factor)
		top += Vector2(lane * 2.2 * cracking, cracking * 10.0)
		var a := base + Vector2(-8, 2)
		var b := base + Vector2(9, 0)
		var split := base.lerp(top, 0.40) + Vector2(2, 1)
		_poly([top, a, base + Vector2(0, 6), b], dark)
		_poly([top, a + Vector2(2, -1), split], Color("#25334f").lerp(tint, 0.16))
		_poly([top, split, b - Vector2(2, 1)], tint.darkened(0.48))
		draw_line(top.round(), (b - Vector2(2, 1)).round(), tint, 2.0)
		if i % 2 == 1:
			draw_line(top.round(), top.lerp(split, 0.77).round(), core, 2.0)
	_shards(p, t, 13 if lance else 8, 60.0, 11.0, tint)

func _fire(p: Vector2, t: float) -> void:
	var seal := detail == "crimson_seal"
	var width := 27.0 + t * 22.0
	var hot := tint.lerp(Color("#ffbc64"), 0.42) if glyph == "ember" else tint.lerp(Color("#ff90ab"), 0.22)
	var base := p + Vector2(0, 23)
	_ellipse(base, width, width * 0.27, 0, TAU, Color(dark, 0.82), 6.0)
	_ellipse(base, width, width * 0.27, PI * t, TAU * (0.98 if seal else 0.73), Color(tint, 0.80), 2.0)
	if glyph == "ember":
		var whip_end := base + Vector2(facing * (7.0 + 38.0 * t), -17.0 - 25.0 * sin(t * PI))
		var whip := PackedVector2Array([base - Vector2(facing * 38.0, 4), base - Vector2(facing * 19.0, 15),
			base + Vector2(facing * 5.0, -13), whip_end])
		draw_polyline(whip, dark, 8)
		draw_polyline(whip, hot, 3)
	if seal:
		_ellipse(base, width * 0.69, width * 0.16, 0, TAU, tint, 2.0)
		for i in range(6):
			var a := TAU * float(i) / 6.0
			_star(base + Vector2(cos(a) * width, sin(a) * width * 0.27), 4, hot)
	for i in range(7):
		var lane := float(i - 3)
		var q := clampf(t * 1.32 + 0.18 - absf(lane) * 0.038, 0.0, 1.0)
		var peak := sin(q * PI) * (64.0 - absf(lane) * 10.5)
		if peak < 3.0:
			continue
		var foot := base + Vector2(lane * 10.5, -absf(lane) * 1.8)
		var tip := foot + Vector2(sin(q * 9.0 + float(i)) * (7.0 + absf(lane) * 2.0), -peak)
		var shoulder := foot.lerp(tip, 0.57) + Vector2(-8, 4)
		_poly([foot + Vector2(-10, 1), shoulder, tip, foot.lerp(tip, 0.47) + Vector2(9, -3), foot + Vector2(9, 2)], dark)
		_poly([foot + Vector2(-7, 0), shoulder + Vector2(4, 1), tip, foot.lerp(tip, 0.38) + Vector2(6, -4), foot + Vector2(6, 1)], tint)
		_poly([foot + Vector2(-4, 0), foot.lerp(tip, 0.72), foot + Vector2(4, 1)], hot)
	_shards(p, t, 16, 52.0, 41.0, hot)

func _holy(p: Vector2, t: float) -> void:
	if glyph == "ward":
		var r := 22.0 + 13.0 * smoothstep(0.0, 0.42, t)
		var shape := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, -r * 0.63),
			p + Vector2(r * 0.79, r * 0.36), p + Vector2(0, r * 0.81),
			p + Vector2(-r * 0.79, r * 0.36), p + Vector2(-r, -r * 0.63), p + Vector2(0, -r)])
		draw_colored_polygon(shape.slice(0, 6), Color(tint, 0.11))
		draw_polyline(shape, dark, 7)
		draw_polyline(shape, tint, 3)
		_ellipse(p + Vector2(0, 23), r * 1.38, r * 0.29, PI * t, TAU * 0.78, core, 2)
		_star(p + Vector2(0, -4), 7 + 9 * sin(t * PI), core, 1.5)
	else:
		var r := 19.0 + t * (35.0 if glyph == "mercy" else 22.0)
		_ellipse(p + Vector2(0, 23), r, r * 0.29, t * 3.4, TAU * 0.85, tint, 2.0)
		_ellipse(p + Vector2(0, 22 - t * 33), r * 0.75, r * 0.21, -t * 3.4, TAU * 0.67, core, 2)
		if glyph == "mercy":
			for side: float in [-1.0, 1.0]:
				var open := 12.0 + t * 28.0
				var wing := PackedVector2Array([p + Vector2(0, 14), p + Vector2(side * open * 0.46, 1 - 13 * t),
					p + Vector2(side * open, -13 - 19 * t), p + Vector2(side * open * 0.70, -7 - 16 * t)])
				draw_polyline(wing, Color(tint, 0.36), 8)
				draw_polyline(wing, core, 2)
		elif glyph == "grace":
			var down := p + Vector2(0, lerpf(-35.0, 16.0, t))
			draw_line(down, down + Vector2(0, -31.0 * (1.0 - t)), Color(tint, 0.74), 3)
			_star(down, 8.0, core, 1.7)
		for i in range(9):
			var a := float(i) * TAU / 9.0 + t * 2.8
			var at := p + Vector2(cos(a) * (12.0 + t * 24.0), sin(a) * 10.0 + 14.0 - t * (29.0 + float(i % 3) * 11.0))
			_star(at, 4.0 + float(i % 3), core if i % 2 == 0 else tint, 1.5)

func _gravity(p: Vector2, t: float) -> void:
	var tight := 1.0 - smoothstep(0.02, 0.77, t) * 0.67
	var center := p + Vector2(0, 7 if glyph == "dread" else 15)
	for i in range(3):
		var r := (52.0 - float(i) * 11.0) * tight
		_ellipse(center - Vector2(0, i * 6), r, r * 0.51, -t * (2.5 + i), TAU * 0.81, dark, 8)
		_ellipse(center - Vector2(0, i * 6), r, r * 0.51, -t * (2.5 + i), TAU * 0.81, tint if i % 2 == 0 else core, 2)
	for i in range(9):
		var a := float(i) * 2.39996 + t * 1.2
		var at := center + Vector2(cos(a) * 48.0, sin(a) * 25.0 - float(i % 4) * 10.0) * tight
		var inward := at.lerp(center, 0.27)
		draw_line(at.round(), inward.round(), tint.darkened(0.38), 2.0)
		_star(at, 4.0 - t * 2.0, core)
	if glyph == "gravity":
		_star(center, 7.0 + 7.0 * sin(t * PI), core, 3.0)
	else:
		for s: float in [-1.0, 1.0]:
			var claw := center + Vector2(s * 28.0 * tight, -18.0)
			_poly([claw + Vector2(s * 8.0, 16), claw - Vector2(0, 17), claw + Vector2(-s * 14.0, -13),
				claw + Vector2(-s * 4.0, -4), claw], tint)

func _cut(p: Vector2, t: float) -> void:
	var hammer := glyph in ["hammer", "heavy"]
	var big := glyph in ["heavy", "judgment"]
	var radius := 54.0 if big else (28.0 if glyph == "knife" else 42.0)
	var crescents := 3 if glyph == "claw" else (2 if glyph in ["judgment", "restraint"] else 1)
	for cut in range(crescents):
		var center := p + Vector2(facing * (float(cut) * 8.0 - 3.0), -7.0 + float(cut) * 8.0)
		var phase := clampf(t * 1.8 + 0.38 - float(cut) * 0.12, 0.30, 1.3)
		var extent := 1.65 if glyph in ["knife", "claw"] else 2.48
		var start := -2.6 + phase * extent - minf(phase, 0.69) * extent + float(cut) * 0.44
		var stop := -2.6 + phase * extent + float(cut) * 0.44
		var points: Array = []
		var inner: Array = []
		for i in range(13):
			var u := float(i) / 12.0
			var a := lerpf(start, stop, u)
			var d := Vector2(cos(a) * facing, sin(a) * (1.02 if hammer else 0.79))
			points.append(center + d * radius)
			inner.push_front(center + d * (radius - (4.0 + (12.0 if big else 8.0) * sin(u * PI)) * sin(u * PI)))
		_poly(points + inner, tint if cut == 0 else tint.darkened(0.34))
		var line := PackedVector2Array()
		for i in range(5, points.size()):
			line.append((points[i] as Vector2).round())
		draw_polyline(line, core, 2.0)
	if hammer:
		var floor_point := p + Vector2(0, 24)
		_ellipse(floor_point, 14.0 + t * 47.0, 5.0 + t * 14.0, 0, TAU, Color(tint, 0.9 - 0.65 * t), 2.0)
		for i in range(5):
			var u := float(i) / 4.0
			var edge := floor_point + Vector2((u - 0.5) * (40.0 + 72.0 * t), 18.0 - absf(u - 0.5) * 20.0)
			draw_polyline(PackedVector2Array([floor_point, floor_point.lerp(edge, 0.56) + Vector2(4, -3), edge]), dark, 3)
	_shards(p, t, 14 if big else 9, 68.0 if big else 48.0, 4.0, tint)

func _shot(p: Vector2, t: float) -> void:
	var bow := glyph in ["arrow", "piercing_arrow"]
	var long := glyph in ["piercing_arrow", "quick_sling"]
	var r := 8.0 + t * (44.0 if long else 31.0)
	_ellipse(p, r * (0.55 if bow else 1.0), r, PI * t, TAU * (0.86 if bow else 0.94), tint, 2.0)
	if bow:
		var vector := Vector2(facing, -0.21)
		_poly([p + vector * 17.0, p - vector * (25.0 if long else 17.0), p + Vector2(-facing * 9.0, -4.0)], core)
	if glyph == "ricochet":
		_ellipse(p, r * 0.54, r * 0.81, -t * 3.0, TAU * 0.65, core, 2)
	_star(p, (14.0 if long else 9.0) * (1.0 - t * 0.73), core, 1.3 if bow else 0.7)
	_shards(p, t, 11 if long else 7, 51.0 if long else 35.0, 8.0, tint)

func _dust(p: Vector2, t: float) -> void:
	var ground := p + Vector2(0, 22)
	var radius := 16.0 + t * 40.0
	var smoke := glyph == "smoke"
	for i in range(9):
		var u := float(i) * TAU / 9.0
		var at := ground + Vector2(cos(u) * radius, sin(u) * 10.0 - t * (13.0 + float(i % 4) * 5.0))
		var r := (5.0 + float(i % 4) * 2.0) * (0.72 + t * 0.62)
		_poly([at + Vector2(-r, 1), at + Vector2(-r * 0.44, -r * 0.72), at + Vector2(r * 0.36, -r),
			at + Vector2(r, -r * 0.2), at + Vector2(r * 0.82, r * 0.52), at + Vector2(-r * 0.51, r)], Color(dark, 0.83))
		_poly([at + Vector2(-r * 0.42, -r * 0.65), at + Vector2(r * 0.35, -r * 0.90),
			at + Vector2(r * 0.80, -r * 0.35), at + Vector2(-r * 0.12, 0)], Color(tint, 0.51 if smoke else 0.82))
	if not smoke:
		_ellipse(ground, radius, radius * 0.23, 0, TAU, Color(tint, 0.7), 2)
		_shards(p, t, 12, 50, 15, tint)

func _stance(p: Vector2, t: float) -> void:
	if glyph == "impact":
		_star(p, 22.0 * (1.0 - t * 0.83), tint, 0.62)
		_star(p, 12.0 * (1.0 - t * 0.83), core, 0.82)
		_shards(p, t, 9, 39, 5, tint)
		return
	var spread := lerpf(34.0, 17.0, t) if glyph == "brace" else lerpf(18.0, 40.0, t)
	for s: float in [-1.0, 1.0]:
		var axis := p + Vector2(s * spread, 0)
		var points := PackedVector2Array([axis + Vector2(s * 9.0, -17), axis, axis + Vector2(s * 9.0, 17)])
		draw_polyline(points, dark, 7.0)
		draw_polyline(points, tint, 3.0)
		_star(axis, 4.0, core)

func _anticipation(t: float) -> void:
	var p := Vector2(0, -3)
	match _family():
		"ice", "fire", "gravity", "holy":
			var r := lerpf(31.0, 10.0, t)
			_ellipse(p, r, r * 0.63, t * 2.6, TAU * 0.75, Color(dark, 0.86), 6)
			_ellipse(p, r, r * 0.63, t * 2.6, TAU * 0.75, tint, 2)
			for i in range(5):
				var a := TAU * float(i) / 5.0 + t * 2.6
				_star(p + Vector2(cos(a) * r, sin(a) * r * 0.67), 3.0 + t * 2.0, core)
		"shot":
			var pull := p + Vector2(-facing * 22.0 * t, 0)
			if glyph in ["arrow", "piercing_arrow"]:
				draw_polyline(PackedVector2Array([p + Vector2(4.0 * facing, -22), pull, p + Vector2(4.0 * facing, 21)]), tint, 2)
			else:
				_ellipse(pull, 15, 10, t * TAU, TAU * 0.68, tint, 2)
			_star(pull, 6.0, core)
		_:
			for i in range(3):
				var a := p + Vector2(-facing * (13.0 + float(i) * 8.0), 13.0 + float(i) * 4.0)
				draw_line(a, a + Vector2(-facing * 10.0 * t, 2), Color(tint, 0.70), 2)

func _draw() -> void:
	if windup:
		if not reduced:
			_anticipation(motion)
		return
	var t := 0.30 if reduced else clampf(motion, 0.04, 1.0)
	var p := Vector2(0, -4)
	match _family():
		"ice": _ice(p, t)
		"fire": _fire(p, t)
		"holy": _holy(p, t)
		"gravity": _gravity(p, t)
		"arc": _cut(p, t)
		"shot": _shot(p, t)
		"dust": _dust(p, t)
		_: _stance(p, t)
