extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _settle() -> void:
	for _i in range(5):
		await process_frame

func _inside(node: Control, size: Vector2i) -> bool:
	return node.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(size)).grow(0.1).encloses(node.get_global_rect())

func _tap(view: SubViewport, node: Control) -> void:
	var pos := node.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		view.push_input(event, true)
	await _settle()

func _utilities(viewport: SubViewport, game: Control, dimensions: Vector2i) -> void:
	game.call("_show_party_menu")
	await _settle()
	var party_slot: Button = game.find_child("PartySlot_0", true, false)
	_check(is_instance_valid(party_slot) and _inside(party_slot, dimensions), "Active party slots fit at %s" % dimensions)
	var roster_scroll: ScrollContainer = game.find_child("PartyPanelScroll", true, false)
	_check(is_instance_valid(roster_scroll) and roster_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"Party list does not require swiping")
	game.call("_open_inventory")
	await _settle()
	var inventory_scroll: ScrollContainer = game.find_child("PartyPanelScroll", true, false)
	_check(is_instance_valid(inventory_scroll) and inventory_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"Backpack does not require swiping")
	var slot: Button = game.find_child("InventorySlot_0", true, false)
	var next: Button = game.find_child("CampaignPageNext", true, false)
	for step in range(12):
		if is_instance_valid(slot) and _inside(slot, dimensions):
			break
		if next == null or next.disabled or not _inside(next, dimensions):
			break
		await _tap(viewport, next)
	_check(is_instance_valid(slot) and _inside(slot, dimensions), "Equipment slot reachable without scrolling at %s" % dimensions)
	if is_instance_valid(slot) and _inside(slot, dimensions):
		await _tap(viewport, slot)
		_check(game.find_child("PartyPanelScroll", true, false) != inventory_scroll, "Equipment slot opens through normal input")

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for dimensions in [Vector2i(360, 640), Vector2i(740, 360), Vector2i(1280, 720)]:
		var viewport := SubViewport.new()
		viewport.size = dimensions
		root.add_child(viewport)
		var game := Game.instantiate()
		viewport.add_child(game)
		await _settle()
		var campaigns_button := game.find_child("TitleCampaigns", true, false) as Button
		_check(campaigns_button != null and _inside(campaigns_button, dimensions), "Title Campaigns fits at %s." % dimensions)
		if campaigns_button != null:
			await _tap(viewport, campaigns_button)
		var choice: Button = game.find_child("CampaignChoice_love_beyond", true, false)
		_check(choice != null and _inside(choice, dimensions), "Campaign reachable by touch at %s" % dimensions)
		if is_instance_valid(choice) and _inside(choice, dimensions):
			await _tap(viewport, choice)
		else:
			game.call("_show_love_campaign")
			await _settle()
		var start: Button = game.find_child("LoveBegin", true, false)
		_check(start != null and _inside(start, dimensions), "Begin reachable at %s" % dimensions)
		if is_instance_valid(start) and _inside(start, dimensions):
			await _tap(viewport, start)
		else:
			game.call("_start_dialogue")
			await _settle()
		var body: Label = game.get("message")
		var row: HBoxContainer = game.get("action_row")
		var advance := row.get_child(0) as Button
		var authored := body.text
		_check(_inside(advance, dimensions), "Story advance fits at %s" % dimensions)
		_check(not (body.get_parent() is ScrollContainer), "Story keeps the original text outside a scroll container")
		_check(not authored.is_empty(), "Authored first line is displayed")
		var long_text := "The first page stays put. The second page should be readable too. ".repeat(26)
		body.text = long_text
		var reader = game.get("_reader")
		reader.fit()
		await _settle()
		var next: Button = game.find_child("DialogueNextPage", true, false)
		_check(is_instance_valid(next) and _inside(next, dimensions), "Long dialogue is explicitly paged at %s" % dimensions)
		_check(advance.disabled and body.text == long_text, "Later pages are required before advancing the story")
		for step in range(40):
			if next == null or next.disabled:
				break
			var before := body.lines_skipped
			await _tap(viewport, next)
			_check(body.lines_skipped > before, "Tap changes page, not story event")
			if body.lines_skipped <= before:
				break
		_check(not advance.disabled, "Final page enables canonical Continue")
		_check(game.get("line_index") == 0, "Page navigation preserves authored prologue index")
		if not advance.disabled:
			await _tap(viewport, advance)
			_check(int(game.get("line_index")) == 1, "Continue advances the canonical prologue exactly once")
			_check(body.lines_skipped == 0 and body.text != long_text, "New text resets its pagination")
		await _utilities(viewport, game, dimensions)
		viewport.free()
	if failures == 0:
		print("NO-SCROLL STORY PASS: starting flow, real pointer navigation, complete paged text, and desktop/phone bounds.")
	quit(int(failures > 0))
