extends Node
## Presentation only: reflow the controls the existing interlude and exploration
## methods already built. Existing signals, trip tickets and save gates stay intact.

const GOLD := Color("#ddc490")
const INK := Color(0.062, 0.094, 0.176, 0.95)
const MUTED := Color("#c9d1e0")
const GROUP_FIRST := ["Daily_action_explore", "Daily_action_explore_safely", "Daily_Hunt",
	"Daily_action_train", "HouseholdShareMeal", "DailyWyvernCare", "Daily_action_rest", "Daily_VisitMarket", "DailyHomesteading"]
const SHORT_WORDS := {
	"Daily_Hunt": "Hunt", "HouseholdShareMeal": "Share a Meal",
	"Daily_VisitMarket": "Go to Town", "DailyHomesteading": "Homesteading", "Daily_NewOrdinaryDay": "New Day",
	"Daily_Bedtime": "Go to Bed",
	"Daily_SwitchPOV": "Switch Character", "HomesteadSwitchPOV": "Switch Character"
}

var viewport: Viewport
var scroller: ScrollContainer
var outer: VBoxContainer
var shell: PanelContainer
var frame: VBoxContainer
var heading: Label
var status: Label
var sidebar: PanelContainer
var article: VBoxContainer
var grid: GridContainer
var center: BoxContainer
var tabs: HBoxContainer
var page_controls: HBoxContainer
var back_page: Button
var next_page: Button
var page_count: Label
var record: Control
var stash: VBoxContainer
var stat_state := ""
var resource_text := ""
var story_button: Button
var controls: Array[Control] = []
var pages: Array[Array] = []
var main_tab: Button
var extra_tab: Button
var journal_tab: Button
var page := 0
var section := 0
var mobile := false
var focused_name := ""
var daily_footer: HBoxContainer
var optional_homestead := false


static func _mount(scroll: ScrollContainer, game: Control) -> Node:
	if scroll == null:
		return null
	var controller := new()
	controller.viewport = game.get_viewport()
	controller.scroller = scroll
	controller.shell = scroll.get_child(0) as PanelContainer
	controller.outer = controller.shell.get_child(0) as VBoxContainer
	scroll.add_child(controller)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_vertical = 0
	controller.viewport.size_changed.connect(controller._layout)
	return controller


static func daily(game: Control, scroll: ScrollContainer, state: Dictionary, lead: String,
		location: String, maximum: int, gold: int, ledger: Dictionary, descriptions: Dictionary, party: Array) -> void:
	var this = _mount(scroll, game)
	if this == null:
		return
	this.optional_homestead = game._is_homestead_day()
	this._build_daily(state, lead, location, maximum, gold, ledger, descriptions, party)


static func paged(game: Control, back: Button, extra_footer: Array = []) -> void:
	if back == null:
		return
	var list := back.get_parent() as VBoxContainer
	if list == null:
		return
	var panel := list.get_parent() as PanelContainer
	if panel == null:
		return
	var parent := panel.get_parent()
	var scroll := parent as ScrollContainer
	if scroll == null:
		scroll = ScrollContainer.new()
		scroll.name = "RoutineSubscreen"
		parent.add_child(scroll)
		panel.reparent(scroll, false)
	var this = _mount(scroll, game)
	if this != null:
		this._build_pages(list, back, extra_footer)


