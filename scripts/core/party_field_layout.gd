extends Control
const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
## Presentation-only opposing formations. Battler panels retain their existing
## nodes, hitboxes, and effects; overhead UI is a separate mouse-ignored layer.

const ALLY := Color("#91ead3")
const ENEMY := Color("#ec9aa9")
const ACTIVE := Color("#f1d38b")
const TARGET := Vector2(118.0, 111.0)
const COMPACT_WIDTH := 910.0
static var _wyvern_art_heads := {}

var units: Array[Dictionary] = []
var _row_count := 1
var _scroll: ScrollContainer
var _panel: PanelContainer
var _body: Control
var _dock: PanelContainer
var _content: VBoxContainer
var _detail_grid: GridContainer
var _page_row: HBoxContainer
var _previous: Button
var _next: Button
var _page_label: Label
var _actions: Array[Control] = []
var _action_page := 0
var _log_panel: PanelContainer
var _log_text := ""
var _log_overlay: PanelContainer
var _log_page := 0
var _log_entry: Label
var _log_caption: Label
var _log_back: Button
var _log_next: Button
var _log_chunks: PackedStringArray = []
var _boss_notice: Label

static func uses_phone(view: Vector2) -> bool:
	return view.x <= 820.0 or view.y <= 440.0 or OS.has_feature("android") or OS.has_feature("ios")


func _is_phone(view: Vector2) -> bool:
	# A stretch-enabled root reports logical canvas size; the native window
	# can still be narrow. SubViewport previews use the preview's own size.
	var physical := Vector2(get_window().size) if get_viewport() is Window else view
	return uses_phone(view) or uses_phone(physical)


class TurnOutline:
	extends Control
	var tone := Color("#edd298")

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
				draw_polyline(points, tone, 2.3, true)


func build(host: Control, field: Control, allies: Array, enemies: Array, current_id: String, boss_notice := "") -> void:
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
			if side and int(member.get("hp", 0)) <= 0:
				hp_card.hide()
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
				SpriteFacing.set_direction(sprite, -1.0 if side else 1.0)
				var material := sprite.material as ShaderMaterial
				if side and material != null:
					material.set_shader_parameter("facing", -1.0)
			units.append({"frame": frame, "hud": hp_card, "enemy": side, "index": index, "count": lineup.size(),
				"large": side and id == "cliffside_wyvern" and lineup.size() == 1,"wyvern_ally": not side and id=="household_wyvern"})
	for foe in enemies:
		var slot := int(foe.get("boss_target_slot", -1))
		if int(foe.get("hp", 0)) <= 0 or str(foe.get("boss_phase", "")) != "marked" or slot < 0 or slot >= allies.size() or int(allies[slot].get("hp", 0)) <= 0:
			continue
		var marked := TurnOutline.new()
		marked.name = "BossMarkedAlly"
		marked.tone = Color("#e59aff") if str(foe.get("boss_rule", "")) == "azrael_gravity" else Color("#f98e6f")
		marked.z_index = 2
		marked.set_meta(&"slot_index", slot)
		add_child(marked)
		break
	if not boss_notice.is_empty():
		_boss_notice = Label.new()
		_boss_notice.name = "BossRuleNotice"
		_boss_notice.text = boss_notice
		_boss_notice.tooltip_text = boss_notice
		_boss_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_boss_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_boss_notice.max_lines_visible = 2
		_boss_notice.clip_text = true
		_boss_notice.add_theme_color_override("font_color", ACTIVE)
		_boss_notice.add_theme_color_override("font_outline_color", Color("#050913"))
		_boss_notice.add_theme_constant_override("outline_size", 4)
		_boss_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_boss_notice)
	resized.connect(_arrange)
	get_viewport().size_changed.connect(_resize_battle)
	_resize_battle()


func bind_view(scroll: ScrollContainer, panel: PanelContainer, body: Control) -> void:
	_scroll = scroll
	_panel = panel
	_body = body
	_content = get_parent() as VBoxContainer
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = false
	_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _panel != null:
		var style := _panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if style != null:
			style.set_content_margin_all(6.0)
			style.border_color = Color("#8d746250")
			_panel.add_theme_stylebox_override("panel", style)
	_resize_battle()


