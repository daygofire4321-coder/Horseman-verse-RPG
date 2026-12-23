extends Control
## Blades has its own small opener, local save, and non-story practice.
const Content := preload("res://scripts/core/content_store.gd")
const Save := preload("res://scripts/blades/blades_save.gd")
const VnArchive := preload("res://scripts/core/vn_archive.gd")
const PortraitStage := preload("res://scripts/core/portrait_stage.gd")
const StoryReaderUI := preload("res://scripts/core/story_reader_ui.gd")
const PracticeStage := preload("res://scripts/blades/practice_stage.gd")
const Practice := preload("res://scripts/blades/weapon_practice.gd")
const STORY_PATH := "res://data/blades/opening.json"
const ART := "res://assets/blades/"
const SECTION_IDS := ["calysta_opening", "clover_dream", "clover_store"]
const COMPLETE := "opening_complete"
const COLORS := {
	"calysta": Color("#e5bd69"), "clover": Color("#ac9acc"),
	"paper": Color("#f3edf4"), "quiet": Color("#bdc4df"), "ink": Color("#151728")
}
const DEEDS := [
	["Help carry the groceries", "Calysta helps carry a neighbor’s groceries to their door. A good afternoon doesn’t need a sword."],
	["Tidy the school shortcut", "Calysta spends a little time picking up litter. The shortcut looks a little better on the way home."],
	["Offer a hand at school", "Calysta helps set up a classroom before leaving. It’s a small job, but someone needed a hand."]
]

var story_pages: Array[Dictionary] = []
var progress: Dictionary
var page_index := 0
var replaying := false
var replay_end := -1
var mode := "menu"
var inspection := ""
var story_text_page := 0
var preview_note := ""
var practice: Practice
var practice_cue := ""
var practice_cue_powered := false
var game: Control
var generation := 0
var stack: VBoxContainer
var underlay: TextureRect
var cast: TextureRect
var paragraphs: Label
var primary: Button
var pager: HBoxContainer
var prior_text: Button
var next_text: Button
var text_position: Label
var visible_lines := 4
var save_warning: Label

func setup(owner: Control) -> void:
	game = owner
	name = "BladesOpening"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	progress = Save.read()
	_load_story()
	get_viewport().size_changed.connect(_on_resize)
	_render()

func _load_story() -> void:
	var sections: Variant = Content.read_dictionary(STORY_PATH).get("sections")
	if not sections is Array or sections.size() != SECTION_IDS.size():
		return
	var seen := {}
	for i in sections.size():
		var section: Variant = sections[i]
		if not section is Dictionary or section.get("id") != SECTION_IDS[i]:
			story_pages.clear()
			return
		var pages: Variant = section.get("pages")
		if not pages is Array or pages.is_empty():
			story_pages.clear()
			return
		for j in pages.size():
			var page: Variant = pages[j]
			if not page is Dictionary or not page.get("id") is String or page.id.is_empty() or seen.has(page.id) or not page.get("text") is String:
				story_pages.clear()
				return
			seen[page.id] = true
			var record: Dictionary = page.duplicate(true)
			record["section"] = section["id"]
			record["title"] = str(section.get("title", "Blades"))
			record["lead"] = str(section.get("lead", ""))
			record["checkpoint"] = j == 0 or page.get("checkpoint", false) == true
			story_pages.append(record)

func _checkpoint_index() -> int:
	var key: String = progress["checkpoint"]
	for index in story_pages.size():
		if story_pages[index]["id"] == key and story_pages[index]["checkpoint"]:
			return index
	return -1

func _on_resize() -> void:
	_render.call_deferred()

func _compact() -> bool:
	var view := get_viewport_rect().size
	return view.x < 745 or view.y < 510 or OS.has_feature("mobile")

func _render() -> void:
	if is_queued_for_deletion():
		return
	generation += 1
	for child in get_children():
		remove_child(child)
		child.queue_free()
	paragraphs = null
	primary = null
	pager = null
	var shade := ColorRect.new()
	shade.color = Color("#171a2e")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	underlay = TextureRect.new()
	underlay.name = "BladesBackdrop"
	underlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	underlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	underlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(underlay)
	underlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bounds := MarginContainer.new()
	add_child(bounds)
	bounds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		bounds.add_theme_constant_override("margin_" + edge, 10 if _compact() else 26)
	stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6 if _compact() else 10)
	bounds.add_child(stack)
	save_warning = null
	match mode:
		"story": _story_view()
		"chapters": _chapters_view()
		"routines": _routine_view()
		"pick": _practice_picker()
		"practice": _practice_view()
		_: _menu_view()

