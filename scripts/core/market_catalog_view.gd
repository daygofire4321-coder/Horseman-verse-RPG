extends PanelContainer
const Audio := preload("res://scripts/core/combat_audio.gd")
## One fixed-size shop frame with distinct PC, portrait, and short-landscape layouts.
## Page/selection state is UI-only. Prices, items, wallet and commits stay in the game.

const GOLD := Color("#e9cc89")
const INK := Color("#141725")
const SOFT := Color("#d1dbea")
const STAR := "✦"

var model: Dictionary
var state: Dictionary
var host_body: Control
var old_min: Vector2
var column: VBoxContainer
var choices: VBoxContainer
var details: VBoxContainer
var purchase: Button
var notice: Label
var visible_items: Array[Dictionary] = []
var row_buttons: Array[Button] = []
var page := 0
var category := ""
var selected := ""
var mobile := false
var short := false
var portrait := false
var gutter := 8
var action_height := 44.0
var _layout_pending := false


func _ready() -> void:
	get_viewport().size_changed.connect(_schedule_fit)
	tree_exiting.connect(_restore_host)
	_fit()


func _restore_host() -> void:
	if is_instance_valid(host_body):
		host_body.custom_minimum_size = old_min


func _schedule_fit() -> void:
	if not _layout_pending:
		_layout_pending = true
		_fit.call_deferred()


