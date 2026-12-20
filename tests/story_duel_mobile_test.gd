extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _layout() -> void:
	await process_frame
	await process_frame
	await process_frame


func _fit_buttons(viewport: SubViewport, game: Node, situation: String) -> void:
	var row: HBoxContainer = game.get("action_row")
	var bounds := Rect2(Vector2.ZERO, Vector2(viewport.size)).grow(1.0)
	_check(row.is_visible_in_tree() and row.get_child_count() > 0, situation + " has visible commands.")
	for node in row.get_children():
		var button := node as Button
		_check(button != null and bounds.encloses(button.get_global_rect()),
			"%s: %s outside the playable %s viewport (%s)." % [situation, button.text, viewport.size, button.get_global_rect()])
		_check(button.size.y >= 44.0, situation + " buttons are still large enough to tap.")


func _click(view: SubViewport, point: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.global_position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		view.push_input(e, true)


func _exercise(size: Vector2i, hero: String) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	game.set("story_mode", true)
	(game.get("frontend") as Control).hide()
	game.call("_start_battle", hero, "Asmodeus" if hero == "Haniel" else "Haniel")
	await _layout()
	_fit_buttons(view, game, "First Duel opening")
	var foe: RefCounted = game.get("duel")
	var original := int(foe.enemy_hp)
	var row: HBoxContainer = game.get("action_row")
	var attack: Button = row.get_child(1)
	_click(view, attack.get_global_rect().get_center())
	_check(int(foe.enemy_hp) < original, "%s from %s accepts its primary attack tap." % [hero, size])
	var until := Time.get_ticks_msec() + 1900
	while game.get("busy_animating") and Time.get_ticks_msec() < until:
		await process_frame
	await _layout()
	_fit_buttons(view, game, "First Duel after the counter and longer combat log")
	var rival_hp: ProgressBar = game.get("asmodeus_hp")
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.0).encloses(rival_hp.get_global_rect()),
		"Both the existing duel controls and opposing HP must stay on screen.")
	var log_area := game.find_child("CompactStoryLog", true, false) as ScrollContainer
	_check(log_area == null or not log_area.visible, "The duel never activates the legacy combat scrollbar.")
	_check(game.find_child("FirstDuelLogText", true, false) != null, "The duel shows a dedicated fixed combat log.")
	(game.get("message") as Label).text = ("A long line of combat feedback. " + "It still leaves the controls on screen. ").repeat(18)
	await _layout()
	_fit_buttons(view, game, "Duel with a very long paged log")
	var next := game.find_child("FirstDuelLogNext", true, false) as Button
	_check(next != null and next.is_visible_in_tree() and not next.disabled,
		"Long combat text exposes another page instead of clipping the buttons.")
	(game.get("message") as Label).text = str(game.get("last_message"))
	view.size = Vector2i(1280, 720)
	await _layout()
	_fit_buttons(view, game, "Duel after resizing to desktop")
	_check(log_area != null and not log_area.visible, "Wider desktop layout isn't forced into the compact log.")
	view.free()
	await process_frame


func _adjacent_battles() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(818, 320)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("save_data", Save.new_save())
	game.set("party_disable_disk_writes", true)
	(game.get("frontend") as Control).hide()
	game.call("_start_bear_battle", {})
	await _layout()
	_fit_buttons(view, game, "Bear combat")
	game.set("bear_mode", false)
	game.call("_start_alley_wave", 2, "cliffside_alley.jpg")
	await _layout()
	_fit_buttons(view, game, "Cliffside wave two")
	game.call("_alley_choose_target", "black_ice")
	await _layout()
	_fit_buttons(view, game, "Cliffside target choice")
	view.free()
	await process_frame


func _run() -> void:
	await _exercise(Vector2i(900, 380), "Haniel")
	await _exercise(Vector2i(818, 320), "Asmodeus")
	await _exercise(Vector2i(420, 380), "Haniel")
	await _exercise(Vector2i(420, 780), "Asmodeus")
	await _adjacent_battles()
	if failures == 0:
		print("Story duel mobile: PASS (compact landscape/portrait, both leads, real attacks, resize).")
	quit(1 if failures > 0 else 0)
