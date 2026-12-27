extends Control
const Audio := preload("res://scripts/core/combat_audio.gd")
const AudioCredits := preload("res://scripts/core/audio_credits.gd")
const CrossTeams := preload("res://scripts/core/cross_team_select.gd")
## Front door only. It delegates all save/campaign settings to the live game.
const ART := "res://assets/paleverse/campaign_title.webp"
const CHANNEL_URL := "https://www.youtube.com/@Thepalehorsemanreads"
const PAPER := Color("#fff6e5")
const GOLD := Color("#e6c38a")
const MUTED := Color("#bec7d7")

var game: Control
var page := "main"
var collection_page := 0
var stack: VBoxContainer
var panel: Control
var buttons: Array[Button] = []
var metric := 1.0
var mode := "wide"
var compact := false
var dense := false
var action_height := 44.0
var column_width := 0.0
var layout_queued := false


func setup(host: Control) -> void:
	game = host
	name = "TitleHome"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	resized.connect(_queue_layout)
	hide()


func open() -> void:
	page = "main"
	collection_page = 0
	show()
	_layout()


func refresh() -> void:
	if visible:
		_layout()


func _queue_layout() -> void:
	if layout_queued or not visible:
		return
	layout_queued = true
	_layout.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if visible and page != "main" and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_go("credits" if page == "audio_credits" else "main")


func _screen_factor() -> float:
	var win := get_viewport() as Window
	if win == null or size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return 1.0 / clampf(minf(win.size.x / size.x, win.size.y / size.y), 0.20, 1.0)


func _art_rect() -> Rect2:
	const ASPECT := 16.0 / 9.0
	if mode == "portrait":
		# Never put a menu over a face. On a tall phone, art goes above it.
		var cap := size.y - (269.0 if compact else 425.0) * metric
		var h := minf(size.x / ASPECT, maxf(105.0 * metric, cap))
		return Rect2((size.x - h * ASPECT) * 0.5, 0, h * ASPECT, h)
	if mode == "low":
		var w := maxf(size.x * 0.45, size.x - 257.0 * metric)
		var h := minf(size.y, w / ASPECT)
		return Rect2((w - h * ASPECT) * 0.5, (size.y - h) * 0.5, h * ASPECT, h)
	var fit := minf(size.x / ASPECT, size.y)
	var w := fit * ASPECT
	return Rect2(0, (size.y - fit) * 0.5, w, fit)


func _paint_backdrop(placement: Rect2) -> void:
	var base := ColorRect.new()
	base.color = Color("#0c1320")
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists(ART, "Texture2D"):
		var backdrop := TextureRect.new()
		backdrop.name = "TitleIllustration"
		backdrop.texture = load(ART) as Texture2D
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(backdrop)
		backdrop.position = placement.position
		backdrop.size = placement.size
	if mode != "wide":
		return
	var edge := placement.position.x + placement.size.x * 0.715
	var shadow := TextureRect.new()
	shadow.name = "TitleRightShade"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.027, 0.045, 0.077, 0.0))
	gradient.set_color(1, Color(0.031, 0.056, 0.095, 0.78))
	var strip := GradientTexture2D.new()
	strip.gradient = gradient
	strip.width = 320
	strip.height = 8
	strip.fill_to = Vector2(1, 0)
	shadow.texture = strip
	add_child(shadow)
	shadow.position = Vector2(edge, 0)
	shadow.size = Vector2(maxf(1.0, size.x - edge), size.y)


func _layout() -> void:
	layout_queued = false
	if not visible or size.x < 1 or size.y < 1:
		return
	if page == "collection":
		if get_node_or_null("CrossTeamSelect") != null:
			return
		for node in get_children():
			remove_child(node)
			node.queue_free()
		buttons.clear()
		stack = null
		panel = null
		var picker := CrossTeams.new()
		picker.closed.connect(_go.bind("main"))
		add_child(picker)
		return
	var previous := get_viewport().gui_get_focus_owner()
	var previous_name := StringName("") if previous == null else previous.name
	for node in get_children():
		remove_child(node)
		node.queue_free()
	buttons.clear()
	metric = _screen_factor()
	var physical := size / metric
	mode = "portrait" if size.x < size.y * 1.22 else ("low" if physical.y < 345.0 else "wide")
	compact = physical.y < 590.0
	dense = physical.y < 420.0 or (mode == "portrait" and physical.y < 730.0)
	action_height = 41 if mode == "low" else 44
	var placement := _art_rect()
	_paint_backdrop(placement)
	panel = Control.new()
	panel.name = "TitleMenuColumn"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	stack = VBoxContainer.new()
	stack.name = "TitleMenuActions"
	var gap := 2.0 if dense and page in ["credits", "audio_credits"] else (4.0 if compact else 8.0)
	stack.add_theme_constant_override("separation", roundi(gap * metric))
	panel.add_child(stack)
	stack.resized.connect(_center_menu)
	var inset := (14.0 if compact else 24.0) * metric
	var start := placement.end.x + inset if mode == "low" else placement.position.x + placement.size.x * 0.753
	if mode == "portrait":
		column_width = minf(455.0 * metric, size.x - inset * 2.0)
	else:
		column_width = minf((330.0 if not compact else 289.0) * metric, size.x - start - inset)
		column_width = maxf(167.0 * metric, column_width)
	panel.position = Vector2((size.x - column_width) * 0.5 if mode == "portrait" else size.x - inset - column_width, 0)
	panel.size = Vector2(column_width, size.y)
	stack.custom_minimum_size.x = column_width
	stack.size.x = column_width
	stack.set_meta(&"art_bottom", placement.end.y)
	match page:
		"continue": _continue_menu()
		"slots": _slots_menu()
		"collection": _collection()
		"credits": _credits()
		"audio_credits": _audio_credits()
		_: _main()
	_center_menu()
	_connect_focus(previous_name)