func _fit() -> void:
	_layout_pending = false
	if not is_inside_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var focus_id := str(focused.name) if is_instance_valid(focused) and is_ancestor_of(focused) else ""
	var viewport := get_viewport_rect().size
	var native_mobile := OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	short = viewport.y <= 440.0
	mobile = native_mobile or viewport.x <= 820.0 or short
	portrait = mobile and viewport.y >= 470.0 and viewport.x < 720.0
	gutter = 8 if mobile else 14
	action_height = 44.0 if mobile else 40.0
	var shell_width := minf(viewport.x - 14.0, 1120.0)
	host_body.custom_minimum_size = Vector2(shell_width, 0)
	custom_minimum_size = Vector2(shell_width, minf(viewport.y - 14.0, 750.0))
	add_theme_stylebox_override("panel", _box(Color(INK, 0.94), Color("#9f7950"), gutter, 11))
	for child in get_children():
		remove_child(child)
		child.queue_free()
	column = _stack(self, 4 if short else 8)
	var heading := _row(column, 4)
	var actor_path:=str(model.get("workshop_actor",""))
	if not actor_path.is_empty() and not short and not portrait:
		var actor:=TextureRect.new()
		actor.texture=load(actor_path) if ResourceLoader.exists(actor_path,"Texture2D") else null
		actor.custom_minimum_size=Vector2(36,36);actor.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		actor.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;actor.mouse_filter=Control.MOUSE_FILTER_IGNORE
		heading.add_child(actor)
	# A clipped Label has a one-pixel minimum width. With the expanding
	# title it used to shrink the wallet to an invisible sliver, sometimes
	# under Pause. Keep the live balance untruncated on the safe left.
	var balance := PanelContainer.new()
	balance.name = "MarketGoldBadge"
	balance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balance.add_theme_stylebox_override("panel", _box(Color("#30261b"), GOLD, 2, 5))
	heading.add_child(balance)
	var wallet := _label(balance, "Gold: %d" % int(model.wallet), 14 if mobile else 18, GOLD)
	wallet.name = "MarketGoldBalance"
	wallet.clip_text = false
	wallet.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	wallet.tooltip_text = "Available gold"
	wallet.accessibility_name = wallet.text
	var title := _label(heading, STAR + "  " + str(model.title), 18 if mobile else 25, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice = _label(column, str(model.get("notice", "")), 12 if short else 14, GOLD)
	notice.custom_minimum_size.y = 18 if short else 22
	notice.tooltip_text = notice.text
	if str(model.mode) in ["market", "station", "quest"]:
		_market()
	else:
		_catalog(viewport)
	if focus_id != "":
		var new_focus := find_child(focus_id, true, false) as Control
		if new_focus != null and new_focus.is_visible_in_tree():
			new_focus.grab_focus.call_deferred()


func _market() -> void:
	# Keep the town image visible with a compact, extensible destination deck.
	var viewport := get_viewport_rect().size
	var stacked := portrait or viewport.x < 600.0
	var layout: BoxContainer = _stack(column, 5) if stacked else _row(column, gutter)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var art:Control
	var factory:Callable=model.get("preview_factory",Callable())
	var workshop:=bool(model.get("workshop",false)) and factory.is_valid()
	if factory.is_valid():
		art=factory.call()
	else:
		var texture:=TextureRect.new()
		texture.name="TownIllustration"
		texture.texture=model.get("portrait",model.get("town_art")) as Texture2D
		texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter=Control.MOUSE_FILTER_IGNORE
		art=texture
	art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	art.size_flags_vertical=Control.SIZE_EXPAND_FILL
	art.size_flags_stretch_ratio=2.25 if workshop else 1.5
	if stacked:
		art.custom_minimum_size.y=66 if short else 104
	if str(model.mode)=="quest" and short and stacked:
		art.custom_minimum_size.y=48
		art.size_flags_stretch_ratio=0.5
	if factory.is_valid() and stacked:
		art.custom_minimum_size.y=140 if short else 180
		art.size_flags_stretch_ratio=1.4
	layout.add_child(art)
	var routes := _stack(layout, 4)
	routes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	routes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if str(model.mode) == "quest":
		var words := _label(routes, str(model.get("body", "")), 14 if mobile else 18, SOFT)
		words.name = "BountyDialogue"
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.clip_text = false
		words.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if workshop else Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 3 if portrait and bool(model.get("homestead_map",false)) else (1 if workshop and not mobile else 2)
	grid.add_theme_constant_override("h_separation", 5 if mobile else 9)
	grid.add_theme_constant_override("v_separation", 5 if mobile else 9)
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if workshop else Control.SIZE_EXPAND_FILL
	routes.add_child(grid)
	var destinations: Array = model.destinations
	if str(model.mode) == "station" and destinations.is_empty():
		var board := _label(routes, "Quest Board", 19 if mobile else 25, GOLD)
		board.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var blank := _label(routes, str(model.get("empty", "No requests posted yet.")), 14 if mobile else 18, SOFT)
		blank.name = "GuardStationEmptyBoard"
		blank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		blank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		blank.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blank.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.hide()
	var capacity := (4 if short else 10) if bool(model.get("homestead_map",false)) else (4 if short and stacked and destinations.size() > 6 else 8)
	# A fourth 44px destination row plus paging can push Back beyond short screens.
	# Keep the real town controls full-sized and page extra destinations instead.
	if str(model.mode) == "market" and short and viewport.y < 350.0:
		capacity = 2 if stacked else 6
	var count := maxi(1, ceili(float(destinations.size()) / capacity))
	var town_page := clampi(int(state.get("town_page", 0)), 0, count - 1)
	for i in range(town_page * capacity, mini((town_page + 1) * capacity, destinations.size())):
		var entry: Dictionary = destinations[i]
		var button := _button(grid, str(entry.get("short_label",entry.label)) if portrait and bool(model.get("homestead_map",false)) else entry.label, entry.action, entry.id)
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if workshop else Control.SIZE_EXPAND_FILL
		button.tooltip_text = str(entry.get("hint", ""))
		button.disabled = bool(entry.get("disabled", false))
	if count > 1:
		var nav := _row(routes, 4)
		var prev := _button(nav, "‹ Prev", _town_page.bind(town_page - 1), "TownPrevious")
		var next := _button(nav, "Next ›", _town_page.bind(town_page + 1), "TownNext")
		prev.disabled = town_page == 0
		next.disabled = town_page == count - 1
	if workshop and not stacked:
		var spacer:=Control.new();spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL;routes.add_child(spacer)
	if not short:
		_label(column, str(model.subtitle), 14, SOFT)
	_button(column, "Back to Town" if str(model.mode) == "station" else str(model.get("back_label", "Back")), model.back, str(model.get("back_id","MarketBack")))


func _town_page(index: int) -> void:
	state["town_page"] = index
	_fit()


func _catalog(viewport: Vector2) -> void:
	var intro_parent: Node = column
	if portrait and model.get("portrait") is Texture2D and viewport.y >= 650.0:
		var intro := _row(column, 8)
		_portrait(intro, Vector2(76, 72))
		var intro_copy := _stack(intro, 3)
		intro_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intro_copy.alignment = BoxContainer.ALIGNMENT_CENTER
		_label(intro_copy, str(model.get("tagline", "")), 15, GOLD)
		intro_parent = intro_copy
	var header := _label(intro_parent, str(model.subtitle), 12 if short else 14, SOFT)
	header.tooltip_text = header.text
	var by_category: Dictionary = {"All": []}
	for item: Dictionary in model.items:
		by_category["All"].append(item)
		var group := str(item.get("group", ""))
		if not group.is_empty():
			if not by_category.has(group):
				by_category[group] = []
			by_category[group].append(item)
	category = str(state.get("category", "All"))
	if not by_category.has(category):
		category = "All"
	if by_category.size() > 1:
		var bar := _row(column, 3)
		for key: String in by_category:
			var caption := "Weapons" if mobile and key == "Weapons & Upgrades" else ("Supplies" if mobile and key == "Field Supplies" else key)
			var tab := _button(bar, caption, _choose_category.bind(key), "MarketCategory_" + key.replace(" ", ""))
			tab.toggle_mode = true
			tab.set_pressed_no_signal(category == key)
			if short:
				tab.custom_minimum_size.y = 36
			tab.tooltip_text = key
	var layout: BoxContainer
	if portrait:
		layout = _stack(column, gutter)
	else:
		layout = _row(column, gutter)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not mobile and model.get("portrait") is Texture2D:
		var merchant := _card(layout, 4)
		merchant.custom_minimum_size.x = 182
		var art := _portrait(merchant, Vector2.ZERO)
		art.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_label(merchant, str(model.get("tagline", "")), 12, SOFT)
	choices = _card(layout, 4)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details = _card(layout, 3 if short else 6)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var candidates: Array = by_category[category]
	var columns := 2 if portrait or (short and viewport.x >= 600.0) else 1
	var rows: int
	if short:
		rows = 2 if viewport.y >= 350.0 else 1
	elif portrait:
		rows = 2 if viewport.y >= 555.0 else 1
	else:
		rows = clampi(int((viewport.y - 230.0) / 55.0), 2, 8)
	var capacity := columns * rows
	var page_count := maxi(1, ceili(float(candidates.size()) / capacity))
	page = clampi(int(state.get("page", 0)), 0, page_count - 1)
	selected = str(state.get("selected", ""))
	if not state.has("page_focus"):
		for i in range(candidates.size()):
			if str(candidates[i].id) == selected:
				page = int(i / float(capacity))
				break
	state.erase("page_focus")
	state["page"] = page
	var item_grid := GridContainer.new()
	item_grid.columns = columns
	item_grid.add_theme_constant_override("h_separation", 4)
	item_grid.add_theme_constant_override("v_separation", 4)
	item_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices.add_child(item_grid)
	row_buttons.clear()
	visible_items.clear()
	for i in range(page * capacity, mini((page + 1) * capacity, candidates.size())):
		var item: Dictionary = candidates[i]
		var id := str(item.id)
		visible_items.append(item)
		var caption := "%s  ·  %d G" % [item.name, item.price]
		if portrait:
			caption = "%s\n%d G" % [item.name, item.price]
		elif short:
			caption = str(item.name)
		var button := _button(item_grid, caption, _choose_item.bind(id), "MarketSelect_" + id)
		button.tooltip_text = "%s · %d gold" % [item.name, item.price]
		if item.get("icon") is Texture2D:
			button.icon = item.icon
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 18)
			button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		row_buttons.append(button)
	if visible_items.is_empty():
		_label(item_grid, str(model.get("empty", "No offers here.")), 14, SOFT)
	if page_count > 1:
		var nav := _row(choices, 4)
		var prev := _button(nav, "‹ Prev", _change_page.bind(-1), "MarketPrevious")
		prev.disabled = page == 0
		var index := _label(nav, "%d / %d" % [page + 1, page_count], 13, GOLD)
		index.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var next := _button(nav, "Next ›", _change_page.bind(1), "MarketNext")
		next.disabled = page + 1 >= page_count
		if short:
			prev.custom_minimum_size.y = 36
			next.custom_minimum_size.y = 36
	var bottom := _row(column, gutter)
	_button(bottom, "Town", model.back, str(model.get("back_id","MarketBack")))
	purchase = _button(bottom, "Purchase", _commit_selection, "MarketCommit")
	purchase.size_flags_stretch_ratio = 2.0
	_choose_item(selected)


