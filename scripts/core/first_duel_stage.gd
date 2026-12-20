extends Control
## Presentation for the First Duel only. The old duel engine, command row,
## timing callbacks and HP sources are still used.
const ArtRoot := "res://assets/love_beyond/pixel_battles/first_duel/"
const Fallback := "res://assets/love_beyond/pixel_battles/actions/"
const FX := preload("res://scripts/core/combat_pose_fx.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const STORM_BEAT := 0.90
const BLUE := Color("#9cdefa")
const VIOLET := Color("#c397fb")

var player_id := ""
var opponent_id := ""
var frames: Dictionary = {}
var phase := 0.0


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
	sprite.flip_h = not left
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
	frames[id] = {"frame": frame, "sprite": sprite, "card": card, "bar": bar, "number": number, "color": color, "idle": sprite.texture, "cast": _texture(id, "cast")}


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


func _process(delta: float) -> void:
	phase = fmod(phase + delta, 1024.0)
	var i := 0
	for id in [player_id, opponent_id]:
		if not frames.has(id):
			continue
		var side: Dictionary = frames[id]
		var sprite: TextureRect = side["sprite"]
		if not sprite.has_meta(&"intro_motion"):
			# Slight, independent hovering. The art and effects move; no
			# overlay or input region is tied to the hover.
			sprite.position.y = roundf(sin(phase * 2.3 + float(i) * 2.2) * 2.0)
		i += 1
	queue_redraw()


func _draw() -> void:
	if size.x < 2.0 or size.y < 2.0:
		return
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
		var band_y := frame.size.y * 0.31 + sin(phase * 2.0) * 2.0
		draw_arc(anchor + Vector2(0, band_y), frame.size.x * 0.38, 0.14, 2.92, 18, Color(tone, 0.24), 1.0)
	# Restrained rain and a broken horizon rail, not a flashing full-screen overlay.
	for i in range(31):
		var x := fposmod(float(i * 97) - phase * (38.0 + i % 5), size.x)
		var y := fposmod(float(i * 47) + phase * (67.0 + i % 9), size.y)
		var point := Vector2(x, y).round()
		draw_line(point, point + Vector2(-5.0, 11.0 + float(i % 6)), Color(0.73, 0.84, 0.99, 0.14))
	draw_dashed_line(Vector2(12, size.y - 4.0), Vector2(size.x - 12.0, size.y - 4.0), Color(0.53, 0.72, 0.93, 0.24), 1.0, 8.0)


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


func _pose(id: String, style: String) -> void:
	var sprite := _active_sprite(id)
	if sprite == null:
		return
	if sprite.has_meta(&"intro_motion"):
		(sprite.get_meta(&"intro_motion") as Tween).kill()
	var side: Dictionary = frames[id]
	var idle: Texture2D = side["idle"]
	var cast: Texture2D = side["cast"]
	var rushing := style == "duel_dash"
	var casting := style in ["arrow", "ice"]
	var dir := -1.0 if sprite.flip_h else 1.0
	var lunge := clampf(sprite.size.x * 0.23, 15.0, 47.0) if rushing else (5.0 if casting else 0.0)
	sprite.position = Vector2.ZERO
	sprite.texture = idle
	var pose_tween := sprite.create_tween()
	sprite.set_meta(&"intro_motion", pose_tween)
	pose_tween.tween_property(sprite, "position", Vector2(-dir * (7.0 if rushing else 4.0), 3.0), 0.070)
	if casting and cast != null:
		pose_tween.tween_callback(func(): sprite.texture = cast)
	pose_tween.tween_property(sprite, "position", Vector2(dir * lunge, -4.0), 0.077).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	pose_tween.tween_interval(0.100)
	pose_tween.tween_property(sprite, "position", Vector2.ZERO, 0.125).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	pose_tween.tween_callback(func():
		sprite.texture = idle
		sprite.remove_meta(&"intro_motion"))


func _receive(id: String, delta: int) -> void:
	var sprite := _active_sprite(id)
	if sprite == null or delta == 0:
		return
	var previous := Color.WHITE
	sprite.modulate = Color("#e19aad") if delta < 0 else Color("#b4f9e1")
	var tween := sprite.create_tween().set_parallel()
	tween.tween_property(sprite, "modulate", previous, 0.22)
	if delta < 0:
		sprite.rotation = (-0.10 if sprite.flip_h else 0.10)
		tween.tween_property(sprite, "rotation", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var side: Dictionary = frames[id]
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
	rise.tween_property(number, "position:y", number.position.y - minf(32.0, frame.size.y * 0.21), 0.46)
	rise.tween_property(number, "modulate:a", 0.0, 0.46).set_ease(Tween.EASE_IN)
	rise.chain().tween_callback(number.queue_free)


func _at(wait: float, action: Callable) -> void:
	var timing := create_tween()
	timing.tween_interval(wait)
	timing.tween_callback(action)


func present_turn(move_id: String, kind: String, primary_delta: int, response: String, response_delta: int, closing: bool = false, stop_music: Callable = Callable()) -> float:
	var attacker: Control = frames[player_id]["frame"]
	var receiver: Control = frames[opponent_id]["frame"] if kind == "damage" else attacker
	var tint: Color = frames[player_id]["color"]
	var style := "duel_dash"
	match move_id:
		"divine_arrow": style = "arrow"
		"black_ice": style = "ice"
		"heal": style = "heal"
		"ice_guard": style = "ice_ward"
	if kind == "heal":
		tint = Color("#93ffcf")
	_pose(player_id, style)
	var opening_hand := Vector2(0.87, 0.44) if style == "arrow" else Vector2(-1, -1)
	var land := FX.first_duel_effect(attacker, receiver, style, tint, 0.105, size.y < 165.0, opening_hand)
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
	_at(react_at, _pose.bind(opponent_id, reply_style))
	var reply_color: Color = Color("#93ffcf") if response == "heal" else frames[opponent_id]["color"]
	var reply_hand := Vector2(0.13, 0.44) if reply_style == "arrow" else Vector2(-1, -1)
	var reply_hit := FX.first_duel_effect(foe, reply, reply_style, reply_color, react_at + 0.105, size.y < 165.0, reply_hand)
	_at(reply_hit, _receive.bind(reply_id, response_delta))
	if closing:
		_at(reply_hit + 0.055, _storm_coda.bind(stop_music))
	return reply_hit + 0.06
