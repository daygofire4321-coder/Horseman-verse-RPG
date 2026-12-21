extends HBoxContainer
## Adapts the existing menu controls rather than rebuilding their callbacks.
var game: Control
var content: VBoxContainer
var card: PanelContainer
var frame: ScrollContainer
var art_space: Control
var previous: Button
var next: Button
var counter: Label
var page := 0
var total := 1
var queued := false
var utility := false

func install(owner: Control, menu: VBoxContainer, auxiliary := false) -> void:
	game = owner
	content = menu
	card = content.get_parent()
	utility = auxiliary
	if utility:
		frame = card.get_parent()
	else:
		var layout := card.get_parent()
		art_space = layout.get_node("TitleArtSpace")
		frame = layout.get_parent()
	name = "CampaignPageControls"
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(self)
	previous = _add_page_button("Prev", -1)
	counter = Label.new()
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.custom_minimum_size.x = 66
	add_child(counter)
	next = _add_page_button("Next", 1)
	hide()
	content.child_entered_tree.connect(_child_entered)
	game.get_viewport().size_changed.connect(_schedule)
	_schedule()

func _add_page_button(caption: String, direction: int) -> Button:
	var button := Button.new()
	button.name = "CampaignPage" + caption
	button.text = caption
	button.custom_minimum_size = Vector2(68, 44)
	game._polish_button(button)
	button.pressed.connect(_change_page.bind(direction))
	add_child(button)
	return button

func _child_entered(_child: Node) -> void:
	_schedule()

func _schedule() -> void:
	if queued or is_queued_for_deletion():
		return
	queued = true
	_rebuild.call_deferred()

func _change_page(direction: int) -> void:
	page = clampi(page + direction, 0, total - 1)
	_rebuild()

func _rebuild() -> void:
	queued = false
	if not is_instance_valid(game) or not content.is_inside_tree():
		return
	var viewport := game.get_viewport_rect().size
	var phone: bool = game._touch_layout()
	var shallow := viewport.y <= 500.0
	var outer := maxf(220.0, viewport.x - 24.0)
	if utility and not phone:
		outer = minf(outer, 925.0)
	var height := maxf(210.0, minf(640.0, viewport.y - 24.0))
	var inset := 8 if shallow else (13 if phone else 18)
	var separation := 5 if phone or shallow else 10
	game.frontend_body.custom_minimum_size = Vector2(outer, 0)
	frame.custom_minimum_size = Vector2(outer, height)
	frame.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if utility:
		card.custom_minimum_size.x = outer
	else:
		var layout := card.get_parent() as HBoxContainer
		layout.custom_minimum_size.x = outer
		card.custom_minimum_size.x = outer if phone else minf(520.0, outer)
		art_space.visible = not phone
	var style := card.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.set_content_margin_all(inset)
	card.add_theme_stylebox_override("panel", style)
	content.add_theme_constant_override("separation", separation)
	content.move_child(self, -1)

	var header_budget := 2.0 * inset
	var entries: Array[Control] = []
	var return_button: Button
	for node in content.get_children():
		if node == self:
			continue
		if node.get_index() < (2 if utility else 4):
			if shallow and node.name == "CampaignBrand":
				node.hide()
			else:
				node.show()
				if node is Label:
					if node.name == "CampaignPageTitle" or (utility and node.get_index() == 0):
						node.add_theme_font_size_override("font_size", 22 if shallow else 28)
					elif node.name == "CampaignPageSubtitle" or utility:
						node.add_theme_font_size_override("font_size", 13 if shallow else 15)
				header_budget += node.get_combined_minimum_size().y + separation
			continue
		if node is Control:
			if node is Button:
				node.custom_minimum_size.y = 44 if phone or shallow else minf(node.custom_minimum_size.y, 54.0)
				node.add_theme_font_size_override("font_size", 14 if phone or shallow else 16)
				node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if node is Button and (node.name in ["TitleFromCampaigns", "ChapterSelectBack"] or (utility and node.text.begins_with("BACK"))):
				return_button = node
			else:
				entries.append(node)
	if is_instance_valid(return_button):
		return_button.show()
		header_budget += return_button.get_combined_minimum_size().y + separation
		content.move_child(return_button, -1)
	var rows: Array[Array] = [[]]
	var used := 0.0
	var budget := height - header_budget
	var all_rows_height := 0.0
	for entry in entries:
		all_rows_height += entry.get_combined_minimum_size().y + separation
	if all_rows_height > budget:
		budget = maxf(44.0, budget - 44.0 - separation)
	for entry in entries:
		var cost := entry.get_combined_minimum_size().y + separation
		if used + cost > budget and not rows[-1].is_empty():
			rows.append([])
			used = 0.0
		rows[-1].append(entry)
		used += cost
	total = rows.size()
	page = clampi(page, 0, total - 1)
	for entry in entries:
		entry.visible = rows[page].has(entry)
	visible = total > 1
	previous.disabled = page == 0
	next.disabled = page + 1 == total
	counter.text = "%d / %d" % [page + 1, total]
