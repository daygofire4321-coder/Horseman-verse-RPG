extends Control
## Presentation for the First Duel only. The old duel engine, command row,
## timing callbacks and HP sources are still used.
const ArtRoot := "res://assets/love_beyond/pixel_battles/first_duel/"
const Fallback := "res://assets/love_beyond/pixel_battles/actions/"
const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const FX := preload("res://scripts/core/combat_pose_fx.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const STORM_BEAT := 0.90
const BLUE := Color("#9cdefa")
const VIOLET := Color("#c397fb")
const CLOTH_MOTION := preload("res://scripts/core/first_duel_cloth.gdshader")

var player_id := ""
var opponent_id := ""
var frames: Dictionary = {}
var phase := 0.0
var enemy_charging := false
var _ice_run := 1.0
var _ice_travel: Tween


func configure(player: String, opponent: String) -> void:
	name = "FirstDuelStage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	player_id = player
	opponent_id = opponent
	custom_minimum_size.y = 84.0
	resized.connect(_arrange)
	_build_side(player_id, true)
	_build_side(opponent_id, false)
	_arrange()


func _texture(id: String, pose: String) -> Texture2D:
	var file := ArtRoot + id + "_" + pose + ".png"
	if not ResourceLoader.exists(file, "Texture2D"):
		file = Fallback + id + ("_attack.png" if pose == "cast" else "_idle_base.png")
	return load(file) as Texture2D if ResourceLoader.exists(file, "Texture2D") else null


func _build_side(id: String, left: bool) -> void:
	var color := BLUE if id == "haniel" else VIOLET
	var frame := Control.new()
	frame.name = "IntroDuel_" + id
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var sprite := TextureRect.new()
	sprite.name = "IntroDuelSprite_" + id
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = _texture(id, "idle")
	SpriteFacing.set_direction(sprite, 1.0 if left else -1.0)
	var cloth := ShaderMaterial.new()
	cloth.shader = CLOTH_MOTION
	cloth.set_shader_parameter("is_wing", id == "haniel")
	sprite.material = cloth
	frame.add_child(sprite)
	var effects := Control.new()
	effects.name = "BattlerEffects"
	effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(effects)

	var card := PanelContainer.new()
	card.name = "IntroDuelHUD_" + id
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.z_index = 4
	add_child(card)
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color(0.026, 0.043, 0.082, 0.94)
	edge.border_color = Color(color, 0.69)
	edge.set_border_width_all(1)
	edge.set_corner_radius_all(8)
	edge.content_margin_left = 5.0
	edge.content_margin_right = 5.0
	edge.content_margin_top = 2.0
	edge.content_margin_bottom = 2.0
	card.add_theme_stylebox_override("panel", edge)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	card.add_child(col)
	var title_row := HBoxContainer.new()
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 3)
	col.add_child(title_row)
	var title := Label.new()
	title.text = id.capitalize()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", color)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var number := Label.new()
	number.name = "IntroDuelHPText_" + id
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_font_size_override("font_size", 10)
	number.add_theme_color_override("font_color", Color("#f5efe3"))
	title_row.add_child(number)
	var bar := ProgressBar.new()
	bar.name = "IntroDuelHP_" + id
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size.y = 4.0
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color("#17243b")
	trough.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", trough)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	col.add_child(bar)
	frames[id] = {"frame": frame, "sprite": sprite, "card": card, "bar": bar, "number": number, "color": color, "idle": sprite.texture, "cast": _texture(id, "cast"),
		"pose": Vector2.ZERO, "recoil": Vector2.ZERO, "lean": 0.0, "flinch": 0.0, "stretch": Vector2.ONE}


func _arrange() -> void:
	var stage_height := maxf(48.0, size.y - 24.0)
	var side_length := minf(295.0, minf(stage_height, size.x * 0.46))
	var center_offset := size.x * 0.24
	var card_width := clampf(side_length * 0.55, 96.0, 138.0)
	var i := 0
	for id in [player_id, opponent_id]:
		if not frames.has(id):
			continue
		var side: Dictionary = frames[id]
		var center_x := size.x * 0.5 + (-center_offset if i == 0 else center_offset)
		var frame: Control = side["frame"]
		var card: PanelContainer = side["card"]
		var sprite: TextureRect = side["sprite"]
		frame.size = Vector2.ONE * side_length
		frame.position = Vector2(center_x - side_length * 0.5, maxf(20.0, size.y - side_length - 3.0)).round()
		sprite.size = frame.size
		sprite.pivot_offset = frame.size * Vector2(0.5, 0.92)
		card.size.x = card_width
		# The HP label follows the original stance, not the attack dash.
		var hud_height := maxf(card.size.y, 21.0)
		card.position = Vector2(center_x - card.size.x * 0.5, maxf(0.0, frame.position.y - hud_height - 3.0)).round()
		i += 1
	queue_redraw()


