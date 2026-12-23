extends RefCounted
## Presentation only. All positions are relative to the active camera crop;
## no physics, gameplay input, scene state, or persistent randomness.
const INK := Color("#14121d")
const IVORY := Color("#fff5dd")
const COPPER := Color("#dc9358")

static func ink(c: Color, alpha: float) -> Color:
	return Color(c, clampf(alpha, 0.0, 1.0))

static func ellipse(canvas: CanvasItem, at: Vector2, radius: float, squash: float,
		angle: float, sweep: float, color: Color, width: float) -> void:
	var verts := PackedVector2Array()
	for i in range(28):
		var phase := angle + sweep * float(i) / 27.0
		verts.append(at + Vector2(cos(phase), squash * sin(phase)) * radius)
	canvas.draw_polyline(verts, color, width, true)

static func shard(canvas: CanvasItem, at: Vector2, direction: Vector2, length: float, width: float, color: Color) -> void:
	var normal := direction.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([
		at + direction * length, at + normal * width, at - direction * length * 0.43, at - normal * width
	]), color)

static func beam(canvas: CanvasItem, start: Vector2, finish: Vector2, width: float, edge: Color,
		center: Color, alpha: float, seed: float) -> void:
	if start.distance_squared_to(finish) < 1.0 or alpha <= 0.0:
		return
	var direction := (finish - start).normalized()
	var vertical := direction.orthogonal()
	var zig := PackedVector2Array([start])
	for i in range(1, 12):
		var s := float(i) / 12.0
		zig.append(start.lerp(finish, s) + vertical * sin(s * 35.0 + seed) * width * sin(s * PI) * 0.50)
	zig.append(finish)
	for j in [0, 1, 2]:
		canvas.draw_polyline(zig, ink(edge if j < 2 else center, alpha * [0.19, 0.49, 0.96][j]),
			maxf(0.8, width * [1.85, 0.87, 0.29][j]), true)

static func shadow(canvas: CanvasItem, point: Vector2, span: float, alpha: float) -> void:
	for layer in range(3):
		var radius := span * (0.33 - layer * 0.055)
		var verts := PackedVector2Array()
		for n in 24:
			var a := TAU * float(n) / 24.0
			verts.append(point + Vector2(cos(a), sin(a) * 0.19) * radius)
		canvas.draw_colored_polygon(verts, ink(INK, alpha * (0.10 + layer * 0.045)))

static func sigil(canvas: CanvasItem, point: Vector2, radius: float, phase: float,
		color: Color, opacity: float, count: int, squash := 0.64) -> void:
	ellipse(canvas, point, radius, squash, 0.0, TAU, ink(color, opacity * 0.52), 2.0)
	ellipse(canvas, point, radius * 0.87, squash, phase, TAU, ink(color, opacity * 0.28), 1.0)
	for i in range(count):
		var angle := float(i) * TAU / count + phase
		var tip := point + Vector2(cos(angle), sin(angle) * squash) * radius
		var dot_a := point.lerp(tip, 0.77)
		var dot_b := point.lerp(tip, 0.90)
		canvas.draw_line(dot_a, dot_b, ink(color, opacity * 0.8), 2.1, true)
		var tangent := (tip - point).normalized().orthogonal()
		canvas.draw_line(dot_b - tangent * radius * 0.044, dot_b + tangent * radius * 0.044, ink(color, opacity * 0.64), 1.3, true)

static func flare(canvas: CanvasItem, at: Vector2, span: float, strength: float, edge: Color, accent: Color) -> void:
	if strength <= 0.0:
		return
	for i in range(4):
		canvas.draw_circle(at, span * (0.09 + 0.085 * i), ink(edge.lerp(accent, 0.8 - i * 0.17), strength * (0.065 - i * 0.008)), true, -1.0, true)
	shard(canvas, at, Vector2.RIGHT, span * 0.29, span * 0.017, ink(accent, strength * 0.68))
	shard(canvas, at, Vector2.UP, span * 0.23, span * 0.014, ink(IVORY, strength * 0.81))