func _panel(width := 720.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style: StyleBoxFlat = game._panel_style()
	style.bg_color = Color("#151728f4")
	style.border_color = COLORS.quiet
	style.set_content_margin_all(9 if _compact() else 17)
	panel.add_theme_stylebox_override("panel", style)
	if not _compact():
		panel.custom_minimum_size.x = minf(width, get_viewport_rect().size.x - 56)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4 if _compact() else 9)
	panel.add_child(body)
	return body

func _text(at: Node, value: String, size: int, color: Color = COLORS.paper, centered := false) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	at.add_child(label)
	return label

func _button(at: Node, key: String, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.name = key
	b.text = title
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game._polish_button(b)
	b.add_theme_font_size_override("font_size", 15 if _compact() else 17)
	b.custom_minimum_size.y = 42 if _compact() else 45
	b.pressed.connect(_accept.bind(callback, generation))
	at.add_child(b)
	return b

func _accept(callback: Callable, token: int) -> void:
	if token == generation and callback.is_valid() and not is_queued_for_deletion():
		callback.call()

func _spacer(fill := false) -> void:
	var space := Control.new()
	if fill:
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(space)

func _go(target: String) -> void:
	if target != "story": _vn_stop()
	mode = target
	preview_note = ""
	_render()

func leave_scene_for_menu() -> void:
	_go("menu")

func _menu_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "BLADES OF COURAGE AND FEROCITY", 21 if _compact() else 31, COLORS.calysta)
	_text(box, "Opening preview • Calysta and Clover", 14 if _compact() else 18, COLORS.quiet)
	var begun: bool = progress["checkpoint"] != ""
	var complete: bool = progress["checkpoint"] == COMPLETE
	if complete:
		_text(box, "Opening complete • Chapter Two", 16, COLORS.paper)
	if Save.is_blocked():
		_text(box, "The Blades save cannot be used. The original file won’t be replaced.", 15, Color("#ffc2a8"))
	elif not complete:
		var valid := not story_pages.is_empty() and (not begun or _checkpoint_index() >= 0)
		var start := _button(box, "BladesContinue" if begun else "BladesBegin",
			"Continue opening" if begun else "Begin the story", _open_story)
		start.disabled = not valid
		if not valid:
			_text(box, "The story data or saved checkpoint is unavailable in this build.", 15, Color("#ffc2a8"))
	_button(box, "BladesChapterSelect", "Chapter Select", _go.bind("chapters"))
	if complete:
		_button(box, "BladesRoutines", "Daily routine preview", _go.bind("routines"))
		_button(box, "BladesPractice", "Weapon Partner Practice", _go.bind("pick"))
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)

func _cleared_sections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if Save.is_blocked():
		return result
	var boundary := story_pages.size() if progress["checkpoint"] == COMPLETE else _checkpoint_index()
	var start := 0
	while start < boundary:
		var section := str(story_pages[start]["section"])
		var stop := start + 1
		while stop < story_pages.size() and story_pages[stop]["section"] == section:
			stop += 1
		if stop > boundary:
			break
		result.append({"id": section, "start": start, "stop": stop, "title": story_pages[start]["title"]})
		start = stop
	return result


func _chapters_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "CHAPTER SELECT", 23 if _compact() else 30, COLORS.calysta)
	var cleared := _cleared_sections()
	_text(box, "Finish a chapter to unlock it here." if cleared.is_empty() else
		"Replay only. Your progress doesn’t change.", 14, COLORS.quiet)
	for entry in cleared:
		_button(box, "BladesReplay_" + entry.id, entry.title, _open_replay.bind(entry.id))
	_button(box, "BladesStoryGallery", "Story gallery", game._vn_open_archive.bind("blades",true))
	_button(box, "BladesChaptersBack", "Back to Blades", _go.bind("menu"))
	_spacer(true)


func _open_replay(section: String) -> void:
	if mode != "chapters" or replaying:
		return
	for entry in _cleared_sections():
		if entry.id != section:
			continue
		replaying = true
		replay_end = int(entry.stop)
		page_index = int(entry.start)
		inspection = ""
		story_text_page = 0
		_go("story")
		return


