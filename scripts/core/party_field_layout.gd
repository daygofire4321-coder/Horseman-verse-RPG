extends Control
## Presentation-only opposing formations. Battler panels retain their existing
## nodes, hitboxes, and effects; overhead UI is a separate mouse-ignored layer.

const ALLY := Color("#91ead3")
const ENEMY := Color("#ec9aa9")
const ACTIVE := Color("#f1d38b")
const TARGET := Vector2(118.0, 111.0)
const COMPACT_WIDTH := 910.0

var units: Array[Dictionary] = []
var _row_count := 1
var _scroll: ScrollContainer
var _panel: PanelContainer
var _body: Control
var _dock: PanelContainer


class TurnOutline:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var left := 3.0
		var top := 4.0
		var right := size.x - 3.0
		var bottom := size.y - 7.0
		for x in [left, right]:
			for y in [top, bottom]:
				var point := Vector2(x, y)
				var h := Vector2(14.0 if x == left else -14.0, 0.0)
				var v := Vector2(0.0, 12.0 if y == top else -12.0)
				var points := PackedVector2Array([point + h, point, point + v])
				draw_polyline(points, Color("#2a201b"), 5.0, true)
				draw_polyline(points, Color("#edd298"), 2.3, true)


func build(host: Control, field: Control, allies: Array, enemies: Array, current_id: String) -> void:
	name = "BattlefieldStage"
	mouse_filter = Control.MOUSE_FILTER_PASS
	field.add_child(self)
	var battlers := Control.new()
	battlers.name = "FacingBattlers"
	battlers.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(battlers)
	battlers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row_count = maxi(1, maxi(allies.size(), enemies.size()))
	for side in [false, true]:
		var lineup: Array = enemies if side else allies
		for index in range(lineup.size()):
			var member: Dictionary = lineup[index]
			var id := str(member.get("id", ""))
			host.call("_field_battler_sprite", battlers, id, index, side, 0.0, 0.0)
			var frame := battlers.get_child(battlers.get_child_count() - 1) as PanelContainer
			frame.set_meta(&"overhead_party_hp", true)
			var active: bool = not side and id == current_id
			var hp_card := _overhead(member, side, active, index)
			if active:
				var outline := TurnOutline.new()
				outline.name = "ActiveFighterOutline"
				outline.z_index = 1
				add_child(outline)
				outline.set_meta(&"slot_index", units.size())
			var sprite := frame.get_node_or_null("BattlerSprite_" + id) as TextureRect
			if sprite == null:
				sprite = frame.find_child("BattlerSprite_" + id, true, false) as TextureRect
			if sprite != null:
				sprite.flip_h = side
				var material := sprite.material as ShaderMaterial
				if side and material != null:
					material.set_shader_parameter("facing", -1.0)
			units.append({"frame": frame, "hud": hp_card, "enemy": side, "index": index, "count": lineup.size()})
	resized.connect(_arrange)
	get_viewport().size_changed.connect(_resize_battle)
	_resize_battle()


func bind_view(scroll: ScrollContainer, panel: PanelContainer, body: Control) -> void:
	_scroll = scroll
	_panel = panel
	_body = body
	if _panel != null:
		var style := _panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if style != null:
			style.set_content_margin_all(6.0)
			_panel.add_theme_stylebox_override("panel", style)
	_resize_battle()


func _resize_battle() -> void:
	var visible_size := get_viewport_rect().size
	if is_instance_valid(_scroll):
		var screen_w := minf(1210.0, maxf(272.0, visible_size.x - 18.0))
		var screen_h := minf(662.0, maxf(120.0, visible_size.y - 18.0))
		_scroll.custom_minimum_size = Vector2(screen_w, screen_h)
		_body.custom_minimum_size.x = screen_w
		_panel.custom_minimum_size.x = screen_w - 16.0
		_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_arrange()
	_flow_dock()


func bind_dock(dock: PanelContainer) -> void:
	_dock = dock
	_flow_dock()


func _flow_dock() -> void:
	if not is_instance_valid(_dock) or _dock.get_child_count() == 0:
		return
	var viewport := get_viewport_rect().size
	var width := viewport.x
	var vertical := width < 625.0
	var row := _dock.get_child(0) as BoxContainer
	var categories := _dock.find_child("CombatCategories", true, false) as Control
	var actions := _dock.find_child("CombatActionList", true, false)
	if actions != null and actions.get_child_count() > 0:
		(actions.get_child(0) as Control).visible = viewport.y > 420.0
	if categories != null:
		categories.custom_minimum_size.x = 420.0 if width >= 1030.0 else 0.0
		var tabs := categories.get_child(1) as GridContainer
		var one_row := viewport.y <= 420.0 and width >= 400.0 and vertical
		tabs.columns = 6 if one_row else 3
		tabs.add_theme_constant_override("h_separation", 3 if one_row else 6)
		for tab in tabs.get_children():
			if tab is Button:
				tab.add_theme_font_size_override("font_size", 11 if one_row else 16)
				tab.custom_minimum_size.x = 48.0 if one_row else 0.0
	if (row is VBoxContainer) == vertical:
		return
	var next: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	next.add_theme_constant_override("separation", 6 if vertical else 8)
	_dock.add_child(next)
	for child in row.get_children():
		child.reparent(next, false)
	_dock.remove_child(row)
	row.queue_free()