func _style(fill: Color, outline: Color, margin: float = 8.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(margin)
	return box


func _button_skin(button: Button, light: bool = false, size: int = 14) -> void:
	button.add_theme_stylebox_override("normal", _style(Color("#2d2835") if light else Color("#1b2941"), Color("#9d8260"), 5.0))
	button.add_theme_stylebox_override("hover", _style(Color("#30405a"), GOLD, 5.0))
	button.add_theme_stylebox_override("pressed", _style(Color("#3c3343"), GOLD, 5.0))
	button.add_theme_stylebox_override("disabled", _style(Color("#151c2d"), Color("#4c4d59"), 5.0))
	button.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), Color("#fff1cc"), 5.0))
	button.add_theme_color_override("font_color", Color("#fff2d7"))
	button.add_theme_color_override("font_disabled_color", Color("#aeb6c5"))
	button.add_theme_font_size_override("font_size", size)
	button.custom_minimum_size = Vector2(0, 48)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _label(parent: Node, words: String, color: Color, points: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Node, words: String, callback: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = words
	_button_skin(b)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _setup(parent: VBoxContainer) -> void:
	var snapshot := parent.get_children()
	frame = VBoxContainer.new()
	frame.name = "RoutinePageFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_constant_override("separation", 5)
	parent.add_child(frame)
	stash = VBoxContainer.new()
	stash.name = "InactivePageControls"
	stash.hide()
	frame.add_child(stash)
	for child in snapshot:
		child.hide()
	heading = _label(frame, "", GOLD, 21)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status = _label(frame, "", MUTED, 13)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _prepare_paging() -> void:
	page_controls = HBoxContainer.new()
	page_controls.name = "RoutinePageNavigation"
	frame.add_child(page_controls)
	back_page = _button(page_controls, "‹  Prev", _shift_page.bind(-1), "RoutinePrevPage")
	page_count = _label(page_controls, "", GOLD, 13)
	page_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_page = _button(page_controls, "Next  ›", _shift_page.bind(1), "RoutineNextPage")


func _move(node: Control, to: Control) -> void:
	if node.get_parent() != to:
		node.reparent(to, false)
	node.show()


func _daily_button(group: HBoxContainer, name_text: String, tab: int, id: String) -> Button:
	var button := _button(group, name_text, _switch_section.bind(tab), id)
	button.toggle_mode = true
	return button


func _build_daily(state: Dictionary, lead: String, location: String, maximum: int,
		gold: int, ledger: Dictionary, descriptions: Dictionary, party: Array) -> void:
	# Keep only authoritative buttons. Older prototypes contributed *layout*
	# containers too, whose minimum sizes should not leak into the new scene.
	var authored := outer.find_children("*", "Button", true, false)
	for node in authored.duplicate():
		if node.name == "Daily_Save" or node.name == "DailyNavigation_Daily_Save":
			# The latest campaign shell provides the global Pause menu.
			authored.erase(node)
			node.hide()
	record = outer.find_child("AdventureRewardCard", true, false) as Control
	var helpers := outer.find_child("DailyVisitingHelpersBubble", true, false) as Control
	var news := outer.find_child("DailyLastActivityBubble", true, false) as Control
	var gauge := outer.find_child("HouseholdHungerBar", true, false) as ProgressBar
	var household_status := ""
	if gauge != null and gauge.get_index() + 1 < gauge.get_parent().get_child_count():
		var label := gauge.get_parent().get_child(gauge.get_index() + 1) as Label
		if label != null:
			household_status = label.text
	var metrics: Array[Control] = []
	for id in ["DailyEconomyBubble", "DailyHomesteadBubble"]:
		var info := outer.find_child(id, true, false) as Control
		if info != null:
			metrics.append(info)

	var hunt := outer.find_child("Daily_Hunt", true, false) as Button
	var show_hunt := hunt != null and hunt.is_visible_in_tree()
	_setup(outer)
	heading.text = location + "  ·  Optional free time" if optional_homestead else "DAILY ROUTINE   ·   " + location
	stat_state = "Day %d   •   %d / %d daily actions" % [int(state.get("day", 1)), int(state.get("actions_left", 0)), maximum]
	for entry in party:
		resource_text += "%s  •  Lv %d  •  %d/%d HP\n" % [entry["name"], entry["level"], entry["hp"], entry["max_hp"]]
	if resource_text.is_empty():
		resource_text = "%s  •  Lv %d  •  %d/%d HP\n" % [lead, state.get("level", 1), state.get("hp", 0), state.get("max_hp", 100)]
	resource_text += "\n%d EXP   •   %d Supplies\n%d Gold   •   %d/%d Food" % [state.get("xp", 0), state.get("supplies", 0), gold, ledger.get("food", 0),ledger.get("capacity",99)]
	if not household_status.is_empty():
		resource_text += "\n" + household_status
	status.text = stat_state
	var hunger := _label(frame, "%s  •  %d HP   |   %d Food   •   %d Gold   |   Shared hunger %d/%d" % [
		lead, state.get("hp", 0), ledger.get("food", 0), gold, ledger.get("hunger", 0), int(gauge.max_value) if gauge != null else 100], MUTED, 13)
	hunger.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if gauge != null:
		_move(gauge, frame)
		gauge.custom_minimum_size = Vector2(0, 6)
		gauge.add_theme_stylebox_override("fill", _style(Color("#a46d74"), Color("#a46d74"), 0))
		gauge.add_theme_stylebox_override("background", _style(Color("#2a3245"), Color("#666070"), 0))
	tabs = HBoxContainer.new()
	frame.add_child(tabs)
	main_tab = _daily_button(tabs, "Today", 0, "RoutineTodayTab")
	extra_tab = _daily_button(tabs, "Manage", 1, "RoutineManageTab")
	journal_tab = _daily_button(tabs, "Journal", 2, "RoutineJournalTab")
	center = BoxContainer.new()
	center.name = "DailyBoard"
	center.add_theme_constant_override("separation", 10)
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(center)
	sidebar = PanelContainer.new()
	sidebar.name = "DesktopPartyLedger"
	sidebar.custom_minimum_size.x = 185
	sidebar.add_theme_stylebox_override("panel", _style(Color("#17223a"), Color("#897758"), 10))
	center.add_child(sidebar)
	var ledger_body := VBoxContainer.new()
	sidebar.add_child(ledger_body)
	_label(ledger_body, "ACTIVE PARTY", GOLD, 14)
	_label(ledger_body, resource_text, MUTED, 14)
	article = VBoxContainer.new()
	article.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article.add_theme_constant_override("separation", 5)
	center.add_child(article)
	grid = GridContainer.new()
	grid.name = "RoutineActionTiles"
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	article.add_child(grid)
	var action_set: Array[Control] = []
	var extra_set: Array[Control] = []
	var jot: Array[Control] = []
	var top_by_id := {}
	var ordinary: Button
	var bedtime: Button
	for node in authored:
		if node.name == "Daily_Hunt" and not show_hunt:
			continue
		var b := node as Button
		var id := str(b.name)
		var legacy := b.text
		if id in ["ArcOneContinueStory", "CliffsideContinueStory"]:
			story_button = b
			continue
		if id == "Daily_NewOrdinaryDay":
			ordinary = b
		if id == "Daily_Bedtime":
			bedtime = b
		if GROUP_FIRST.has(id):
			top_by_id[id] = b
		elif id.begins_with("Daily_action_"):
			action_set.append(b)
		else:
			extra_set.append(b)
		var stamp := b.get_parent().find_child("ActivitySymbol", true, false) as TextureRect
		if stamp != null:
			b.icon = stamp.texture
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 17)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_move(b, stash)
		_button_skin(b)
		if descriptions.has(id):
			var detail: Dictionary = descriptions[id]
			var compact_name: String = str({
				"Daily_action_explore": "Explore", "Daily_action_explore_safely": "Observe Town",
				"Daily_action_care": "Care for Haniel", "Daily_action_woodwork": "Woodwork",
				"Daily_action_garden": "Garden", "Daily_action_reflect": "Reflect"
			}.get(id, str(detail.get("title", "")).to_lower().capitalize()))
			if detail.has("compact_title"): compact_name = str(detail.compact_title)
			var fee := str(detail["cost"]).to_lower().capitalize()
			if id == "Daily_Hunt":
				fee = "No daily action" if optional_homestead else "Free"
			if id in ["Daily_action_explore", "Daily_action_explore_safely"]:
				fee = "Browse free"
			if optional_homestead and id == "Daily_action_train":
				fee = "%s only" % fee
			b.text = compact_name + "\n" + fee
			var note := "%s · %s" % [detail["cost"], detail["description"]]
			b.tooltip_text = note if b.tooltip_text.is_empty() else "%s\n%s" % [note, b.tooltip_text]
		elif SHORT_WORDS.has(id):
			b.text = SHORT_WORDS[id]
			if id == "HouseholdShareMeal":
				b.text += "\n1 Food only" if optional_homestead else "\n1 Food"
			if b.tooltip_text.is_empty():
				b.tooltip_text = legacy
		elif not legacy in ["OPEN", "UNAVAILABLE"]:
			b.text = legacy.split("  •  ")[0].capitalize()
			b.tooltip_text = legacy
		else:
			var wrapper := outer.find_child("DailyNavigation_" + id, true, false)
			if wrapper != null:
				b.text = (wrapper.get_child(0).get_child(0) as Label).text.to_lower().capitalize()
	var ordered: Array[Control] = []
	for id in GROUP_FIRST:
		if top_by_id.has(id):
			ordered.append(top_by_id[id])
	ordered.append_array(action_set)
	if ordinary != null:
		extra_set.erase(ordinary)
		ordered.push_front(ordinary)
	if story_button == null and bedtime != null:
		extra_set.erase(bedtime)
		story_button = bedtime
	controls.append_array(ordered)
	controls.append_array(extra_set)
	set_meta("groups", [ordered, extra_set])
	if record != null:
		_move(record, stash)
		jot.append(record)
	if news != null and record == null:
		_move(news, stash)
		jot.append(news)
	if helpers != null:
		_move(helpers, stash)
		jot.append(helpers)
	for widget in outer.get_children():
		if widget is HBoxContainer and widget != tabs and widget.is_ancestor_of(frame) == false:
			_move(widget, stash)
			jot.append(widget as Control)
	var journal_stats := VBoxContainer.new()
	stash.add_child(journal_stats)
	_label(journal_stats, "PARTY & RESOURCES", GOLD, 14)
	_label(journal_stats, resource_text, MUTED, 14)
	jot.append(journal_stats)
	for item in metrics:
		_move(item, stash)
		jot.append(item)
	set_meta("journal", jot)
	if record != null:
		section = 2
	_prepare_paging()
	daily_footer = HBoxContainer.new()
	daily_footer.name = "RoutineFixedFooter"
	daily_footer.add_theme_constant_override("separation", 6)
	frame.add_child(daily_footer)
	_move(page_controls, daily_footer)
	page_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if story_button != null:
		_move(story_button, daily_footer)
		if story_button.tooltip_text.is_empty():
			story_button.tooltip_text = story_button.text
		story_button.text = "Go to Bed" if story_button.name == "Daily_Bedtime" else str(
			story_button.get_meta("routine_story_label", "Continue Story"))
		_button_skin(story_button, true)
		if story_button.has_meta("routine_story_label"):
			story_button.add_theme_stylebox_override("normal", _style(Color("#d8b77a"), Color("#ffe4a9"), 5.0))
			story_button.add_theme_stylebox_override("hover", _style(Color("#ffe0a3"), Color("#fff0c6"), 5.0))
			story_button.add_theme_stylebox_override("pressed", _style(Color("#b8945e"), Color("#ffe4a9"), 5.0))
			for state_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				story_button.add_theme_color_override(state_name, Color("#221b20"))
	_layout()