func _resize_battle() -> void:
	if not is_inside_tree():
		return
	var visible_size := get_viewport_rect().size
	if is_instance_valid(_scroll):
		var phone := _is_phone(visible_size)
		var screen_w := minf(1210.0, maxf(272.0, visible_size.x - 16.0))
		var screen_h := minf(680.0, maxf(120.0, visible_size.y - 16.0))
		_scroll.custom_minimum_size = Vector2(screen_w, screen_h)
		_body.custom_minimum_size.x = screen_w
		_panel.custom_minimum_size.x = 0.0
		_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := _content.get_node_or_null("CombatSceneTitle") as Label
		if title != null:
			title.visible = not is_instance_valid(_boss_notice) or visible_size.y > 375.0
			title.autowrap_mode = TextServer.AUTOWRAP_OFF
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.add_theme_font_size_override("font_size", 15 if phone else 22)
		var subtitle := _content.get_node_or_null("CombatContext") as Label
		if subtitle != null:
			subtitle.visible = not phone or visible_size.y >= 515.0
		var choices := _content.get_node_or_null("CompactTargetStrip") as HBoxContainer
		if choices != null:
			for item in choices.get_children():
				if item is Button:
					_tune_button(item, 38 if visible_size.y <= 420.0 else 45, 12 if phone else 15)
	_arrange()
	_flow_dock()
	if is_instance_valid(_log_overlay):
		_update_log()