func update_health(id: String, hp: float, max_hp: float) -> void:
	if not frames.has(id):
		return
	var side: Dictionary = frames[id]
	var bar: ProgressBar = side["bar"]
	var number: Label = side["number"]
	bar.max_value = maxf(1.0, max_hp)
	bar.value = hp
	number.text = "%d/%d" % [roundi(hp), roundi(max_hp)]


func dismiss_defeated_opponent() -> void:
	if not frames.has(opponent_id):
		return
	var side: Dictionary = frames[opponent_id]
	var sprite: TextureRect = side["sprite"]
	var card: Control = side["card"]
	card.hide()
	var fade := sprite.create_tween()
	fade.tween_property(sprite, "self_modulate:a", 0.0, 0.34)
	fade.tween_callback(sprite.hide)


func _process(delta: float) -> void:
	phase = fmod(phase + delta, 1024.0)
	for id in [player_id, opponent_id]:
		if not frames.has(id):
			continue
		var side: Dictionary = frames[id]
		var sprite: TextureRect = side["sprite"]
		var dir := SpriteFacing.direction(sprite)
		var haniel: bool = id == "haniel"
		var underway := sprite.has_meta(&"intro_motion")
		var breath := sin(phase * (2.7 if haniel else 2.1) + (0.0 if haniel else 1.6))
		var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
		var weight := sin(phase * 1.5 + (0.0 if haniel else 1.7))
		var rest := Vector2.ZERO if underway or reduced else Vector2(dir * weight * (2.4 if haniel else 5.1), -4.4 * breath if haniel else -absf(breath) * 2.6)
		var offset: Vector2 = (side["pose"] as Vector2) + (side["recoil"] as Vector2) + rest
		var frame: Control = side["frame"]
		offset.x = clampf(offset.x, 6.0 - frame.position.x, size.x - frame.position.x - frame.size.x - 6.0)
		sprite.position = offset
		sprite.rotation = float(side["lean"]) + float(side["flinch"]) + (0.0 if underway or reduced else dir * weight * (0.020 if haniel else 0.039))
		sprite.scale = side["stretch"]
		var cloth := sprite.material as ShaderMaterial
		cloth.set_shader_parameter("sway", 0.0 if reduced else breath * (0.35 if underway else 1.15))
	queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
	var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	# Hint at separate pockets of storm-light so hair and wings don't
	# disappear against the darkest clouds, without flashing the screen.
	for id in [player_id, opponent_id]:
		if not frames.has(id):
			continue
		var frame: Control = frames[id]["frame"]
		var tone: Color = frames[id]["color"]
		var anchor := frame.position + frame.size * Vector2(0.50, 0.43)
		for band in range(3):
			var radius := frame.size.y * (0.30 + float(band) * 0.09)
			draw_circle(anchor, radius, Color(tone, 0.042 - float(band) * 0.008))
		var band_y := frame.size.y * 0.31 + (0.0 if reduced else sin(phase * 2.0) * 2.0)
		draw_arc(anchor + Vector2(0, band_y), frame.size.x * 0.38, 0.14, 2.92, 18, Color(tone, 0.24), 1.0)
		if id == opponent_id and enemy_charging:
			var glow := Color("#ffe09e") if id == "haniel" else Color("#bf95ff")
			var center := frame.position + frame.size * Vector2(0.50, 0.76)
			var radius := frame.size.x * 0.31
			for j in range(3):
				var span := 1.02 + 0.26 * float(j)
				draw_arc(center, radius + float(j) * 4.0, -span, span, 25, Color(glow, 0.9 - float(j) * 0.2), 2.0, true)
	if _ice_run < 1.0 and not reduced:
		_draw_ice_path()
	# Restrained rain and a broken horizon rail, not a flashing full-screen overlay.
	if not reduced:
		for i in range(31):
			var x := fposmod(float(i * 97) - phase * (38.0 + i % 5), size.x)
			var y := fposmod(float(i * 47) + phase * (67.0 + i % 9), size.y)
			var point := Vector2(x, y).round()
			draw_line(point, point + Vector2(-5.0, 11.0 + float(i % 6)), Color(0.73, 0.84, 0.99, 0.14))
	draw_dashed_line(Vector2(12, size.y - 4.0), Vector2(size.x - 12.0, size.y - 4.0), Color(0.53, 0.72, 0.93, 0.24), 1.0, 8.0)