func _build_pages(list: VBoxContainer, back: Button, extra: Array) -> void:
	var existing := list.get_children()
	_setup(list)
	heading.text = (existing[0] as Label).text
	status.text = (existing[1] as Label).text
	article = VBoxContainer.new()
	article.name = "PagedEntries"
	article.size_flags_vertical = Control.SIZE_EXPAND_FILL
	article.add_theme_constant_override("separation", 5)
	frame.add_child(article)
	var footer_items := [back]
	for id in extra:
		var action := list.find_child(id, true, false) as Button
		if action != null:
			footer_items.push_front(action)
	for i in range(2, existing.size()):
		var node := existing[i] as Control
		if node == null or node in footer_items:
			continue
		if node is Button:
			_button_skin(node)
		elif node is Label:
			node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			node.add_theme_font_size_override("font_size", 14)
		elif node is ProgressBar:
			node.custom_minimum_size = Vector2(0, 20)
		_move(node, stash)
		controls.append(node)
	_prepare_paging()
	var footer := HBoxContainer.new()
	footer.name = "RoutineFixedFooter"
	footer.add_theme_constant_override("separation", 5)
	frame.add_child(footer)
	for node in footer_items:
		_move(node, footer)
		_button_skin(node, node != back)
	back.tooltip_text = back.text
	back.text = "Back"
	_layout()


