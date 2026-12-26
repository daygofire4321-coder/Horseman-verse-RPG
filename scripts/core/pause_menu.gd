extends Control
## A non-gameplay overlay. The existing scene stays alive and paused; Resume
## does not rebuild it. All campaign persistence/navigation belongs to the host.
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const GameAudio := preload("res://scripts/core/game_audio.gd")
const TeamEditor := preload("res://scripts/core/pause_team_editor.gd")
const CORNER := "res://assets/ui/pause_brass_corner.png"
const PRESENTATION := "paleverse/accessibility/reduced_motion"
const GOLD := Color("#dfc185")
const PAPER := Color("#f5eddc")
const MUTED := Color("#bfc6d5")

class BrassTrim:
	extends Control
	var texture: Texture2D
	var inset := 3.0
	var detail_size := 35.0

	func _draw() -> void:
		if texture == null:
			return
		for i in 4:
			var horizontal := bool(i & 1)
			var vertical := bool(i & 2)
			draw_set_transform(Vector2(size.x - inset if horizontal else inset,
				size.y - inset if vertical else inset), 0.0,
				Vector2(-1 if horizontal else 1, -1 if vertical else 1))
			draw_texture_rect(texture, Rect2(Vector2.ZERO, Vector2.ONE * detail_size), false)
		draw_set_transform(Vector2.ZERO)


var host: Control
var trigger: Button
var shade: ColorRect
var card: PanelContainer
var detail: BrassTrim
var contents: VBoxContainer
var focus_cycle: Array[Control] = []
var prior_focus: Control
var last_game_focus: Control
var page := ""
var owns_pause := false
var title_surface := false
var title_direct_options := false
var volume := CombatAudio.DEFAULT_PERCENT
var music_volume := GameAudio.DEFAULT_PERCENT
var pending_options := false
var flush_timer: Timer
var option_status: Label
var error_text := ""
var metric := 1.0
var compact := false
var layout_width := 0.0
var policy: Dictionary = {}
var team := TeamEditor.new()


func setup(game: Control) -> void:
	host = game
	name = "PauseMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 120
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	volume = CombatAudio.saved_percent()
	CombatAudio.apply_percent(volume)
	music_volume = GameAudio.saved_percent()
	GameAudio.apply_percent(music_volume)
	var config := ConfigFile.new()
	if config.load(CombatAudio.PREFS) == OK:
		var saved: Variant = config.get_value("accessibility", "reduced_motion", null)
		if saved is bool:
			ProjectSettings.set_setting(PRESENTATION, saved)
	flush_timer = Timer.new()
	flush_timer.one_shot = true
	flush_timer.timeout.connect(_save_options)
	add_child(flush_timer)
	trigger = Button.new()
	trigger.name = "OpenPauseMenu"
	trigger.text = "Ⅱ"
	trigger.tooltip_text = "Pause or open options (Esc)"
	trigger.accessibility_name = "Pause or open options"
	trigger.pressed.connect(CombatAudio.play_ui.bind(self))
	trigger.pressed.connect(_open)
	add_child(trigger)
	shade = ColorRect.new()
	shade.name = "PauseInputShield"
	shade.color = Color("#080b15c8")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.hide()
	resized.connect(_fit)
	get_viewport().gui_focus_changed.connect(_remember_focus)
	_fit()


func _exit_tree() -> void:
	if owns_pause and get_tree() != null:
		get_tree().paused = false


func set_title_surface(value: bool) -> void:
	title_surface = value
	trigger.visible = page.is_empty() and not value


func open_title_options() -> void:
	_open()
	if page == "menu":
		title_direct_options = true
		_render("options")


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if page != "":
		get_viewport().set_input_as_handled()
		if page == "menu" or title_direct_options:
			_close()
		elif page.begins_with("team"):
			team.note = ""
			_render(team.previous(page))
		else:
			_render("menu")
	elif not get_tree().paused and is_instance_valid(trigger) and trigger.is_visible_in_tree():
		get_viewport().set_input_as_handled()
		_open()