func _draw_ice_path() -> void:
	if not frames.has(player_id) or not frames.has(opponent_id):
		return
	var left: Control = frames[player_id]["frame"]
	var right: Control = frames[opponent_id]["frame"]
	var from := left.position + left.size * Vector2(0.62, 0.82)
	var toward := right.position + right.size * Vector2(0.48, 0.82)
	for index in 11:
		var fraction := float(index) / 10.0
		var onset := fraction * 0.43
		if _ice_run < onset:
			continue
		var grow := smoothstep(onset, onset + 0.18, _ice_run)
		var alpha := (1.0 - smoothstep(0.63, 1.0, _ice_run)) * grow
		if alpha <= 0.015:
			continue
		var point := from.lerp(toward, fraction)
		var height := minf(58.0, size.y * 0.25) * grow * (0.42 + 0.58 * fraction)
		var spread := minf(18.0, (toward.x - from.x) * 0.04)
		var tip := point + Vector2(7.0 + float(index % 3) * 3.0, -height)
		var shoulder := point + Vector2(-spread * 0.34, -height * 0.38)
		draw_colored_polygon(PackedVector2Array([point - Vector2(spread, 0), tip, point + Vector2(spread, 0)]), Color(0.12, 0.079, 0.22, alpha * 0.94))
		draw_polyline(PackedVector2Array([shoulder, tip, point + Vector2(5.0, -height * 0.25)]),
			Color(0.76, 0.66, 1.0, alpha * 0.72), 1.7, true)