func _choose_category(key: String) -> void:
	if category == key:
		for child in find_children("MarketCategory_*", "Button", true, false):
			child.set_pressed_no_signal(str(child.name) == "MarketCategory_" + key.replace(" ", ""))
		return
	state["category"] = key
	state["selected"] = ""
	state["page"] = 0
	_fit()


func _change_page(direction: int) -> void:
	state["page"] = page + direction
	state["page_focus"] = true
	state["selected"] = ""
	_fit()
	if not row_buttons.is_empty():
		row_buttons[0].grab_focus.call_deferred()


func _choose_item(id: String) -> void:
	var item: Dictionary = {}
	for entry: Dictionary in visible_items:
		if str(entry.id) == id:
			item = entry
			break
	if item.is_empty() and not visible_items.is_empty():
		item = visible_items[0]
	selected = str(item.get("id", ""))
	state["selected"] = selected
	for i in range(row_buttons.size()):
		row_buttons[i].set_pressed_no_signal(str(visible_items[i].id) == selected)
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	var selling := str(model.mode) == "sell"
	purchase.name = ("MarketSell_" if selling else "MarketBuy_") + selected if selected != "" else "MarketCommit"
	purchase.disabled = selected == "" or bool(item.get("disabled", false))
	if selected.is_empty():
		purchase.text = "Sell" if selling else "Purchase"
		_label(details, "No items to show.", 14, SOFT)
		return
	var name_row := _row(details, 4)
	var title := _label(name_row, str(item.name), 16 if mobile else 21, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var description := _label(details, str(item.get("description", "")), 12 if mobile else 15, SOFT)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 3 if short else 5
	description.clip_text = false
	description.tooltip_text = description.text
	var effects := str(item.get("effects", ""))
	if not effects.is_empty():
		var breakdown := _label(details, effects, 12 if mobile else 14, GOLD)
		breakdown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		breakdown.max_lines_visible = 2
		breakdown.clip_text = false
		breakdown.tooltip_text = effects
	_label(details, "In bag: %d" % int(item.get("owned", 0)), 12 if mobile else 14, SOFT)
	var price := int(item.price)
	if selling:
		purchase.text = "Sell one  ·  %d G" % price
	else:
		purchase.text = ("Need %d G" if purchase.disabled else "Purchase  ·  %d G") % price


func _commit_selection() -> void:
	if selected != "" and not purchase.disabled:
		model.commit.call(selected)


func _portrait(parent: Node, minimum: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.name = "MerchantPortrait"
	art.texture = model.portrait
	art.custom_minimum_size = minimum
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art


func _button(parent: Node, caption: String, action: Callable, id: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size.y = action_height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size", 13 if mobile else 16)
	button.add_theme_color_override("font_color", SOFT)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", _box(Color("#242639"), Color("#816142"), 5, 6))
	button.add_theme_stylebox_override("pressed", _box(Color("#40313a"), GOLD, 5, 6))
	button.add_theme_stylebox_override("hover", _box(Color("#343747"), GOLD, 5, 6))
	button.add_theme_stylebox_override("disabled", _box(Color("#1c1e2a"), Color("#514237"), 5, 6))
	if action.is_valid():
		button.pressed.connect(Audio.play_ui.bind(self))
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(parent: Node, caption: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label


func _row(parent: Node, gap: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _stack(parent: Node, gap: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	parent.add_child(box)
	return box


func _card(parent: Node, gap: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box(Color("#1c2031"), Color("#654f3e"), 5 if short else 10, 8))
	parent.add_child(panel)
	return _stack(panel, gap)


func _box(fill: Color, edge: Color, margin: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