func _fit() -> void:
	if trigger == null:
		return
	var scale_on_screen := 1.0
	var win := get_viewport() as Window
	if win != null and size.x > 0 and size.y > 0:
		scale_on_screen = clampf(minf(win.size.x / size.x, win.size.y / size.y), 0.20, 1.0)
	metric = 1.0 / scale_on_screen
	compact = size.y * scale_on_screen < 440.0
	var pad := 8.0 * metric
	_style_button(trigger)
	trigger.add_theme_font_size_override("font_size", roundi(23 * metric))
	trigger.size = Vector2(52, 44) * metric
	trigger.position = Vector2(maxf(pad, size.x - trigger.size.x - pad), pad)
	if page != "":
		_render(page)


func _skin(fill: Color, edge: Color, inset: float, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(maxi(1, roundi(width * metric)))
	box.set_corner_radius_all(roundi(8 * metric))
	box.set_content_margin_all(inset * metric)
	return box


func _style_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _skin(Color("#222d46"), Color("#9e8054"), 4))
	button.add_theme_stylebox_override("hover", _skin(Color("#354261"), GOLD, 4))
	button.add_theme_stylebox_override("pressed", _skin(Color("#4b3c39"), GOLD, 4))
	button.add_theme_stylebox_override("disabled", _skin(Color("#202637"), Color("#594e42"), 4))
	button.add_theme_stylebox_override("focus", _skin(Color.TRANSPARENT, Color("#fff1c8"), 4, 2))
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_font_size_override("font_size", roundi(15 * metric))
	button.custom_minimum_size.y = 44 * metric
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _remember_focus(control: Control) -> void:
	if page.is_empty() and control != trigger and not is_ancestor_of(control):
		last_game_focus = control


func _open() -> void:
	if page != "" or get_tree().paused or not is_instance_valid(host) or (host.has_method("_vn_modal_open") and host._vn_modal_open()):
		return
	if host.has_method("_vn_cancel_auto"): host._vn_cancel_auto()
	prior_focus = get_viewport().gui_get_focus_owner()
	if prior_focus == trigger:
		prior_focus = last_game_focus
	policy = host.call("_pause_exit_description")
	team.reset()
	error_text = ""
	owns_pause = true
	get_tree().paused = true
	trigger.hide()
	shade.show()
	_render("menu")


func _close(restore_focus: bool = true) -> void:
	if page == "":
		return
	_save_options()
	page = ""
	shade.hide()
	if is_instance_valid(card):
		shade.remove_child(card)
		card.queue_free()
	card = null
	_remove_trim()
	option_status = null
	focus_cycle.clear()
	title_direct_options = false
	trigger.visible = not title_surface
	if owns_pause:
		owns_pause = false
		get_tree().paused = false
	if restore_focus and is_instance_valid(host):
		host.call("_pause_team_refresh")
	if restore_focus and is_instance_valid(prior_focus) and prior_focus.is_visible_in_tree() and prior_focus.focus_mode != Control.FOCUS_NONE:
		prior_focus.grab_focus()
	prior_focus = null


func _label(words: String, points: int, color: Color = PAPER) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Give the label its eventual width before its first autowrap pass. At
	# width zero Godot can report hundreds of lines and leave a tall card.
	label.custom_minimum_size.x = maxf(1.0, layout_width - (42.0 if not compact else 32.0) * metric)
	label.add_theme_font_size_override("font_size", roundi(points * metric))
	label.add_theme_color_override("font_color", color)
	contents.add_child(label)
	return label


func _button(id: String, title: String, callback: Callable, parent: Control = null) -> Button:
	var button := Button.new()
	button.name = id
	button.text = title
	_style_button(button)
	button.pressed.connect(CombatAudio.play_ui.bind(self))
	button.pressed.connect(callback)
	(contents if parent == null else parent).add_child(button)
	focus_cycle.append(button)
	return button


func _buttons_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(7 * metric))
	contents.add_child(row)
	return row


func _remove_trim() -> void:
	if is_instance_valid(detail):
		shade.remove_child(detail)
		detail.queue_free()
	detail = null


func _trim() -> void:
	if not ResourceLoader.exists(CORNER, "Texture2D"):
		return
	detail = BrassTrim.new()
	detail.name = "PauseBrassCorners"
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.texture = load(CORNER) as Texture2D
	detail.inset = 3.0 * metric
	detail.detail_size = (27.0 if compact else 34.0) * metric
	detail.z_index = 1
	shade.add_child(detail)
	_center()