func bind_dock(dock: PanelContainer, log_panel: PanelContainer) -> void:
	_dock = dock
	_log_panel = log_panel
	var label := log_panel.get_node("CombatLogText") as Label
	_log_text = label.text
	label.hide()
	var ticker := _button("CombatOpenLog", "Log  •  " + _log_text.replace("
", "   /   "), _toggle_log)
	ticker.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ticker.tooltip_text = "Read combat log"
	log_panel.add_child(ticker)
	var log_style := log_panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if log_style != null:
		log_style.set_content_margin_all(3)
		log_style.border_color = Color("#655439")
		log_panel.add_theme_stylebox_override("panel", log_style)

	var details := dock.find_child("CombatActionList", true, false) as VBoxContainer
	var header := details.get_child(0) as Label
	header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_grid = GridContainer.new()
	_detail_grid.name = "CombatActionGrid"
	_detail_grid.add_theme_constant_override("h_separation", 5)
	_detail_grid.add_theme_constant_override("v_separation", 4)
	for child in details.get_children().slice(1):
		_actions.append(child as Control)
		child.reparent(_detail_grid, false)
		if child is Label:
			child.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			child.autowrap_mode = TextServer.AUTOWRAP_OFF
	details.add_child(_detail_grid)
	_page_row = HBoxContainer.new()
	_page_row.name = "CombatActionPages"
	details.add_child(_page_row)
	_previous = _button("CombatPreviousActions", "‹", _turn_page.bind(-1))
	_previous.tooltip_text = "Previous actions"
	_page_row.add_child(_previous)
	_page_label = Label.new()
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_row.add_child(_page_label)
	_next = _button("CombatNextActions", "›", _turn_page.bind(1))
	_next.tooltip_text = "More actions"
	_page_row.add_child(_next)
	_flow_dock()


func _flow_dock() -> void:
	if not is_instance_valid(_dock) or _dock.get_child_count() == 0:
		return
	var viewport := get_viewport_rect().size
	var phone := _is_phone(viewport)
	var short := viewport.y <= 440.0
	var vertical := phone and (viewport.x < 625.0 or viewport.y > viewport.x)
	var row := _dock.get_child(0) as BoxContainer
	var categories := _dock.find_child("CombatCategories", true, false) as VBoxContainer
	var actions := _dock.find_child("CombatActionList", true, false) as VBoxContainer
	var ticker := _log_panel.get_node("CombatOpenLog") as Button
	_tune_button(ticker, 24 if short else 32, 11 if phone else 14)
	if actions != null:
		var header := actions.get_child(0) as Label
		header.visible = not short
		header.add_theme_font_size_override("font_size", 12 if phone else 14)
	if categories != null:
		categories.custom_minimum_size.x = 0.0 if vertical else (290.0 if phone else 390.0)
		categories.add_theme_constant_override("separation", 3 if short else 6)
		var cue := categories.get_child(0) as Label
		cue.add_theme_font_size_override("font_size", 11 if short else (13 if phone else 16))
		var tabs := categories.get_child(1) as GridContainer
		var tab_count := tabs.get_child_count()
		var one_row := short and viewport.x >= (420.0 if tab_count > 6 else 390.0) and vertical
		tabs.columns = tab_count if one_row else (4 if tab_count > 6 else 3)
		tabs.add_theme_constant_override("h_separation", 3 if one_row else 6)
		tabs.add_theme_constant_override("v_separation", 3 if short else 6)
		for tab in tabs.get_children():
			if tab is Button:
				_tune_button(tab, 34 if short else (45 if phone else 48), 11 if one_row else (13 if phone else 16))
				tab.custom_minimum_size.x = 47.0 if one_row else 0.0
	if (row is VBoxContainer) != vertical:
		var next_row: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
		next_row.add_theme_constant_override("separation", 4 if vertical else 8)
		_dock.add_child(next_row)
		for child in row.get_children():
			child.reparent(next_row, false)
		_dock.remove_child(row)
		row.queue_free()
	_paint_actions()


func _turn_page(delta: int) -> void:
	_action_page += delta
	_paint_actions()


func _paint_actions() -> void:
	if _detail_grid == null:
		return
	var viewport := get_viewport_rect().size
	var phone := _is_phone(viewport)
	var short := viewport.y <= 440.0
	var columns := 2 if phone else 3
	var page_size := columns if short or phone else columns * 2
	if bool(_detail_grid.get_parent().get_meta("bond_list", false)):
		columns = 1 if phone else 2
		page_size = columns
	var pages := maxi(1, ceili(float(_actions.size()) / page_size))
	_action_page = clampi(_action_page, 0, pages - 1)
	_detail_grid.columns = columns
	for i in range(_actions.size()):
		var item := _actions[i]
		item.visible = i >= _action_page * page_size and i < (_action_page + 1) * page_size
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if item is Button:
			_tune_button(item, 36 if short else (44 if phone else 48), 12 if short else (14 if phone else 16))
		elif item.has_node("CombatBondTitleRow"):
			item.get_node("CombatBondTitleRow/CombatBondName").add_theme_font_size_override("font_size", 12 if short else 14)
			item.get_node("CombatBondTitleRow/CombatBondGauge").add_theme_font_size_override("font_size", 11 if short else 13)
			item.get_node("CombatBondEffects").add_theme_font_size_override("font_size", 11 if short else 12)
			for button in item.get_children():
				if button is Button:
					_tune_button(button, 34 if short else 44, 12 if short else 14)
	_page_row.visible = pages > 1
	_page_label.text = "%d / %d" % [_action_page + 1, pages]
	_page_label.add_theme_font_size_override("font_size", 11 if short else 14)
	_previous.disabled = _action_page == 0
	_next.disabled = _action_page >= pages - 1
	for arrow in [_previous, _next]:
		_tune_button(arrow, 27 if short else 36, 16)
		arrow.custom_minimum_size.x = 44


func _button(id: String, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.pressed.connect(action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#29263b") if state in ["hover", "pressed"] else Color("#151828")
		style.border_color = Color("#e4bb74") if state in ["focus", "pressed"] else Color("#846a45")
		style.set_border_width_all(1)
		style.set_corner_radius_all(5)
		style.set_content_margin_all(4)
		if state == "focus":
			style.draw_center = false
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#efe5d5"))
	return button


func _tune_button(button: Button, height: float, font_size: int) -> void:
	button.custom_minimum_size.y = height
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size", font_size)
	for state in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		var old := button.get_theme_stylebox(state) as StyleBoxFlat
		if old != null:
			var style := old.duplicate() as StyleBoxFlat
			style.set_content_margin_all(4)
			button.add_theme_stylebox_override(state, style)
	if button.tooltip_text.is_empty():
		button.tooltip_text = button.text


func _toggle_log() -> void:
	if is_instance_valid(_log_overlay):
		var ticker := _log_panel.get_node("CombatOpenLog") as Button
		_log_overlay.queue_free()
		_log_overlay.hide()
		_log_overlay = null
		get_node("FacingBattlers").show()
		ticker.grab_focus()
		return
	_log_overlay = PanelContainer.new()
	_log_overlay.name = "CombatLogDetail"
	_log_overlay.z_index = 10
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101523")
	style.border_color = Color("#9d8254")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	_log_overlay.add_theme_stylebox_override("panel", style)
	add_child(_log_overlay)
	_log_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_node("FacingBattlers").hide()
	var stack := VBoxContainer.new()
	_log_overlay.add_child(stack)
	_log_caption = Label.new()
	stack.add_child(_log_caption)
	_log_entry = Label.new()
	_log_entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_entry.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(_log_entry)
	var buttons := HBoxContainer.new()
	stack.add_child(buttons)
	_log_back = _button("CombatLogPrevious", "Previous", _turn_log.bind(-1))
	_log_next = _button("CombatLogNext", "Next", _turn_log.bind(1))
	var close := _button("CombatLogClose", "Close", _toggle_log)
	for item in [_log_back, _log_next, close]:
		_tune_button(item, 26, 12)
		buttons.add_child(item)
	_log_page = 0
	_update_log()
	close.grab_focus()


func _turn_log(delta: int) -> void:
	_log_page += delta
	_update_log()


func _update_log() -> void:
	var width := maxi(100, int(get_viewport_rect().size.x) - 60)
	var count := maxi(27, int(width / 8.0))
	_log_chunks.clear()
	for line in _log_text.split("
", false):
		var rest := line
		while rest.length() > count:
			var cut := rest.rfind(" ", count)
			if cut < 1:
				cut = count
			_log_chunks.append(rest.left(cut))
			rest = rest.substr(cut).strip_edges()
		_log_chunks.append(rest)
	if _log_chunks.is_empty():
		_log_chunks.append("No combat events yet.")
	_log_page = clampi(_log_page, 0, _log_chunks.size() - 1)
	_log_caption.text = "COMBAT LOG   %d / %d" % [_log_page + 1, _log_chunks.size()]
	_log_caption.add_theme_font_size_override("font_size", 12)
	_log_caption.add_theme_color_override("font_color", ACTIVE)
	_log_entry.text = _log_chunks[_log_page]
	_log_back.disabled = _log_page == 0
	_log_next.disabled = _log_page >= _log_chunks.size() - 1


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
	if not is_inside_tree():
		return
	var available := size.x
	if available <= 1.0:
		available = maxf(250.0, minf(1175.0, get_viewport_rect().size.x - 46.0))
	var screen_height := get_viewport_rect().size.y
	var enough_for_short_row := (available * 0.5 - 12.0) / float(_row_count) >= 48.0
	var narrow := available < 565.0 and not (screen_height <= 440.0 and enough_for_short_row)
	var short := screen_height <= 440.0
	var compact := available < COMPACT_WIDTH or get_viewport_rect().size.y <= 510.0
	var half := available * 0.5
	var frame_bounds := TARGET
	for slot in units:
		if slot.get("large", false):
			continue
		var unit_frame: Control = slot["frame"]
		var actual := unit_frame.size.max(unit_frame.get_combined_minimum_size())
		frame_bounds = frame_bounds.max(actual)
	var scale_factor := clampf((half - 18.0) / (frame_bounds.x * _row_count), 0.36, 0.82 if compact else 1.045)
	if narrow:
		# Keep two sides even when three fighters won't fit across each.
		# Up to two per side on the front row, a third falls in behind.
		scale_factor = clampf((half - 18.0) / (frame_bounds.x * 2.0), 0.43, 0.54 if short else 0.72)
		if _row_count == 1:
			scale_factor = 0.72
	var body_size := frame_bounds * scale_factor
	var rows := ceili(float(_row_count) / 2.0) if narrow else 1
	var headroom := 37.0 if short else 40.0
	var row_step := body_size.y + headroom + 4.0
	var height := rows * row_step + 4.0
	var roomy_boss_height := 0.0
	for item in units:
		if item.get("large", false):
			roomy_boss_height = minf(body_size.y * (1.12 if short else 1.61), 82.0 if screen_height <= 375.0 else (92.0 if short else 173.0))
			height = maxf(height, roomy_boss_height + headroom + 8.0)
	var notice_height := 0.0
	if is_instance_valid(_boss_notice):
		notice_height = 30.0 if available < 560.0 else 22.0
		_boss_notice.add_theme_font_size_override("font_size", 12 if compact else 15)
		_boss_notice.size = Vector2(available, notice_height)
	var combined := height + notice_height
	custom_minimum_size.y = ceilf(combined)
	# Park the nearest row beside the command deck instead of floating in
	# a percentage of spare height. The remaining row stacks upward.
	var stage_margin := 5.0 if short else 8.0
	var head_space := maxf(0.0, size.y - combined - stage_margin)
	var floor_y := head_space + combined - 5.0
	if is_instance_valid(_boss_notice):
		_boss_notice.position = Vector2(0.0, head_space)
	for entry in units:
		var count: int = entry["count"]
		var index: int = entry["index"]
		var row := int(index / 2.0) if narrow else 0
		var col := index % 2 if narrow else index
		var columns := mini(2, count - row * 2) if narrow else count
		var wing_width := half - 12.0
		var lane := wing_width / float(maxi(1, columns))
		var center_x := (half if bool(entry["enemy"]) else 0.0) + 6.0 + lane * (col + 0.5)
		var side_rows := ceili(float(count) * 0.5) if narrow else 1
		var row_floor := floor_y - (side_rows - row - 1) * row_step
		var frame: PanelContainer = entry["frame"]
		var hud: Control = entry["hud"]
		frame.scale = Vector2.ONE * scale_factor
		var bar_width := clampf(body_size.x * 0.77, 55.0, 78.0)
		if entry.get("large", false):
			var boss_w := minf(lane - 5.0, maxf(body_size.x * 1.7, roomy_boss_height * 1.48))
			frame.scale = Vector2.ONE
			frame.size = Vector2(boss_w, roomy_boss_height)
			bar_width = clampf(boss_w * 0.72, 82.0, 134.0)
		# Center each lane horizontally, but ground the body by its bottom.
		# A lone wyvern shares this same floor even with a taller pose.
		var body_top := row_floor - frame.size.y * frame.scale.y
		frame.position = Vector2(center_x - frame.size.x * frame.scale.x * 0.5, body_top).round()
		var visible_head := _wyvern_visible_head_offset(frame) if entry.get("large", false) else (_wyvern_visible_head_offset(frame,"household_wyvern") * frame.scale.y if entry.get("wyvern_ally",false) else 0.0)
		hud.position = Vector2(center_x - bar_width * 0.5, body_top + visible_head - headroom).round()
		hud.size.x = bar_width
	for outline_name in ["ActiveFighterOutline", "BossMarkedAlly"]:
		var outline := get_node_or_null(outline_name) as Control
		if outline != null:
			var active_frame: PanelContainer = units[int(outline.get_meta(&"slot_index"))]["frame"]
			var inset := Vector2(5.0, 6.0) if outline_name == "BossMarkedAlly" else Vector2.ZERO
			outline.position = active_frame.position + inset
			outline.size = active_frame.size * active_frame.scale - inset * 2.0


static func _wyvern_visible_head_offset(frame: Control, id := "cliffside_wyvern") -> float:
	var sprite := frame.get_node_or_null("BattlerSprite_"+id) as TextureRect
	if sprite == null or sprite.texture == null:
		return 0.0
	var tex := sprite.texture
	var native := tex.get_size()
	if native.x <= 0.0 or native.y <= 0.0:
		return 0.0
	if not _wyvern_art_heads.has(tex):
		var art := tex.get_image()
		var first_row := 0.0
		if art != null and (not art.is_compressed() or art.decompress() == OK):
			first_row = float(art.get_used_rect().position.y)
		_wyvern_art_heads[tex] = first_row
	var zoom := minf(frame.size.x / native.x, frame.size.y / native.y)
	return (frame.size.y - native.y * zoom) * 0.5 + float(_wyvern_art_heads[tex]) * zoom