func _storm_coda(stop_music: Callable) -> void:
	if stop_music.is_valid():
		stop_music.call()
	var shade := ColorRect.new()
	shade.name = "DuelStormFade"
	shade.color = Color(0.015, 0.022, 0.04, 0.0)
	shade.z_index = 10
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := shade.create_tween()
	fade.tween_property(shade, "color:a", 0.84, STORM_BEAT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Audio.play(self, "duel_storm")


func _active_sprite(id: String) -> TextureRect:
	return frames[id]["sprite"] if frames.has(id) else null


func _stance(id: String, position: Vector2, lean: float, stretch: Vector2) -> void:
	var side: Dictionary = frames[id]
	side["pose"] = position
	side["lean"] = lean
	side["stretch"] = stretch


func _step(tween: Tween, id: String, source: Array, target: Array, seconds: float) -> void:
	tween.tween_method(func(weight: float):
		_stance(id, (source[0] as Vector2).lerp(target[0], weight),
			lerpf(source[1], target[1], weight), (source[2] as Vector2).lerp(target[2], weight)),
		0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _motion_frame(id: String, key: String) -> Texture2D:
	var path := "res://assets/love_beyond/pixel_battles/motion/%s_%s.png" % [id, key]
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


func _pose(id: String, style: String) -> void:
	var sprite := _active_sprite(id)
	if sprite == null:
		return
	if sprite.has_meta(&"intro_motion"):
		(sprite.get_meta(&"intro_motion") as Tween).kill()
		sprite.remove_meta(&"intro_motion")
	var side: Dictionary = frames[id]
	var idle: Texture2D = side["idle"]
	if bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)):
		# Keep the authored idle art and fixed position; the impact tint and
		# damage number still make the accepted turn clear.
		SpriteFacing.pose(sprite, idle)
		_stance(id, Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var cast: Texture2D = side["cast"]
	var windup := _motion_frame(id, "ready")
	if windup == null:
		windup = idle
	var recovery := _motion_frame(id, "recover")
	if style == "duel_dash":
		var drive := _motion_frame(id, "drive")
		if drive != null:
			cast = drive
	if id == "haniel" and style == "heal":
		var hands := Fallback + "haniel_healing_windup.png"
		var release_hands := Fallback + "haniel_healing_attack.png"
		if ResourceLoader.exists(hands, "Texture2D") and ResourceLoader.exists(release_hands, "Texture2D"):
			windup = load(hands) as Texture2D
			cast = load(release_hands) as Texture2D
	var dir := SpriteFacing.direction(sprite)
	var body := clampf(sprite.size.x * 0.11, 6.0, 23.0)
	var base: Array = [side["pose"], side["lean"], side["stretch"]]
	var rest := [Vector2.ZERO, 0.0, Vector2.ONE]
	var start: Array
	var release: Array
	var settle: Array
	var wait := 0.08
	if style == "duel_dash":
		var gap := size.x * 0.48
		var reach := maxf(14.0, gap - sprite.size.x * (0.42 if id == "asmodeus" else 0.64))
		start = [Vector2(-dir * body, body * 0.37), -dir * 0.10, Vector2(1.04, 0.94)]
		release = [Vector2(dir * reach, -body * (0.44 if id == "haniel" else 0.75)), dir * 0.19, Vector2(1.06, 0.98)]
		settle = [Vector2(dir * body * 0.7, 2.0), -dir * 0.055, Vector2(1.02, 0.98)]
	elif style in ["arrow", "piercing_arrow"]:
		# Draw back, release forward, then let the stance catch the kick.
		start = [Vector2(-dir * body * 0.68, 1.0), -dir * 0.089, Vector2(1.01, 0.96)]
		release = [Vector2(dir * body * 0.26, -body * 0.20), dir * 0.080, Vector2(1.0, 1.045)]
		settle = [Vector2(-dir * body * 0.82, 1.5), -dir * 0.083, Vector2(1.0, 0.99)]
		wait = 0.055
	elif style in ["ice", "ice_lance", "ember"]:
		# Asmodeus gathers low and throws his weight forward instead of
		# using the archer's snap-back.
		start = [Vector2(-dir * body * 0.28, body * 0.55), -dir * 0.10, Vector2(1.08, 0.90)]
		release = [Vector2(dir * body * 1.46, -body * 0.29), dir * 0.14, Vector2(0.98, 1.07)]
		settle = [Vector2(dir * body * 0.33, 2.0), dir * 0.05, Vector2(1.02, 0.98)]
	else:
		var guard := style == "ice_ward"
		start = [Vector2(-dir * body * 0.5, body * (0.38 if guard else 0.15)), -dir * 0.07, Vector2(1.04, 0.94)]
		release = [Vector2(0.0, body * 0.34 if guard else -body * 0.51), 0.0, Vector2(1.03, 0.96) if guard else Vector2(0.97, 1.06)]
		settle = [Vector2(0.0, 0.0), 0.0, Vector2.ONE]
	SpriteFacing.pose(sprite, windup)
	var movement := sprite.create_tween()
	sprite.set_meta(&"intro_motion", movement)
	_step(movement, id, base, start, 0.073)
	if (style in ["arrow", "piercing_arrow", "ice", "ice_lance", "ember"] or windup != idle) and cast != null:
		movement.tween_callback(func(): SpriteFacing.pose(sprite, cast))
	_step(movement, id, start, release, 0.080)
	movement.tween_interval(wait)
	if recovery != null:
		movement.tween_callback(func(): SpriteFacing.pose(sprite, recovery))
	_step(movement, id, release, settle, 0.155 if style == "duel_dash" else 0.095)
	_step(movement, id, settle, rest, 0.098)
	movement.tween_callback(func():
		SpriteFacing.pose(sprite, idle)
		sprite.remove_meta(&"intro_motion"))


func _receive(id: String, delta: int) -> void:
	var sprite := _active_sprite(id)
	if sprite == null or delta == 0:
		return
	var side: Dictionary = frames[id]
	if sprite.has_meta(&"intro_recoil"):
		(sprite.get_meta(&"intro_recoil") as Tween).kill()
	sprite.modulate = Color("#e19aad") if delta < 0 else Color("#b4f9e1")
	var reaction := sprite.create_tween()
	sprite.set_meta(&"intro_recoil", reaction)
	var reduced := bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	if reduced:
		side["recoil"] = Vector2.ZERO
		side["flinch"] = 0.0
		reaction.tween_property(sprite, "modulate", Color.WHITE, 0.22)
	elif delta < 0:
		var away := -SpriteFacing.direction(sprite)
		var skid := clampf(sprite.size.x * 0.16, 9.0, 34.0)
		var initial: Vector2 = side["recoil"]
		var lean := float(side["flinch"])
		reaction.tween_method(func(t: float):
			side["recoil"] = initial.lerp(Vector2(away * skid, -skid * 0.23), t)
			side["flinch"] = lerpf(lean, away * 0.15, t), 0.0, 1.0, 0.059)
		reaction.tween_method(func(t: float):
			side["recoil"] = Vector2(away * skid, -skid * 0.23).lerp(Vector2.ZERO, t)
			side["flinch"] = lerpf(away * 0.15, 0.0, t), 0.0, 1.0, 0.204).set_ease(Tween.EASE_OUT)
		reaction.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.19)
	else:
		reaction.tween_property(sprite, "modulate", Color.WHITE, 0.22)
	reaction.tween_callback(func():
		side["recoil"] = Vector2.ZERO
		side["flinch"] = 0.0
		sprite.remove_meta(&"intro_recoil"))
	var frame: Control = side["frame"]
	var layer := frame.get_node("BattlerEffects")
	var number := Label.new()
	number.name = "IntroDuelDelta"
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.text = ("%+d" % delta)
	number.size.x = 52.0
	number.position = frame.size * Vector2(0.5, 0.42) - Vector2(26, 12)
	number.add_theme_font_size_override("font_size", 21 if size.y < 160.0 else 28)
	number.add_theme_color_override("font_color", Color("#fff1da") if delta < 0 else Color("#a4ffdb"))
	number.add_theme_color_override("font_outline_color", Color("#0b1025"))
	number.add_theme_constant_override("outline_size", 5)
	number.z_index = 3
	layer.add_child(number)
	var rise := number.create_tween().set_parallel()
	if not reduced:
		rise.tween_property(number, "position:y", number.position.y - minf(32.0, frame.size.y * 0.21), 0.46)
	rise.tween_property(number, "modulate:a", 0.0, 0.46).set_ease(Tween.EASE_IN)
	rise.chain().tween_callback(number.queue_free)


