extends RefCounted
## Composes vector effects in stage space. No gameplay state or randomness.
## Each technique builds in two independent voices, then resolves on contact.

static func _ink(c: Color, opacity: float) -> Color:
	return Color(c, clampf(opacity, 0.0, 1.0))

static func _diamond(stage: CanvasItem, center: Vector2, direction: Vector2, width: float, height: float, color: Color) -> void:
	var normal := direction.orthogonal()
	stage.draw_colored_polygon(PackedVector2Array([
		center + direction * height, center + normal * width, center - direction * height * 0.58, center - normal * width,
	]), color)

static func _ellipse(stage: CanvasItem, p: Vector2, r: float, flatten: float, rotation: float, start: float, sweep: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in range(33):
		var theta := start + sweep * i / 32.0
		points.append(p + Vector2(cos(theta), sin(theta) * flatten).rotated(rotation) * r)
	stage.draw_polyline(points, color, width, true)

static func _bolt(stage: CanvasItem, from: Vector2, to: Vector2, width: float, edge: Color, core: Color, opacity: float) -> void:
	if from.distance_squared_to(to) < 1.0 or opacity <= 0.0:
		return
	var dir := (to - from).normalized()
	var normal := dir.orthogonal()
	var distance := from.distance_to(to)
	var thickness := minf(width, distance * 0.22)
	var hull := PackedVector2Array([from])
	for i in range(1, 11):
		var u := i / 11.0
		var envelope := pow(sin(u * PI), 0.83) * pow(u, 0.69)
		hull.append(from.lerp(to, u) + normal * (thickness * (0.73 + sin(u * 21.0) * 0.24) * envelope))
	hull.append(to + dir * thickness * 0.36)
	for i in range(10, 0, -1):
		var u := i / 11.0
		var envelope := pow(sin(u * PI), 0.83) * pow(u, 0.69)
		hull.append(from.lerp(to, u) - normal * (thickness * (0.82 + cos(u * 19.0) * 0.22) * envelope))
	stage.draw_colored_polygon(hull, _ink(edge, opacity * 0.62))
	stage.draw_line(from.lerp(to, 0.28), to, _ink(edge.lerp(core, 0.59), opacity * 0.68), maxf(1.0, thickness * 0.24), true)
	stage.draw_line(from.lerp(to, 0.48), to, _ink(core, opacity), maxf(1.0, thickness * 0.13), true)
	_diamond(stage, to, dir, thickness * 0.32, thickness * 1.28, _ink(core, opacity))

static func _dust(stage: CanvasItem, center: Vector2, span: float, p: float, edge: Color, core: Color, opacity: float, count: int, vertical := 1.0) -> void:
	for i in range(count):
		var angle := float(i) * 2.39996
		var dir := Vector2(cos(angle), sin(angle) * vertical)
		var end := center + dir * span * ((0.08 + 0.44 * p) * (0.61 + i % 6 * 0.11)) + Vector2.DOWN * span * p * p * 0.06
		var length := span * (0.025 + i % 4 * 0.009) * (1.0 - p * 0.72)
		_diamond(stage, end, dir.normalized(), maxf(0.8, length * 0.31), length, _ink(core if i % 3 == 0 else edge, opacity * (1.0 - p)))

static func ground(stage: CanvasItem, p: Vector2, span: float, t: float, c: Color, opacity: float) -> void:
	for i in range(3):
		var radius := span * (0.32 + i * 0.13)
		_ellipse(stage, p, radius, 0.27, 0.0, 0.0, TAU, _ink(c, opacity * (0.11 - i * 0.019)), 1.0)
		if i < 2:
			_ellipse(stage, p, radius, 0.27, 0.0, t * (1.0 if i == 0 else -1.0) + i * 1.8, PI * 0.58, _ink(c, opacity * 0.30), 1.8)

static func render(stage: CanvasItem, id: String, t: float, timing: Array, a: Vector2, b: Vector2,
		pivot: Vector2, span: float, edge: Color, accent: Color, fade: float, low_motion: bool) -> void:
	var hit := float(timing[4])
	var since := t - hit
	var aftermath := clampf(since / 0.83, 0.0, 1.0)
	var live := fade * smoothstep(0.18, 0.37, t) * (1.0 - smoothstep(hit + 0.40, hit + 1.05, t))
	var core := Color("#fffaf0")
	if live < 0.001:
		return
	if low_motion:
		# Only brief static accents; no sweep, zoom, convergence or flashing.
		_ellipse(stage, pivot, span * 0.27, 0.43, 0.0, 0.0, TAU, _ink(edge, live * 0.48), 2.0)
		if since >= 0.0:
			_diamond(stage, pivot, Vector2.UP, span * 0.06, span * 0.13, _ink(accent, live * 0.70))
		return
	match id:
		"eclipse_heaven_hell":
			# Glacial ribs grow in sequence before Haniel pierces their center.
			for i in range(6):
				var sprout := smoothstep(0.46 + i * 0.105, 0.64 + i * 0.105, t)
				var base := a.lerp(pivot, float(i + 1) / 6.0) + Vector2.DOWN * span * (0.26 - i * 0.022)
				if sprout > 0.0:
					var tip := base + Vector2(span * (0.045 + i * 0.007), -span * (0.19 + i * 0.039) * sprout) + Vector2.DOWN * span * aftermath * 0.08
					var root := Vector2(span * (0.04 + i * 0.009), 0)
					var opacity := live * (1.0 - aftermath)
					stage.draw_colored_polygon(PackedVector2Array([base - root, tip, base + root * 1.15]), _ink(edge.darkened(0.64), opacity * 0.82))
					stage.draw_colored_polygon(PackedVector2Array([base, tip, base + root * 1.15]), _ink(edge, opacity * 0.5))
					stage.draw_line(base - root, tip, _ink(core, opacity * 0.66), 1.5, true)
			if t >= 1.28 and since <= 0.27:
				var flight := smoothstep(1.32, hit, t)
				var hand := b + Vector2(span * 0.16, -span * 0.10)
				var tip := hand.lerp(pivot, flight)
				var arrow_opacity := live * (1.0 - smoothstep(hit, hit + 0.27, t))
				for i in range(2):
					_ellipse(stage, tip, span * (0.10 + i * 0.08), 0.49, PI * 0.5, -2.6, 5.2, _ink(accent, arrow_opacity * (0.62 - i * 0.23)), 2.0)
				_bolt(stage, hand.lerp(tip, 0.30), tip, span * 0.085, accent, core, arrow_opacity)
			if since >= 0.0:
				_dust(stage, pivot, span * 1.36, aftermath, edge, accent, live * 0.93, 22)
				_ellipse(stage, pivot + Vector2.DOWN * span * 0.26, span * (0.18 + aftermath * 0.77), 0.31, 0.0, 0.0, TAU, _ink(accent, live * (1.0 - aftermath) * 0.72), 3.0)
		"infernal_conspiracy":
			# Azazel draws a seal inward; Asmodeus drives a narrow flame through it.
			var pull := smoothstep(0.40, 1.29, t)
			var smoke := edge.darkened(0.67)
			for i in range(15):
				var theta := i * 2.39996 + t * 2.8
				var orbit := Vector2(cos(theta), sin(theta) * 0.62) * span * (0.61 - pull * 0.39 + aftermath * 0.42)
				var mote := pivot + orbit + Vector2.UP * span * (0.035 + i % 4 * 0.04)
				stage.draw_circle(mote, span * (0.028 + i % 4 * 0.015), _ink(smoke.lerp(edge, i % 3 * 0.15), live * (0.23 + pull * 0.32) * (1.0 - aftermath)), true)
				if i % 3 == 0:
					_diamond(stage, mote, Vector2.UP, 1.5, span * 0.025, _ink(accent, live * 0.63))
			var seal := span * (0.43 - pull * 0.24 + aftermath * 0.28)
			for i in range(3):
				_ellipse(stage, pivot, seal + span * 0.035 * i, 0.65, -0.36, elapsed_angle(t, i), PI * 1.56, _ink(edge if i != 1 else accent, live * (0.43 + i * 0.13) * (1.0 - aftermath)), 1.9)
			if t >= 1.27 and since < 0.47:
				var fire := smoothstep(1.27, hit, t)
				# The flame crests over Azazel rather than hiding his face.
				var root := a + Vector2(span * 0.10, -span * 0.26)
				var tip := root.lerp(pivot, fire) + Vector2.UP * span * sin(fire * PI) * 0.12
				var strength := live * (1.0 - smoothstep(hit + 0.04, hit + 0.46, t))
				_bolt(stage, root, tip, span * 0.15, edge, accent, strength)
				_bolt(stage, root.lerp(tip, 0.46), tip, span * 0.048, accent, core, strength)
			if since >= 0.0:
				_dust(stage, pivot, span, aftermath, edge, accent, live, 25, 1.65)
		"judgment_and_mercy":
			# Gravity binds the enemies; the scythe swings through their axis.
			var snare := smoothstep(0.46, 1.02, t)
			for i in range(4):
				var band := pivot + Vector2.UP * span * (0.06 + i * 0.10) * snare
				_ellipse(stage, band, span * (0.11 + snare * 0.31 + aftermath * 0.14 - i * 0.031), 0.30, -0.14, t * (1.0 + i * 0.28), PI * 1.72, _ink(edge, live * snare * (1.0 - aftermath) * 0.74), 2.1)
			var sweep := smoothstep(1.42, hit + 0.04, t)
			if sweep > 0.0:
				for i in range(3):
					var radius := span * (0.44 + i * 0.038)
					_ellipse(stage, pivot, radius, 0.68, -0.56, -2.85 + sweep * 2.63, minf(sweep * 4.6, 2.3),
						_ink(core if i == 2 else edge, live * (0.30 + i * 0.23) * (1.0 - aftermath)), 2.2 + float(2 - i) * 2.1)
			if since >= 0.0:
				var mercy := (a + b) * 0.5
				_ellipse(stage, mercy + Vector2.DOWN * span * 0.27, span * (0.19 + aftermath * 0.60), 0.33, 0.0, 0.0, TAU, _ink(accent, live * (1.0 - aftermath)), 2.5)
				_dust(stage, mercy + Vector2.UP * span * aftermath * 0.33, span * 0.75, aftermath, accent, core, live * 0.90, 17, 0.78)
		_:
			# A real handoff: one lofted stone, a tight hammer arc, then impact.
			var start := a + Vector2(span * 0.10, -span * 0.16)
			var hand := b + Vector2(span * 0.22, -span * 0.24)
			var lob := smoothstep(0.46, 1.39, t)
			if t >= 0.46 and since < 0.14:
				var shot := smoothstep(1.38, hit, t)
				var stone := (start.lerp(hand, lob) + Vector2.UP * sin(lob * PI) * span * 0.38).lerp(pivot, shot)
				if shot > 0.0:
					# Broken air scratches and a solid stone read as speed, not magic.
					var direction := (pivot - hand).normalized()
					var cross := direction.orthogonal()
					for i in range(5):
						var line_end := stone - direction * span * (0.052 + (i % 3) * 0.034) + cross * span * (i - 2) * 0.019
						var line_start := line_end - direction * minf(hand.distance_to(stone) * 0.72, span * (0.08 + (i % 2) * 0.11))
						stage.draw_line(line_start, line_end, _ink(edge if i % 2 == 0 else accent, live * (1.0 - aftermath) * 0.67), 1.4, true)
				else:
					for i in range(5):
						var past := maxf(0.0, lob - i * 0.028)
						stage.draw_circle(start.lerp(hand, past) + Vector2.UP * sin(past * PI) * span * 0.38, maxf(0.7, span * (0.022 - i * 0.003)), _ink(edge, live * (0.9 - i * 0.16)), true)
				_diamond(stage, stone, Vector2(1, -0.35).normalized(), span * 0.024, span * 0.037, _ink(Color("#64574d"), live))
				_diamond(stage, stone + Vector2.UP * span * 0.009, Vector2.RIGHT, span * 0.010, span * 0.025, _ink(edge, live * 0.87))
			var swing := smoothstep(1.19, 1.54, t)
			if swing > 0.0 and t < 1.80:
				_ellipse(stage, b + Vector2.UP * span * 0.06, span * 0.38, 0.88, -0.31, -2.46 + swing * 2.38, minf(swing * 3.0, 1.78), _ink(accent, live * (1.0 - smoothstep(1.52, 1.80, t))), 4.4)
			if since >= 0.0:
				_dust(stage, pivot, span * 0.89, aftermath, accent, edge, live, 26, 0.54)
				_ellipse(stage, pivot + Vector2.DOWN * span * 0.19, span * (0.12 + aftermath * 0.74), 0.18, 0.0, 0, TAU, _ink(edge, live * (1.0 - aftermath) * 0.52), 2.6)

static func elapsed_angle(t: float, i: int) -> float:
	return t * (0.94 + i * 0.17) + i * 2.1