func leave_replay() -> void:
	if not replaying:
		return
	replaying = false
	replay_end = -1
	_go("chapters")


func resume_from_title() -> void:
	if progress.get("checkpoint", "") not in ["", COMPLETE] and _checkpoint_index() >= 0:
		_open_story()


func _open_story() -> void:
	replaying = false
	if story_pages.is_empty():
		return
	var index := _checkpoint_index()
	if index < 0:
		if progress["checkpoint"] != "" or not _save_checkpoint(0):
			_warn_save()
			return
		index = 0
	page_index = index
	inspection = ""
	story_text_page = 0
	_go("story")

func _save_checkpoint(next: int) -> bool:
	var data := progress.duplicate(true)
	var key: String = COMPLETE if next >= story_pages.size() else story_pages[next]["id"]
	data["checkpoint"] = key
	var flags: Dictionary = data["flags"]
	match key:
		"back_mid_jump": flags["excalibur_chosen"] = true
		"clover_wakes_in_glass": flags["boy_rescued"] = true
		"before_the_bakery": flags["gram_drawn_in_dream"] = true
		"owner_offers_help":
			flags["gram_pendant_found"] = true
			flags["clover_injured"] = true
		COMPLETE: flags["grocery_store_resolved"] = true
	return _commit(data)

func _commit(data: Dictionary) -> bool:
	if not Save.write(data):
		_warn_save()
		return false
	progress = data
	if is_instance_valid(game) and game.has_method("_note_blades_commit"):
		game._note_blades_commit(data)
	return true

func _warn_save() -> void:
	if is_instance_valid(save_warning):
		save_warning.text = "Couldn’t save Blades. No progress was written."
		save_warning.show()

func _advance_story() -> void:
	if inspection != "":
		inspection = ""
		story_text_page = 0
		_render()
		return
	if primary == null or primary.disabled:
		return
	var current: Dictionary = story_pages[page_index]
	VnArchive.mark_read("blades",_vn_key(current))
	var action := str(current.get("action","Continue"))
	if action != "Continue":
		VnArchive.note("blades",_vn_key(current)+":choice","Choice",action)
	var next := page_index + 1
	if replaying and next >= replay_end:
		leave_replay()
		return
	if next >= story_pages.size():
		if _save_checkpoint(next):
			_go("menu")
		return
	if not replaying and story_pages[next]["checkpoint"] and not _save_checkpoint(next):
		return
	page_index = next
	story_text_page = 0
	_render()

func _art_texture(kind: String, key: String) -> Texture2D:
	if key.is_empty() or not key.is_valid_identifier():
		return null
	for extension in [".webp", ".png"]:
		var path: String = ART + kind + "/" + key + str(extension)
		if ResourceLoader.exists(path, "Texture2D"):
			return load(path) as Texture2D
	return null