func _render(next: String) -> void:
	if page == "options" and next != "options":
		_save_options()
	page = next
	option_status = null
	focus_cycle.clear()
	_remove_trim()
	if is_instance_valid(card):
		shade.remove_child(card)
		card.queue_free()
	card = PanelContainer.new()
	card.name = "PauseCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", _skin(Color("#151c2e"), Color("#c7a471"), 18 if not compact else 13, 2))
	layout_width = minf(size.x - 22.0 * metric, (440.0 if compact else 430.0) * metric)
	layout_width = maxf(220.0 * metric, layout_width)
	card.custom_minimum_size.x = layout_width
	shade.add_child(card)
	card.size.x = layout_width
	contents = VBoxContainer.new()
	contents.add_theme_constant_override("separation", roundi((5 if compact else 8) * metric))
	card.add_child(contents)
	match page:
		"options": _options()
		"confirm": _confirmation(false)
		"confirm_blades": _confirmation(true)
		"team", "team_pick", "team_members", "team_moves": team.draw(self, page)
		_: _main()
	card.reset_size()
	_center()
	card.resized.connect(_center)
	_settle_height.call_deferred(card.get_instance_id())
	_trim()
	_link_focus()


func _settle_height(current_id: int) -> void:
	if not is_instance_id_valid(current_id):
		return
	var current := instance_from_id(current_id) as PanelContainer
	if not is_instance_valid(current) or current != card:
		return
	# A wrapped label can change its required height after the first sort.
	await get_tree().process_frame
	if is_instance_valid(current) and current == card:
		current.reset_size()
		_center()


func _center() -> void:
	if is_instance_valid(card):
		card.position = ((size - card.size) * 0.5).max(Vector2.ZERO)
		if is_instance_valid(detail):
			detail.position = card.position
			detail.size = card.size
			detail.queue_redraw()


func _link_focus() -> void:
	var active: Array[Control] = []
	for c in focus_cycle:
		if not (c is Button and c.disabled):
			active.append(c)
	for i in active.size():
		var c := active[i]
		var previous := c.get_path_to(active[posmod(i - 1, active.size())])
		var next := c.get_path_to(active[(i + 1) % active.size()])
		c.focus_previous = previous
		c.focus_next = next
		c.focus_neighbor_top = previous
		c.focus_neighbor_bottom = next
		c.focus_neighbor_left = previous
		c.focus_neighbor_right = next
	if not active.is_empty():
		active[0].grab_focus()


func _main() -> void:
	var on_title: bool = policy.get("title", false)
	_label("Game Menu" if on_title else "Paused", 24 if not compact else 21, GOLD)
	_button("PauseResume", "Back" if on_title else "Resume", _close)
	_button("PauseOptions", "Options", _render.bind("options"))
	var team_policy: Dictionary = host.call("_pause_team_gate")
	if not team_policy.is_empty():
		var edit := _button("PauseTeamEdit", "Team Edit", _render.bind("team"))
		if not team_policy.get("allowed", false):
			edit.disabled = true
			edit.text = str(team_policy.get("label", "Team Edit · After Battle"))
			edit.tooltip_text = str(team_policy.get("reason", ""))
	if policy.get("blades_menu", false):
		_button("PauseBladesMenu", "Back to Blades menu", _render.bind("confirm_blades"))
	if not on_title:
		var b := _button("PauseSaveExit", str(policy.get("action", "Save & Exit")), _render.bind("confirm"))
		b.disabled = policy.get("blocked", false)
		if b.disabled:
			_label(str(policy.get("note", "")), 13, MUTED)


func _confirmation(to_blades: bool) -> void:
	_label("Back to Blades menu" if to_blades else str(policy.get("action", "Save & Exit")), 22, GOLD)
	_label(str(policy.get("note", "")), 15, MUTED)
	if error_text != "":
		var warning := _label(error_text, 14, Color("#ffd2aa"))
		warning.name = "PauseSaveError"
	var row := _buttons_row()
	_button("PauseCancelExit", "Cancel", _render.bind("menu"), row)
	_button("PauseConfirmExit", "Confirm", _return_to_blades if to_blades else _try_exit, row)