func _at(wait: float, action: Callable) -> void:
	var timing := create_tween()
	timing.tween_interval(wait)
	timing.tween_callback(action)


func present_turn(move_id: String, kind: String, primary_delta: int, response: String, response_delta: int, closing: bool = false, stop_music: Callable = Callable()) -> float:
	enemy_charging = false
	if move_id == "obsidian_cataclysm" and not ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false):
		if _ice_travel != null and _ice_travel.is_valid():
			_ice_travel.kill()
		_ice_run = 0.0
		_ice_travel = create_tween()
		_ice_travel.tween_property(self, "_ice_run", 1.0, 0.53)
	var attacker: Control = frames[player_id]["frame"]
	var receiver: Control = frames[opponent_id]["frame"] if kind == "damage" else attacker
	var tint: Color = frames[player_id]["color"]
	var style := "duel_dash"
	var volley := move_id == "seraphic_volley"
	var size_boost := 1.0
	match move_id:
		"divine_arrow": style = "arrow"
		"black_ice": style = "ice"
		"heal": style = "heal"
		"ice_guard", "episode_zero_guard": style = "ice_ward"
		"obsidian_cataclysm":
			style = "ice_lance"
			tint = Color("#a189f0")
			size_boost = 1.42
		"hellfire_crown":
			style = "ember"
			tint = Color("#ff875a")
			size_boost = 1.48
		"heavenpiercer", "seraphic_volley":
			style = "piercing_arrow"
			tint = Color("#fff0ad")
			size_boost = 1.30
	if kind == "heal":
		tint = Color("#93ffcf")
	_pose(player_id, style)
	var opening_hand := Vector2(0.87, 0.44) if style in ["arrow", "piercing_arrow"] else Vector2(-1, -1)
	var land := FX.first_duel_effect(attacker, receiver, style, tint, 0.105, size.y < 165.0, opening_hand, size_boost)
	if volley and not ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false):
		FX.first_duel_effect(attacker, receiver, "arrow", tint, 0.145, size.y < 165.0, opening_hand + Vector2(0.0, -0.19), 0.78)
		land = FX.first_duel_effect(attacker, receiver, "arrow", tint, 0.193, size.y < 165.0, opening_hand + Vector2(0.0, 0.17), 0.86)
	_at(land, _receive.bind(opponent_id if kind == "damage" else player_id, primary_delta))
	if response == "":
		if closing:
			_at(land + 0.055, _storm_coda.bind(stop_music))
		return land + 0.15
	var react_at := land + 0.13 + FX.impact_hold(style)
	var reply_id := opponent_id if response == "heal" else player_id
	var foe: Control = frames[opponent_id]["frame"]
	var reply: Control = frames[reply_id]["frame"]
	var reply_style := "heal" if response == "heal" else ("arrow" if opponent_id == "haniel" else "ice")
	if response == "charged":
		reply_style = "piercing_arrow" if opponent_id == "haniel" else "ice_lance"
	_at(react_at, _pose.bind(opponent_id, reply_style))
	var reply_color: Color = Color("#93ffcf") if response == "heal" else frames[opponent_id]["color"]
	var reply_hand := Vector2(0.13, 0.44) if reply_style in ["arrow", "piercing_arrow"] else Vector2(-1, -1)
	var reply_hit := FX.first_duel_effect(foe, reply, reply_style, reply_color, react_at + 0.105, size.y < 165.0, reply_hand,
		1.48 if response == "charged" else 1.0)
	_at(reply_hit, _receive.bind(reply_id, response_delta))
	if closing:
		_at(reply_hit + 0.055, _storm_coda.bind(stop_music))
	return reply_hit + 0.06