func _story_view() -> void:
	if page_index < 0 or page_index >= story_pages.size():
		_go("menu")
		return
	var page: Dictionary = story_pages[page_index]
	var lead := str(page["lead"])
	var accent: Color = COLORS.get(lead, COLORS.quiet)
	var bar := HBoxContainer.new()
	stack.add_child(bar)
	var title := _text(bar, page["title"] + ("  •  Replay" if replaying else ""), 17 if _compact() else 25, accent)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var plate := _art_texture("story", str(page.get("art", "")))
	var lead_is_in_plate := plate != null and bool(page.get("art_has_lead", false))
	if plate == null:
		plate = _art_texture("story", str(page.get("art_fallback", "")))
	var fit_action_plate := lead_is_in_plate
	underlay.texture = _art_texture("story", str(page.get("art_fallback", ""))) if fit_action_plate else plate
	var stage := VBoxContainer.new()
	stage.name = "BladesIllustrationStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(stage)
	_text(stage, str(page.get("location", "")), 13 if _compact() else 17, accent)
	if fit_action_plate:
		# Preserve action art as a foreground illustration at every size.
		# The location behind dialogue and portraits contains no cast.
		var frame := TextureRect.new()
		frame.name = "BladesActionFrame"
		frame.texture = plate
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.size_flags_stretch_ratio = 2.2
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(frame)
		VnArchive.note_art("blades",plate.resource_path,str(page.get("title","Blades"))+" · Illustration")
	var portrait_key := str(page.get("portrait", ""))
	if portrait_key == "" and not lead_is_in_plate and str(page.get("speaker", "")).to_lower() == lead:
		portrait_key = lead + "_neutral"
	var portrait := _art_texture("portraits", portrait_key)
	# On very short viewports, prioritize scene art over the automatic
	# lead bust. An explicit speaking/non-speaking side portrait still fits:
	# it takes the available height but never adds to the stage's minimum.
	if portrait != null and (get_viewport_rect().size.y >= 430 or page.has("portrait")):
		cast = TextureRect.new()
		cast.name = "BladesPortrait"
		cast.texture = portrait
		cast.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cast.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stage_area := Control.new()
		stage_area.name = "BladesPortraitStage"
		stage_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stage.add_child(stage_area)
		stage_area.add_child(cast)
		var fit := _dock_cast.bind(stage_area, cast)
		stage_area.resized.connect(fit)
		fit.call_deferred()
		PortraitStage.breathe(cast)
	var box := _panel(810)
	_text(box, "Inspect" if inspection != "" else str(page.get("speaker", "")), 15 if _compact() else 19, accent)
	paragraphs = _text(box, inspection if inspection != "" else str(page["text"]), 17 if _compact() else 22)
	paragraphs.name = "BladesStoryText"
	paragraphs.clip_text = true
	visible_lines = 3 if get_viewport_rect().size.y < 410 else (4 if _compact() else 5)
	paragraphs.max_lines_visible = visible_lines
	StoryReaderUI.ensure_page_height(paragraphs, visible_lines)
	pager = HBoxContainer.new()
	pager.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(pager)
	prior_text = _button(pager, "BladesTextPrev", "Previous", _turn_text.bind(-1))
	text_position = _text(pager, "", 14, COLORS.quiet)
	next_text = _button(pager, "BladesTextNext", "Next", _turn_text.bind(1))
	pager.hide()
	if inspection == "":
		var items: Variant = page.get("inspect", [])
		if items is Array and not items.is_empty():
			var choices := HBoxContainer.new()
			box.add_child(choices)
			for raw in items:
				if raw is Dictionary:
					var button := _button(choices, "BladesInspect%d" % choices.get_child_count(),
						str(raw.get("label", "Inspect")), _inspect.bind(str(raw.get("text", ""))))
					button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var caption := "Back" if inspection != "" else str(page.get("action", "Continue"))
	VnArchive.note("blades",_vn_key(page) if inspection.is_empty() else _vn_key(page)+":"+inspection.sha256_text().left(10), "Inspect" if not inspection.is_empty() else str(page.get("speaker","Narrator")), inspection if not inspection.is_empty() else str(page["text"]))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation",4)
	box.add_child(tools)
	_vn_auto_button = _button(tools,"BladesVNAuto","Auto off" if _vn_speed==0 else "Auto %ds"%[0,4,2,1][_vn_speed],_vn_toggle)
	_vn_auto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vn_auto_button.tooltip_text = "Auto off → 4 seconds → 2 seconds → 1 second. Stops at choices and page breaks."
	var skip_read := _button(tools,"BladesVNSkipRead","Skip read",_vn_skip_read)
	skip_read.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skip_read.disabled = not inspection.is_empty() or not VnArchive.was_read("blades",_vn_key(page)) or caption!="Continue"
	_button(tools,"BladesVNHistory","History",game._vn_open_archive.bind("blades",false)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	primary = _button(box, "BladesAdvance", caption, _advance_story)
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	paragraphs.resized.connect(_page_controls.bind(generation))
	_page_controls.call_deferred(generation)
	_vn_schedule.call_deferred()

func _dock_cast(area: Control, picture: TextureRect) -> void:
	if not is_instance_valid(area) or not is_instance_valid(picture):
		return
	var width := minf(area.size.x * 0.44, 178.0 if _compact() else 326.0)
	PortraitStage.dock(picture, width * 0.5, area.size.y, width, area.size.y)


func _inspect(value: String) -> void:
	_vn_stop()
	inspection = value
	story_text_page = 0
	_render()

func _turn_text(delta: int) -> void:
	story_text_page += delta
	_page_controls(generation)

func _page_controls(token: int) -> void:
	if token != generation or not is_instance_valid(paragraphs) or not is_instance_valid(pager):
		return
	StoryReaderUI.ensure_page_height(paragraphs, visible_lines)
	var total := maxi(1, ceili(float(paragraphs.get_line_count()) / float(visible_lines)))
	story_text_page = clampi(story_text_page, 0, total - 1)
	paragraphs.lines_skipped = story_text_page * visible_lines
	pager.visible = total > 1
	prior_text.disabled = story_text_page == 0
	next_text.disabled = story_text_page + 1 == total
	text_position.text = "%d / %d" % [story_text_page + 1, total]
	primary.disabled = not next_text.disabled

func _routine_view() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "DAILY ROUTINES  •  PREVIEW", 20 if _compact() else 28, COLORS.calysta)
	var deeds := int(progress["deeds"])
	var goal := "Community goal met" if deeds >= 3 else "Goal %d/3" % deeds
	_text(box, "Day %d  •  Good deeds: %d  •  %s" % [progress["day"], deeds, goal], 14, COLORS.quiet).name = "BladesCommunityGoal"
	var deed: Array = DEEDS[(int(progress["day"]) - 1) % DEEDS.size()]
	if preview_note != "":
		_text(box, preview_note, 15)
	else:
		_text(box, str(deed[0]) if not progress["deed_today"] else "Calysta has helped someone today.", 15)
	var do_deed := _button(box, "BladesGoodDeeds", "Calysta  •  Do Good Deeds", _do_deed)
	do_deed.disabled = progress["deed_today"]
	do_deed.tooltip_text = "Complete three existing good-deed days for a community milestone. No money or combat reward."
	var streets := _button(box, "BladesCleanStreets", "Clover  •  Clean Up the Streets (later)", Callable())
	streets.disabled = true
	streets.tooltip_text = "Clover’s savings and street outings begin later in the story."
	_button(box, "BladesNextDay", "Next day", _next_day)
	_button(box, "BladesRoutineBack", "Back to Blades", _go.bind("menu"))
	save_warning = _text(box, "", 14, Color("#ffc2a8"))
	save_warning.hide()
	_spacer(true)