static func atmosphere(canvas: CanvasItem, area: Rect2, t: float, tone: Color,
		fade: float, human: bool) -> void:
	for i in range(24):
		var x := fposmod(0.173 * i - t * (0.035 + float(i % 3) * 0.01), 1.0)
		var y := fposmod(0.273 * i + t * (0.027 if human else -0.035), 1.0)
		var position := area.position + area.size * Vector2(0.04 + x * 0.92, 0.12 + y * 0.77)
		var opacity := (0.11 + (i % 4) * 0.035) * fade
		if human:
			canvas.draw_circle(position, float(1 + i % 3), ink(COPPER, opacity), true, -1.0, true)
		else:
			shard(canvas, position, Vector2(0.53, -0.85), float(3 + i % 4), 0.85, ink(tone, opacity))

static func lead_in(canvas: CanvasItem, id: String, t: float, hit: float,
		a: Vector2, b: Vector2, target: Vector2, span: float, edge: Color, accent: Color, fade: float) -> void:
	var show := smoothstep(0.64, 0.97, t) * (1.0 - smoothstep(hit - 0.03, hit + 0.46, t)) * fade
	if show <= 0.001:
		return
	match id:
		"eclipse_heaven_hell":
			# A second layer of glossy black ice lips, lit by an ember pressure wave.
			var spread := smoothstep(1.04, 2.27, t)
			for i in range(7):
				var stagger := smoothstep(float(i) / 10.0, (i + 2.0) / 10.0, spread)
				var root := a.lerp(target, 0.14 + i * 0.12) + Vector2.DOWN * span * (0.28 - i * 0.015)
				var tip := root + Vector2(span * (0.047 + i * 0.018), -span * (0.12 + i * 0.019) * stagger)
				var half := Vector2.RIGHT * span * (0.031 + i * 0.004)
				if stagger > 0.01:
					canvas.draw_colored_polygon(PackedVector2Array([root - half, tip, root + half]), ink(Color("#192d52"), show * 0.82))
					canvas.draw_line(root - half, tip, ink(edge, show * 0.62), 2.2, true)
					shard(canvas, root - Vector2.DOWN * span * 0.034, Vector2(0.74, -0.67), span * 0.036, 1.4, ink(COPPER, show * 0.58))
			var arc := smoothstep(2.10, hit, t)
			if arc > 0.0:
				var hand := b + Vector2(0.12, -0.12) * span
				var contact := hand.lerp(target, arc)
				beam(canvas, hand.lerp(contact, 0.27), contact, maxf(2.0, span * 0.041), accent, IVORY, show, t * 16.0)
		"infernal_conspiracy":
			var seal := smoothstep(1.02, 2.16, t)
			sigil(canvas, target, span * (0.43 - 0.16 * seal), -t * 2.8, edge, show * seal, 7)
			sigil(canvas, target, span * (0.35 - 0.12 * seal), t * 3.0, Color("#ff5a59"), show * seal, 9, 0.52)
			for i in range(5):
				var dot := target + Vector2.from_angle(t * 3.2 + i * TAU / 5.0) * span * (0.46 - 0.26 * seal)
				shard(canvas, dot, Vector2.from_angle(i * TAU / 5.0), span * 0.073, span * 0.019, ink(Color("#2c284b").lerp(edge, 0.28), show))
				canvas.draw_line(dot, target, ink(edge, show * seal * 0.24), 1.1, true)
			var torch := smoothstep(1.99, hit, t)
			if torch > 0.0:
				var hand := a + Vector2(0.19, -0.15) * span
				beam(canvas, hand, hand.lerp(target, torch), span * 0.11, Color("#ed4648"), accent, show, t * 24.0)
		"judgment_and_mercy":
			var bind := smoothstep(0.87, 1.65, t)
			for i in range(3):
				var ring := target - Vector2.DOWN * span * (0.17 + i * 0.12) * bind
				sigil(canvas, ring, span * (0.40 - i * 0.07), t * (i + 1) * 0.78, edge, show * bind * 0.66, 6, 0.34)
			var arrow := smoothstep(2.11, hit, t)
			if arrow > 0.0:
				var hand := a + Vector2(0.15, -0.12) * span
				beam(canvas, hand, hand.lerp(target, arrow), span * 0.05, accent, IVORY, show, t * 17.0)
				ellipse(canvas, target, span * (0.30 + arrow * 0.16), 0.68, -2.7 + arrow * 3.24,
					PI * 1.09 * arrow, ink(edge.lerp(IVORY, 0.55), show * arrow), maxf(2.2, span * 0.032))
		_:
			# Stable close air scratches and dust, no auras or rune circles.
			var strike := smoothstep(1.98, hit, t)
			for i in range(9):
				var strain := smoothstep(0.12 + i * 0.042, 0.41 + i * 0.047, strike)
				var root := b.lerp(target, 0.24 + i * 0.08) + Vector2(-0.07, (i % 3 - 1) * 0.038) * span
				canvas.draw_line(root, root + Vector2.RIGHT * span * (0.05 + i * 0.012) * strain,
					ink(COPPER, show * strain * (0.28 + i % 3 * 0.09)), maxf(0.7, span * 0.009), true)
			sigaless_dust(canvas, b + Vector2.DOWN * span * 0.31, span, t - 1.65, show * 0.67)