func _switch_section(tab: int) -> void:
	section = tab
	page = 0
	pages.clear()
	_layout()


func _shift_page(delta: int) -> void:
	page = clampi(page + delta, 0, pages.size() - 1)
	_render()


func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(frame):
		return
	var viewport_size := viewport.get_visible_rect().size
	mobile = viewport_size.x <= 820.0 or viewport_size.y <= 440.0 or OS.has_feature("mobile")
	var width := minf(viewport_size.x - 12.0, 580.0 if mobile else 1060.0)
	var short := viewport_size.y <= 440.0
	var padding := 6 if short else (8 if mobile else 13)
	var screen_height := minf(viewport_size.y - 12.0, 500.0 if mobile else 520.0)
	shell.custom_minimum_size = Vector2(width, screen_height)
	scroller.custom_minimum_size = Vector2(width, screen_height)
	scroller.get_parent().custom_minimum_size = Vector2(width, 0)
	shell.add_theme_stylebox_override("panel", _style(INK, GOLD, padding))
	outer.add_theme_constant_override("separation", 0)
	heading.add_theme_font_size_override("font_size", 16 if short else (20 if mobile else 23))
	status.add_theme_font_size_override("font_size", 12 if short else 13)
	var selected: Control = viewport.gui_get_focus_owner()
	focused_name = str(selected.name) if selected != null and frame.is_ancestor_of(selected) else ""
	var anchor: Control
	if page < pages.size() and not pages[page].is_empty():
		anchor = pages[page][0]
		if selected != null and selected in pages[page]:
			anchor = selected
	pages.clear()
	if grid != null:
		sidebar.visible = not mobile
		grid.columns = 3
		for button in controls:
			_button_skin(button as Button, false, 13 if mobile else 15)
			button.custom_minimum_size.y = 52.0 if mobile else 66.0
		if section == 2:
			var journal: Array = get_meta("journal", [])
			for item in journal:
				pages.append([item])
		else:
			var group: Array = get_meta("groups")[section]
			for i in range(0, group.size(), 6):
				pages.append(group.slice(i, i + 6))
		main_tab.set_pressed_no_signal(section == 0)
		extra_tab.set_pressed_no_signal(section == 1)
		journal_tab.set_pressed_no_signal(section == 2)
	else:
		# Packing is conservative: allow room for title/subtitle, persistent
		# footer and paging controls, then measure each block at the panel width.
		var readable := width - padding * 2.0
		var budget := maxf(90, screen_height - (161.0 if short else 176.0))
		var current: Array = []
		var used := 0.0
		for node in controls:
			var height := node.get_combined_minimum_size().y
			if node is Label:
				var label := node as Label
				var points := label.get_theme_font_size("font_size")
				height = label.get_theme_font("font").get_multiline_string_size(label.text,
					HORIZONTAL_ALIGNMENT_LEFT, readable, points).y + 8.0
			elif node is Button:
				height = maxf(48.0, height)
			if not current.is_empty() and used + height + 5.0 > budget:
				pages.append(current)
				current = []
				used = 0.0
			current.append(node)
			used += height + 5.0
		if not current.is_empty():
			pages.append(current)
	if pages.is_empty():
		pages.append([])
	page = clampi(page, 0, pages.size() - 1)
	if anchor != null:
		for i in pages.size():
			if anchor in pages[i]:
				page = i
				break
	_render()


func _render() -> void:
	for child in article.get_children():
		if child != grid:
			_move(child, stash)
	if grid != null:
		for child in grid.get_children():
			_move(child, stash)
		grid.visible = section != 2
	for node in pages[page]:
		_move(node, grid if grid != null and section != 2 else article)
		if node is Button and str(node.name) == focused_name and not node.disabled:
			node.grab_focus()
	page_controls.visible = pages.size() > 1
	if daily_footer != null:
		daily_footer.visible = pages.size() > 1 or story_button != null
	page_count.text = "%d / %d" % [page + 1, pages.size()]
	back_page.disabled = page <= 0
	next_page.disabled = page >= pages.size() - 1