func _center_menu() -> void:
	if not is_instance_valid(stack) or not is_instance_valid(panel):
		return
	var art_bottom: float = float(stack.get_meta(&"art_bottom", 0.0))
	var min_top := art_bottom + 7.0 * metric if mode == "portrait" else 3.0 * metric
	var vertical := (size.y + (art_bottom if mode == "portrait" else 0.0) - stack.size.y) * 0.5
	stack.position = Vector2(0.0, maxf(min_top, vertical))


func _label(words: String, point: float, tint: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = column_width
	l.add_theme_font_size_override("font_size", roundi(point * metric))
	l.add_theme_color_override("font_color", tint)
	l.add_theme_color_override("font_outline_color", Color("#080c16"))
	l.add_theme_constant_override("outline_size", maxi(2, roundi(3 * metric)))
	stack.add_child(l)
	return l


func _rule() -> void:
	var line := ColorRect.new()
	line.color = Color("#aa927a9c")
	line.custom_minimum_size.y = metric
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(line)


func _skin(fill: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(maxi(1, roundi(metric)))
	box.set_corner_radius_all(roundi(7.0 * metric))
	box.set_content_margin_all(4.0 * metric)
	return box


func _button(id: String, display: String, callback: Callable, parent: Control = null, accent: bool = false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = display
	b.custom_minimum_size.y = action_height * metric
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _skin(Color("#131d2cbb"), Color("#d5b17c") if accent else Color("#d2c0a577")))
	b.add_theme_stylebox_override("hover", _skin(Color("#26384ceb"), GOLD))
	b.add_theme_stylebox_override("pressed", _skin(Color("#423b42ee"), GOLD))
	b.add_theme_stylebox_override("focus", _skin(Color.TRANSPARENT, Color("#fff1cc")))
	b.add_theme_stylebox_override("disabled", _skin(Color("#141d2960"), Color("#8e9aa348")))
	b.add_theme_color_override("font_color", GOLD if accent else PAPER)
	b.add_theme_color_override("font_disabled_color", Color("#c8cad1"))
	b.add_theme_font_size_override("font_size", roundi((14.0 if compact else 16.0) * metric))
	b.pressed.connect(Audio.play_ui.bind(self))
	b.pressed.connect(callback)
	(stack if parent == null else parent).add_child(b)
	buttons.append(b)
	return b


func _main() -> void:
	var saves: Array = game.call("_title_available_saves")
	var title_size := 24.0 if compact else 31.0
	if physical_column() < 220.0:
		title_size = 19.0
	var brand := _label("PALE HORSEMAN", 13.0 if compact else 16.0, GOLD)
	brand.name = "TitleBrand"
	var title := _label("BEYOND THE PAGE", title_size)
	title.name = "TitleGameName"
	_rule()
	var grid := GridContainer.new()
	grid.columns = 2 if dense else 1
	grid.add_theme_constant_override("h_separation", roundi(6 * metric))
	grid.add_theme_constant_override("v_separation", roundi((4.0 if compact else 7.0) * metric))
	stack.add_child(grid)
	var resume := _button("TitleContinue", "Continue", _resume, grid, true)
	resume.disabled = saves.is_empty()
	resume.tooltip_text = "Start a campaign first." if saves.is_empty() else "Return to a saved campaign."
	_button("TitleCampaigns", "Campaigns", game._title_campaigns, grid)
	_button("TitleCollection", "Roster & Teams", _go.bind("collection"), grid)
	_button("TitleSettings", "Settings", game._title_settings, grid)
	_button("TitleSaveSlots", "Save Slot %d" % game._title_slot_number(), _go.bind("slots"), grid)
	_button("TitleCredits", "Credits", _go.bind("credits"), grid)
	_rule()
	var stories := _button("TitleOriginalStories", "Discover the Original Stories", _open_channel, null, true)
	stories.tooltip_text = CHANNEL_URL
	stories.accessibility_name = "Discover the Original Stories on YouTube, The Pale Horseman Reads"
	if not compact:
		_label("The Pale Horseman Reads", 13.0, MUTED)


func physical_column() -> float:
	return column_width / metric


func _resume() -> void:
	var saves: Array = game.call("_title_available_saves")
	if saves.size() == 1:
		game.call("_title_continue", str(saves[0]["id"]))
	elif saves.size() > 1:
		_go("continue")


func _slots_menu() -> void:
	_label("SAVE SLOTS", 22.0, GOLD)
	_label("Select a profile. Campaign saves stay separate.", 13.0, MUTED)
	for slot in range(1, 4):
		var button := _button("TitleSlot%d" % slot, game._title_slot_label(slot), game._title_set_slot.bind(slot))
		button.tooltip_text = "Load this slot. Other slots are not modified."
	_button("TitleBack", "Back", _go.bind("main"))


func _continue_menu() -> void:
	_label("Continue", 25.0, GOLD)
	_label("Choose a saved campaign.", 14.0, MUTED)
	for slot: Dictionary in game.call("_title_available_saves"):
		_button("TitleResume_" + str(slot["id"]), str(slot["name"]), game._title_continue.bind(slot["id"]))
	_button("TitleBack", "Back", _go.bind("main"))


func _collection() -> void:
	var entries: Array = game.call("_title_collection")
	_label("Character Collection", 21.0 if compact else 25.0, GOLD)
	_label("Characters you’ve reached in your campaigns.", 14.0, MUTED)
	var per_page := 2 if compact else 3
	var total := maxi(1, ceili(float(entries.size()) / per_page))
	collection_page = clampi(collection_page, 0, total - 1)
	for i in range(collection_page * per_page, mini((collection_page + 1) * per_page, entries.size())):
		var entry: Dictionary = entries[i]
		var name_text := str(entry["name"])
		if entry.has("level"):
			name_text += " (Lv %d)" % int(entry["level"])
		_label("%s  ·  %s" % [name_text, entry["campaign"]], 15.0)
	if entries.is_empty():
		_label("Start a campaign to meet its cast.", 14.0)
	if total > 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", roundi(6.0 * metric))
		stack.add_child(row)
		var previous := _button("TitleCollectionPrev", "‹ Prev", _collection_step.bind(-1), row)
		var next := _button("TitleCollectionNext", "Next ›", _collection_step.bind(1), row)
		previous.disabled = collection_page == 0
		next.disabled = collection_page >= total - 1
		_label("%d / %d" % [collection_page + 1, total], 13.0, GOLD)
	_button("TitleBack", "Back", _go.bind("main"))


func _credits() -> void:
	_label("Credits", 25.0, GOLD)
	_label("Original stories and world", 15.0, MUTED)
	_label("The Pale Horseman Reads", 19.0)
	_rule()
	_label("Built with Godot Engine.", 14.0, MUTED)
	_button("TitleCreditsStories", "Visit the original stories", _open_channel, null, true)
	_button("TitleAudioCredits", "Audio credits", _go.bind("audio_credits"))
	_button("TitleBack", "Back", _go.bind("main"))


func _audio_credits() -> void:
	_label("Audio credits", 19.0 if compact else 25.0, GOLD)
	_label("Freesound · CC BY 4.0", 13.0, MUTED)
	for i in AudioCredits.ATTRIBUTIONS.size():
		var entry: Dictionary = AudioCredits.ATTRIBUTIONS[i]
		var source := _button("TitleAudioSource%d" % i, "%s\n%s" % [entry.title, entry.author], _open_credit_link.bind(entry.url))
		source.tooltip_text = entry.url
	_label(AudioCredits.MODIFICATIONS, 12.0, MUTED)
	var license := _button("TitleAudioLicense", "CC BY 4.0 license", _open_credit_link.bind(AudioCredits.LICENSE_URL))
	license.tooltip_text = AudioCredits.LICENSE_URL
	_button("TitleAudioBack", "Back", _go.bind("credits"))


func _open_credit_link(url: String) -> void:
	OS.shell_open(url)


func _collection_step(amount: int) -> void:
	collection_page += amount
	_layout()


func _open_channel() -> void:
	OS.shell_open(CHANNEL_URL)


func _go(next: String) -> void:
	page = next
	if page == "collection":
		collection_page = 0
	_layout()


func _connect_focus(previous_name: StringName) -> void:
	var choices := buttons.filter(func(button: Button) -> bool: return not button.disabled)
	for i in choices.size():
		var b: Button = choices[i]
		b.focus_previous = b.get_path_to(choices[posmod(i - 1, choices.size())])
		b.focus_next = b.get_path_to(choices[(i + 1) % choices.size()])
	if choices.is_empty():
		return
	for b: Button in choices:
		if b.name == previous_name:
			b.grab_focus()
			return
	choices[0].grab_focus()