func _do_deed() -> void:
	if progress["deed_today"]:
		return
	var data := progress.duplicate(true)
	data["deed_today"] = true
	data["deeds"] += 1
	if _commit(data):
		var deed: Array = DEEDS[(int(progress["day"]) - 1) % DEEDS.size()]
		preview_note = deed[1]
		_render()

func _next_day() -> void:
	var data := progress.duplicate(true)
	data["day"] += 1
	data["deed_today"] = false
	if _commit(data):
		_go("routines")

func _practice_picker() -> void:
	_spacer(true)
	var box := _panel()
	_text(box, "WEAPON PARTNER PRACTICE", 21 if _compact() else 28, COLORS.calysta)
	_text(box, "Trial only. A personal gauge, separate from team combos. No story or save changes.", 15, COLORS.quiet)
	_button(box, "BladesPracticeCalysta", "Calysta and Excalibur", _begin_practice.bind("calysta"))
	_button(box, "BladesPracticeClover", "Clover and Gram", _begin_practice.bind("clover"))
	_button(box, "BladesPracticePickerBack", "Back to Blades", _go.bind("menu"))
	_spacer(true)

func _begin_practice(fighter: String) -> void:
	if progress.get("checkpoint") != COMPLETE or fighter not in ["calysta", "clover"]:
		return
	practice = Practice.new(fighter)
	_go("practice")

