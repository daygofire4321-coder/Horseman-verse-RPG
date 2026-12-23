extends RefCounted
## Page the existing story label without mutating authored text or progress.
const GOLD := Color("#c6a46b")
var game: Control
var panel: PanelContainer
var body: Label
var controls: HBoxContainer
var pages: HBoxContainer
var previous: Button
var next: Button
var indicator: Label
var advance: Button
var advance_was_disabled := false
var require_all_pages := true
var page := 0
var page_size := 3
var active := false

func setup(owner: Control) -> void:
	game = owner
	body = game.message
	controls = game.action_row
	panel = game.speaker.get_parent().get_parent()
	pages = HBoxContainer.new()
	pages.name = "DialoguePageControls"
	pages.alignment = BoxContainer.ALIGNMENT_CENTER
	pages.add_theme_constant_override("separation", 8)
	controls.get_parent().add_child(pages)
	controls.get_parent().move_child(pages, controls.get_index())
	previous = _page_button("DialoguePreviousPage", "Prev", -1)
	indicator = Label.new()
	indicator.name = "DialoguePageNumber"
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	indicator.add_theme_font_size_override("font_size", 14)
	indicator.add_theme_color_override("font_color", GOLD)
	indicator.custom_minimum_size.x = 74
	pages.add_child(indicator)
	next = _page_button("DialogueNextPage", "Next", 1)
	pages.hide()
	body.resized.connect(_queue_layout)

func _page_button(node_name: String, caption: String, delta: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(62, 44)
	game._polish_button(button)
	button.pressed.connect(_move.bind(delta))
	pages.add_child(button)
	return button

func open(block_advance := true) -> void:
	if controls.get_child_count() == 0:
		return
	active = true
	advance = controls.get_child(0) as Button
	advance_was_disabled = is_instance_valid(advance) and advance.disabled
	require_all_pages = block_advance
	page = 0
	fit()

func close() -> void:
	if not active:
		return
	active = false
	if is_instance_valid(advance):
		advance.disabled = advance_was_disabled
	advance = null
	pages.hide()
	body.lines_skipped = 0
	body.max_lines_visible = -1
	body.clip_text = false
	panel.custom_minimum_size = Vector2.ZERO
	panel.size_flags_horizontal = Control.SIZE_FILL
	game.speaker.remove_theme_color_override("font_color")

func fit() -> void:
	if not active:
		return
	var view := game.get_viewport_rect().size
	var touch: bool = game._touch_layout()
	var stack := controls.get_parent() as VBoxContainer
	if body.get_parent() != stack:
		body.reparent(stack, false)
	stack.move_child(body, pages.get_index() - int(body.get_index() < pages.get_index()))
	var scroller: ScrollContainer = game._story_log_scroll
	if is_instance_valid(scroller):
		scroller.hide()
	var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.bg_color = Color("#101423f7")
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(8 if touch else 13)
	style.set_content_margin_all(10 if touch else 16)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2.ZERO if touch else Vector2(minf(925.0, view.x - 44.0), 0)
	panel.size_flags_horizontal = Control.SIZE_FILL if touch else Control.SIZE_SHRINK_CENTER
	game.speaker.add_theme_color_override("font_color", GOLD)
	body.add_theme_font_size_override("font_size", 17 if touch else 22)
	page_size = 3 if view.y <= 440.0 else (4 if touch else 3)
	body.clip_text = true
	body.max_lines_visible = page_size
	ensure_page_height(body, page_size)
	_queue_layout()

# A clipped Label does not reserve its wrapped text height on its own.
# Keep an entire page of lines readable without growing the full screen.
static func ensure_page_height(label: Label, visible: int) -> void:
	var rows := mini(maxi(1, label.get_line_count()), visible)
	var line_height := maxi(label.get_line_height(), label.get_theme_font_size("font_size"))
	var spacing := maxi(0, label.get_theme_constant("line_spacing"))
	label.custom_minimum_size.y = float(rows * line_height + (rows - 1) * spacing + 3)


func _queue_layout() -> void:
	if active:
		_refresh.call_deferred()

func _refresh() -> void:
	if not active:
		return
	ensure_page_height(body, page_size)
	var count := maxi(1, ceili(float(body.get_line_count()) / float(page_size)))
	page = clampi(page, 0, count - 1)
	body.lines_skipped = page * page_size
	pages.visible = count > 1
	previous.disabled = page == 0
	next.disabled = page + 1 >= count
	indicator.text = "%d / %d" % [page + 1, count]
	if is_instance_valid(advance):
		advance.disabled = advance_was_disabled or (require_all_pages and not next.disabled)

func _move(delta: int) -> void:
	page += delta
	_refresh()
	if next.disabled and is_instance_valid(advance):
		advance.grab_focus()