func _overhead(member: Dictionary, enemy: bool, active: bool, index: int) -> Control:
	var card := VBoxContainer.new()
	card.name = ("EnemyOverhead_" if enemy else "AllyOverhead_") + str(index)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.z_index = 5
	card.add_theme_constant_override("separation", 1)
	add_child(card)
	var color := ENEMY if enemy else (ACTIVE if active else ALLY)
	var hp := maxi(0, int(member.get("hp", 0)))
	var cap := maxi(1, int(member.get("max_hp", 1)))
	var title := Label.new()
	title.text = ("› " if active else "") + str(member.get("name", ""))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", color)
	title.add_theme_color_override("font_outline_color", Color("#050913"))
	title.add_theme_constant_override("outline_size", 4)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "OverheadHP"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = cap
	bar.value = hp
	bar.custom_minimum_size.y = 5.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#161e32")
	back.set_corner_radius_all(2)
	back.set_border_width_all(1)
	back.border_color = Color("#060912")
	var tint := StyleBoxFlat.new()
	tint.bg_color = color
	tint.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", tint)
	card.add_child(bar)
	var amount := Label.new()
	amount.text = "%d/%d HP" % [hp, cap] if hp > 0 else "KO"
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.add_theme_font_size_override("font_size", 10)
	amount.add_theme_color_override("font_color", Color("#f5f3ea"))
	amount.add_theme_color_override("font_outline_color", Color("#050913"))
	amount.add_theme_constant_override("outline_size", 4)
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(amount)
	return card


func _arrange() -> void:
	var available := size.x
	if available <= 1.0:
		available = maxf(250.0, minf(1175.0, get_viewport_rect().size.x - 46.0))
	var screen_height := get_viewport_rect().size.y
	var enough_for_short_row := (available * 0.5 - 12.0) / float(_row_count) >= 51.0
	var narrow := available < 565.0 and not (screen_height < 440.0 and enough_for_short_row)
	var compact := available < COMPACT_WIDTH or get_viewport_rect().size.y <= 510.0
	var half := available * 0.5
	var frame_bounds := TARGET
	for slot in units:
		var unit_frame: Control = slot["frame"]
		var actual := unit_frame.size.max(unit_frame.get_combined_minimum_size())
		frame_bounds = frame_bounds.max(actual)
	var scale_factor := clampf((half - 22.0) / (frame_bounds.x * _row_count), 0.43, 0.82 if compact else 1.0)
	if narrow:
		# Keep two sides even when three fighters won't fit across each.
		# Up to two per side on the front row, a third falls in behind.
		scale_factor = clampf((half - 18.0) / (frame_bounds.x * 2.0), 0.43, 0.72)
		if _row_count == 1:
			scale_factor = 0.72
	var body_size := frame_bounds * scale_factor
	var rows := ceili(float(_row_count) / 2.0) if narrow else 1
	var height := rows * (body_size.y + 46.0) + 10.0
	custom_minimum_size.y = ceilf(height)
	for entry in units:
		var count: int = entry["count"]
		var index: int = entry["index"]
		var row := int(index / 2.0) if narrow else 0
		var col := index % 2 if narrow else index
		var columns := mini(2, count - row * 2) if narrow else count
		var wing_width := half - 12.0
		var lane := wing_width / float(maxi(1, columns))
		var center_x := (half if bool(entry["enemy"]) else 0.0) + 6.0 + lane * (col + 0.5)
		var top := 5.0 + row * (body_size.y + 46.0)
		var frame: PanelContainer = entry["frame"]
		var hud: Control = entry["hud"]
		frame.scale = Vector2.ONE * scale_factor
		frame.position = Vector2(center_x - frame.size.x * scale_factor * 0.5, top + 41.0).round()
		var bar_width := clampf(body_size.x * 0.77, 55.0, 78.0)
		hud.position = Vector2(center_x - bar_width * 0.5, top).round()
		hud.size.x = bar_width
	var outline := get_node_or_null("ActiveFighterOutline") as Control
	if outline != null:
		var frame: PanelContainer = units[int(outline.get_meta(&"slot_index"))]["frame"]
		outline.position = frame.position
		outline.size = frame.size * frame.scale