func _practice_view() -> void:
	_spacer(true)
	var box := _panel()
	var accent: Color = COLORS.get(practice.fighter, COLORS.quiet)
	var short := get_viewport_rect().size.y < 475
	var header := box
	if short:
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 10)
		box.add_child(split)
		header = VBoxContainer.new()
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_theme_constant_override("separation", 4)
		split.add_child(header)
		_add_practice_stage(split, accent, Vector2(112, 65))
	else:
		_add_practice_stage(box, accent, Vector2(0, 128.0 if _compact() else 216.0))
	_text(header, "%s  •  %s" % [practice.fighter.capitalize(), practice.partner], 21 if _compact() else 28, accent)
	_text(header, "HP %d/%d  •  Target %d/%d  •  Turn %d" % [practice.hp, Practice.MAX_HP,
		practice.target_hp, Practice.MAX_TARGET_HP, practice.turn], 15, COLORS.quiet)
	var status := "Weapon gauge  %d%%" % practice.gauge
	if practice.active_turns > 0:
		status = "%s active  •  %d turns left" % [practice.partner, practice.active_turns]
	_text(header, status, 17, accent).name = "BladesGaugeText"
	var meter := ProgressBar.new()
	meter.name = "BladesGauge"
	meter.custom_minimum_size.y = 10
	meter.show_percentage = false
	meter.value = practice.gauge
	var shine := StyleBoxFlat.new()
	shine.bg_color = accent
	shine.set_corner_radius_all(3)
	meter.add_theme_stylebox_override("fill", shine)
	header.add_child(meter)
	if practice.finished():
		_text(box, "Practice complete." if practice.target_hp == 0 else "Practice ended. You can try again.", 15)
		_button(box, "BladesPracticeRetry", "Restart practice", _begin_practice.bind(practice.fighter))
	else:
		_text(box, preview_note if preview_note != "" else "Strike +25  •  Successful guard +35", 15)
		var commands := HBoxContainer.new()
		box.add_child(commands)
		_button(commands, "BladesStrike", "Strike", _practice_act.bind("strike")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(commands, "BladesGuard", "Guard", _practice_act.bind("guard")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var activate := _button(box, "BladesActivate", "Activate %s" % practice.partner, _practice_act.bind("activate"))
		activate.disabled = not practice.can_activate()
	_button(box, "BladesPracticeBack", "Back to practice selection", _go.bind("pick"))
	_spacer(true)

func _add_practice_stage(area: Control, accent: Color, minimum: Vector2) -> void:
	var stage := PracticeStage.new()
	stage.custom_minimum_size = minimum
	stage.setup(practice.fighter, accent, practice_cue, practice.active_turns > 0, practice.target_hp > 0, practice_cue_powered)
	practice_cue = ""
	practice_cue_powered = false
	area.add_child(stage)

func _practice_act(move: String) -> void:
	var was_powered := practice.active_turns > 0
	var note: String = practice.act(move)
	if note != "":
		preview_note = note
		practice_cue = move
		practice_cue_powered = was_powered
		_render()

# Blades uses the same independent archive, with its own visual novel pager.
var _vn_speed := 0
var _vn_token := 0
var _vn_auto_button: Button
func _vn_key(page: Dictionary) -> String:
	return VnArchive.key(str(page["id"]),str(page.get("speaker","Narrator")),str(page["text"]))
func _vn_stop() -> void:
	_vn_speed=0
	_vn_token+=1
	if is_instance_valid(_vn_auto_button): _vn_auto_button.text="Auto off"
func _vn_safe(skip_pages := false) -> bool:
	if mode!="story" or not inspection.is_empty() or get_tree().paused or page_index<0 or page_index+1>=story_pages.size() or (replaying and page_index+1>=replay_end):
		return false
	if not is_instance_valid(primary) or (primary.disabled and not skip_pages) or not is_instance_valid(game) or game._vn_modal_open():
		return false
	var current: Dictionary=story_pages[page_index]
	var next: Dictionary=story_pages[page_index+1]
	return current.get("action","Continue")=="Continue" and current.get("inspect",[]).is_empty() and next.get("action","Continue")=="Continue" and next.get("inspect",[]).is_empty() and current["section"]==next["section"]
func _vn_toggle() -> void:
	_vn_speed=(_vn_speed+1)%4
	if is_instance_valid(_vn_auto_button): _vn_auto_button.text="Auto off" if _vn_speed==0 else "Auto %ds"%[0,4,2,1][_vn_speed]
	_vn_schedule()
func _vn_schedule() -> void:
	_vn_token+=1
	if _vn_speed==0: return
	if not _vn_safe():
		_vn_stop()
		return
	get_tree().create_timer(float([0,4,2,1][_vn_speed]),false).timeout.connect(_vn_tick.bind(_vn_token,generation))
func _vn_tick(token: int,render_token: int) -> void:
	if token!=_vn_token or render_token!=generation: return
	if not _vn_safe():
		_vn_stop()
		return
	_advance_story()
func _vn_skip_read() -> void:
	_vn_stop()
	for step in 100:
		if not _vn_safe(true) or not VnArchive.was_read("blades",_vn_key(story_pages[page_index])):
			return
		# Normal click transition, including checkpoint save handling.
		var old:=page_index
		primary.disabled=false # known previously acknowledged text may bypass its pager
		_advance_story()
		if page_index==old: return
		# Layout is deferred. Stop before the next paginated block so no
		# unseen controls or custom actions can be bypassed.
		if not VnArchive.was_read("blades",_vn_key(story_pages[page_index])): return
		_page_controls(generation)
