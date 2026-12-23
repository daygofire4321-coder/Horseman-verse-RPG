extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Policy := preload("res://scripts/core/background_plate_policy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, about: String) -> void:
	if not ok:
		failures += 1
		push_error(about)

func _settle() -> void:
	for i in 7:
		await process_frame

func _click(view: SubViewport, button: Button) -> void:
	_check(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled,
		"Dialogue action is visible and enabled.")
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(button.get_global_rect()),
		"Dialogue action fits the viewport.")
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		view.push_input(event, true)
	await _settle()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for path: String in Policy.SWAPS:
		var target: String = Policy.SWAPS[path]
		_check(ResourceLoader.exists(Policy.ROOT + path, "Texture2D"), "Original art retained at " + path)
		_check(not Policy.SWAPS.has(target), "Background target is a terminal plate: " + target)
		var resolved := Policy.texture(path)
		_check(is_instance_valid(resolved) and resolved.resource_path == Policy.ROOT + target,
			"Correct location art loaded instead of " + path)
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	await _settle()
	game._load_story_if_needed()
	game.selected_campaign = "love_beyond"
	game.save_data = Save.new_save()
	game.story_mode = true
	game.event_index = 6
	game._show_event()
	await _settle()
	_check(game.scene_image.texture.resource_path.ends_with("/part_01/01_cave_truce.webp"),
		"Ordinary cave dialogue uses an empty location.")
	var first: int = game.event_index
	for i in 7:
		if game.event_index != first:
			break
		var advance: Button = game._reader.advance
		await _click(view, game._reader.next if advance.disabled else advance)
	_check(game.event_index > first, "An actual desktop click advances dialogue.")
	view.size = Vector2i(360, 640)
	game.event_index = int(game.arc_key_index["17/father_speaks/12"]) if game.arc_key_index.has("17/father_speaks/12") else 6
	for i in game.story_events.size():
		if game.story_events[i].get("arc_art") == "father_rises":
			game.event_index = i
			break
	game._show_event()
	await _settle()
	_check(game.scene_image.texture.resource_path.ends_with("/father_chamber.webp"), "Father scene keeps its empty environment.")
	var illustration := game.find_child("AuthoredStoryIllustration", true, false) as TextureRect
	_check(illustration != null and illustration.visible and illustration.texture.resource_path.ends_with("/father_rises.webp"),
		"Father's authored reveal displays separately in the foreground.")
	if illustration != null:
		_check(illustration.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Illustration never blocks dialogue.")
	var reveal: int = game.event_index
	for i in 7:
		if game.event_index != reveal:
			break
		var advance: Button = game._reader.advance
		await _click(view, game._reader.next if advance.disabled else advance)
	_check(game.event_index > reveal, "An actual phone-sized click advances the illustrated beat.")
	_check(not illustration.visible or illustration.texture == null
		or bool(game.story_events[game.event_index].get("visual_clean_plate", false)),
		"Ordinary dialogue does not inherit the CG.")
	game._show_title_home()
	_check(not illustration.visible, "Returning to title clears story CGs.")
	await _settle()
	print("CLEAN BACKGROUNDS failures: ", failures)
	quit(0 if failures == 0 else 1)
