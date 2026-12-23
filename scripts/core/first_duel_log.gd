extends HBoxContainer
## A fixed, paged transcript attached to the duel's command panel. The story
## controller still owns the original message and updates it exactly as before.

const FieldLayout := preload("res://scripts/core/party_field_layout.gd")
var _source: Label
var _source_parent: Control
var _entry: Label
var _pager: HBoxContainer
var _previous: Button
var _next: Button
var _count: Label
var _actions: HBoxContainer
var _pages: PackedStringArray = []
var _page := 0
var _last_text := ""
var _last_size := Vector2.ZERO
var _last_view := Vector2.ZERO


func attach(source: Label, actions: HBoxContainer) -> void:
	name = "FirstDuelLog"
	_source = source
	_actions = actions
	var panel := actions.get_parent() as VBoxContainer
	panel.add_child(self)
	panel.move_child(self, actions.get_index())
	add_theme_constant_override("separation", 7)
	_entry = Label.new()
	_entry.name = "FirstDuelLogText"
	_entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entry.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_entry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_entry.add_theme_color_override("font_color", Color("#f3e7d4"))
	_entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_entry)
	_pager = HBoxContainer.new()
	_pager.name = "FirstDuelLogPager"
	_pager.add_theme_constant_override("separation", 3)
	add_child(_pager)
	_previous = _make_button("FirstDuelLogPrevious", "‹", "Previous log page", -1)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 11)
	_count.add_theme_color_override("font_color", Color("#e7c286"))
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pager.add_child(_count)
	_next = _make_button("FirstDuelLogNext", "›", "Next log page", 1)
	_suppress_source()
	_refresh(true)


func _make_button(id: String, caption: String, hint: String, delta: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.tooltip_text = hint
	button.custom_minimum_size = Vector2(36, 29)
	button.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#24283a") if state in ["hover", "pressed"] else Color("#141a2b")
		box.border_color = Color("#f0c988") if state == "focus" else Color("#9d8054")
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(4)
		if state == "focus":
			box.draw_center = false
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(func():
		_page = clampi(_page + delta, 0, _pages.size() - 1)
		_show_page())
	_pager.add_child(button)
	return button


func _suppress_source() -> void:
	if _source.visible:
		_source.hide()
	var source_parent := _source.get_parent()
	if source_parent is ScrollContainer:
		_source_parent = source_parent
		_source_parent.hide()


func restore_source() -> void:
	if is_instance_valid(_source_parent) and _source.get_parent() == _source_parent:
		_source_parent.show()
	_source.show()


func _process(_delta: float) -> void:
	if not is_instance_valid(_source) or not is_visible_in_tree():
		return
	_suppress_source()
	var view := get_viewport_rect().size
	if _source.text != _last_text or absf(size.x - _last_size.x) >= 1.0 or view != _last_view:
		_refresh()


func _refresh(force: bool = false) -> void:
	var view := get_viewport_rect().size
	var actual := Vector2(get_window().size) if get_viewport() is Window else view
	var phone := FieldLayout.uses_phone(view) or FieldLayout.uses_phone(actual)
	var short := view.y <= 440.0
	var font_size := 13 if short else (15 if phone else 18)
	var lines := 2 if short or phone else 3
	var width := size.x if size.x > 120.0 else maxf(120.0, view.x - 42.0)
	_entry.add_theme_font_size_override("font_size", font_size)
	_entry.custom_minimum_size.y = float(lines) * (font_size + 4.0)
	for arrow in [_previous, _next]:
		arrow.custom_minimum_size = Vector2(36 if short else 42, 29 if short else 40)
	_pages = _wrap_pages(_source.text, width - 4.0, lines, font_size)
	if _pages.size() > 1:
		_pages = _wrap_pages(_source.text, width - (105.0 if short else 119.0), lines, font_size)
	if force or _source.text != _last_text:
		_page = 0
	else:
		_page = clampi(_page, 0, _pages.size() - 1)
	_show_page()
	_last_text = _source.text
	_last_size = size
	_last_view = view
	fit_commands()


func fit_commands() -> void:
	var view := get_viewport_rect().size
	var actual := Vector2(get_window().size) if get_viewport() is Window else view
	var phone := FieldLayout.uses_phone(view) or FieldLayout.uses_phone(actual)
	var short := view.y <= 440.0
	_actions.add_theme_constant_override("separation", 6 if phone else 12)
	for child in _actions.get_children():
		if child is Button:
			var labels: Array = child.get_meta(&"episode_zero_labels", [])
			if labels.size() == 2:
				child.text = labels[1] if view.x < 690.0 else labels[0]
				child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if view.x < 690.0 else TextServer.AUTOWRAP_OFF
			child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			child.custom_minimum_size.y = 44 if short else (46 if phone else 48)
			child.add_theme_font_size_override("font_size", 14 if short else (16 if phone else 18))


func _show_page() -> void:
	_entry.text = _pages[_page]
	_pager.visible = _pages.size() > 1
	_count.text = "%d/%d" % [_page + 1, _pages.size()]
	_previous.disabled = _page == 0
	_next.disabled = _page >= _pages.size() - 1


func _wrap_pages(value: String, width: float, max_lines: int, font_size: int) -> PackedStringArray:
	var font := _entry.get_theme_font("font")
	var lines: PackedStringArray = []
	for logical_line in value.split("\n"):
		var current := ""
		for word in logical_line.split(" ", false):
			var proposed := word if current.is_empty() else current + " " + word
			if not current.is_empty() and font.get_string_size(proposed, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				lines.append(current)
				current = word
			else:
				current = proposed
			while current.length() > 1 and font.get_string_size(current, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				var cut := current.length() - 1
				while cut > 1 and font.get_string_size(current.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
					cut -= 1
				lines.append(current.left(cut))
				current = current.substr(cut)
		lines.append(current)
	var pages: PackedStringArray = []
	for i in range(0, lines.size(), max_lines):
		pages.append("\n".join(lines.slice(i, i + max_lines)))
	if pages.is_empty():
		pages.append("")
	return pages