func _try_exit() -> void:
	_save_options()
	var error: String = host.call("_pause_exit")
	if error != "":
		error_text = error
		_render("confirm")
		return
	_close(false)


func _return_to_blades() -> void:
	host.call("_pause_blades_menu")
	_close(false)


func _options() -> void:
	_label("Options", 22, GOLD)
	var percent := _label("Sound effects: %d%%" % volume, 15)
	percent.name = "EffectsVolumeLabel"
	var row := _buttons_row()
	var slider := HSlider.new()
	slider.name = "EffectsVolumeSlider"
	slider.accessibility_name = "Sound effects volume"
	slider.custom_minimum_size.y = 44 * metric
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.max_value = 100
	slider.step = 1
	slider.value = volume
	row.add_child(slider)
	focus_cycle.append(slider)
	slider.value_changed.connect(_change_volume.bind(percent))
	var preview := _button("EffectsVolumePreview", "Preview", _preview_volume, row)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_END
	var music_row := _buttons_row()
	var music_label := Label.new()
	music_label.name = "MusicVolumeLabel"
	music_label.text = "Music: %d%%" % music_volume
	music_label.add_theme_font_size_override("font_size", roundi(15 * metric))
	music_row.add_child(music_label)
	var music_slider := HSlider.new()
	music_slider.name = "MusicVolumeSlider"
	music_slider.accessibility_name = "Music volume"
	music_slider.custom_minimum_size.y = 34 * metric
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.max_value = 100
	music_slider.step = 1
	music_slider.value = music_volume
	music_row.add_child(music_slider)
	focus_cycle.append(music_slider)
	music_slider.value_changed.connect(_change_music.bind(music_label))
	var toggles := _buttons_row()
	var motion := _button("PauseReducedMotion", "", _toggle_motion, toggles)
	motion.text = _motion_label()
	var win := get_viewport() as Window
	if win != null and not OS.has_feature("mobile") and not OS.has_feature("web"):
		_button("PauseFullscreen", "Windowed" if win.mode == Window.MODE_FULLSCREEN else "Fullscreen", _toggle_fullscreen, toggles)
	option_status = _label("Esc or Ⅱ opens the menu.", 13, MUTED)
	_button("EffectsVolumeBack", "Back", _back_from_options)


func _back_from_options() -> void:
	if title_direct_options:
		_close()
	else:
		_render("menu")


func _preview_volume() -> void:
	CombatAudio.play(card, "ice")


func _change_volume(level: float, label: Label) -> void:
	volume = clampi(roundi(level), 0, 100)
	label.text = "Sound effects: %d%%" % volume
	CombatAudio.apply_percent(volume)
	pending_options = true
	flush_timer.start(0.30)


func _change_music(level: float, label: Label) -> void:
	music_volume = clampi(roundi(level), 0, 100)
	label.text = "Music: %d%%" % music_volume
	GameAudio.apply_percent(music_volume)
	pending_options = true
	flush_timer.start(0.30)


func _motion_label() -> String:
	return "Reduced motion: " + ("On" if bool(ProjectSettings.get_setting(PRESENTATION, false)) else "Off")


func _toggle_motion() -> void:
	ProjectSettings.set_setting(PRESENTATION, not bool(ProjectSettings.get_setting(PRESENTATION, false)))
	var button := card.find_child("PauseReducedMotion", true, false) as Button
	if button != null:
		button.text = _motion_label()
	pending_options = true
	_save_options()


func _toggle_fullscreen() -> void:
	var win := get_viewport() as Window
	if win != null:
		win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		_fit()


func _save_options() -> void:
	if not pending_options:
		return
	flush_timer.stop()
	var config := ConfigFile.new()
	config.load(CombatAudio.PREFS)
	config.set_value("audio", "effects_percent", volume)
	config.set_value("audio", "music_percent", music_volume)
	config.set_value("accessibility", "reduced_motion", bool(ProjectSettings.get_setting(PRESENTATION, false)))
	if config.save(CombatAudio.PREFS) == OK:
		pending_options = false
	elif is_instance_valid(option_status):
		option_status.text = "Options couldn’t be saved on this device."