static func sigaless_dust(canvas: CanvasItem, point: Vector2, span: float, local: float, alpha: float) -> void:
	if local < 0.0 or local > 0.93:
		return
	var p := local / 0.93
	for i in range(14):
		var dir := Vector2.from_angle(i * 2.39996)
		var center := point + Vector2(dir.x, -absf(dir.y) * 0.35) * span * p * (0.49 + i % 5 * 0.09)
		canvas.draw_circle(center, span * (0.017 + i % 4 * 0.006 + p * 0.029), ink(COPPER, alpha * (1.0 - p) * 0.42), true, -1.0, true)

static func aftermath(canvas: CanvasItem, id: String, point: Vector2, a: Vector2, b: Vector2,
		span: float, local: float, edge: Color, accent: Color, fade: float) -> void:
	if local < 0.0 or local > 1.22:
		return
	var p := clampf(local / 1.22, 0.0, 1.0)
	var strength := (1.0 - smoothstep(0.03, 0.33, local)) * smoothstep(0.0, 0.04, local) * fade
	if id == "like_father_like_son":
		sigaless_dust(canvas, point + Vector2.DOWN * span * 0.13, span * 1.15, local, fade)
	else:
		flare(canvas, point, span * 1.38, strength, edge, accent)
		if id == "judgment_and_mercy":
			var protect := (a + b) * 0.5 + Vector2.DOWN * span * 0.19
			ellipse(canvas, protect, span * (0.18 + p * 0.60), 0.4, PI, TAU, ink(accent, fade * (1.0 - p) * 0.74), 3.0)
			for i in range(12):
				var rising := protect + Vector2(cos(i * 2.39996) * span * (0.11 + p * 0.49), -span * (0.05 + p * 0.43) * (i % 4 + 1) / 4.0)
				shard(canvas, rising, Vector2.UP, span * 0.026, 1.1, ink(accent, fade * (1.0 - p)))
	var count := 20 if id == "like_father_like_son" else 38
	for i in range(count):
		var angle := i * 2.39996
		var direction := Vector2(cos(angle), sin(angle) * (0.42 if id == "like_father_like_son" else 0.79))
		var velocity := span * (0.29 + float(i % 9) * 0.058)
		var at := point + direction * velocity * (1.0 - pow(1.0 - p, 2.4)) + Vector2.DOWN * span * p * p * 0.24
		var tint := (edge if i % 3 == 0 else accent) if id != "like_father_like_son" else (COPPER if i % 3 == 0 else Color("#9d7657"))
		shard(canvas, at, direction.normalized(), span * (0.017 + i % 4 * 0.008), span * 0.0045, ink(tint, fade * (1.0 - p) * 0.84))
