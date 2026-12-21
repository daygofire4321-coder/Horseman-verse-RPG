extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Blades := preload("res://scripts/blades/blades_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1


func _button(game: Node, id: String) -> Button:
	return game.find_child(id, true, false) as Button


func _tap(view: SubViewport, game: Node, id: String) -> void:
	var button := _button(game, id)
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "%s is available" % id)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1)
	_check(bounds.encloses(button.get_global_rect()), "%s stays fully on screen at %s, got %s" % [id, view.size, button.get_global_rect()])
	var p := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = p
		event.global_position = p
		event.pressed = down
		view.push_input(event, true)
	await process_frame
	await process_frame


func _escape(view: SubViewport) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		view.push_input(event, true)
	await process_frame


func _open_scene(view: SubViewport) -> Control:
	var game := Game.instantiate() as Control
	view.add_child(game)
	return game


func _fixture() -> Dictionary:
	var save := Store.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 17,
		"party": {"active": ["haniel", "asmodeus", "alric"]}}
	return save


func _test_routine(view: SubViewport) -> void:
	var fixture := _fixture()
	_check(Store.write_save(fixture), "Write isolated routine fixture")
	var game := _open_scene(view)
	game.call("_enter_homestead", "haniel")
	await process_frame
	await process_frame
	for id in ["Daily_Save", "DailyNavigation_Daily_Save", "OpenAudioSettings"]:
		var old := game.find_child(id, true, false) as Control
		_check(old == null or not old.is_visible_in_tree(), "No duplicate %s on the active screen" % id)
	var actions := _button(game, "Daily_action_explore")
	if is_instance_valid(actions):
		actions.grab_focus()
	var routine: Variant = game.get("interlude_engine")
	var day := int(routine.state["day"])
	var actions_before := int(routine.state["actions_left"])
	await _escape(view)
	_check(paused, "Esc pauses the scene tree")
	await _tap(view, game, "PauseOptions")
	var scroller := game.find_child("PauseCard", true, false)
	_check(scroller != null and scroller.find_children("*", "ScrollContainer", true, false).is_empty(), "Pause options have no scrolling")
	var motion := _button(game, "PauseReducedMotion")
	if motion != null:
		var before: bool = ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)
		await _tap(view, game, "PauseReducedMotion")
		_check(bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false)) != before,
			"Reduced motion actually changes the existing accessibility preference")
		await _tap(view, game, "PauseReducedMotion")
	await _escape(view)
	_check(paused and _button(game, "PauseResume") != null, "Esc returns from Options to Pause first")
	await _escape(view)
	_check(not paused and is_same(game.get("interlude_engine"), routine), "Resume keeps the live routine rather than rebuilding it")
	if is_instance_valid(actions) and actions.is_visible_in_tree():
		_check(view.gui_get_focus_owner() == actions, "Keyboard focus returns to the underlying action")
	_check(int(routine.state["day"]) == day and int(routine.state["actions_left"]) == actions_before,
		"Opening options cannot spend an action or advance a day")
	await _tap(view, game, "OpenPauseMenu")
	await _tap(view, game, "PauseSaveExit")
	var save_before := FileAccess.get_file_as_string(Store.SAVE_PATH)
	DirAccess.remove_absolute(Store.BACKUP_PATH)
	_check(DirAccess.make_dir_absolute(Store.BACKUP_PATH) == OK, "Inject a blocked save")
	await _tap(view, game, "PauseConfirmExit")
	_check(paused and game.find_child("PauseSaveError", true, false) != null, "Failed save keeps the player in the overlay with feedback")
	_check(FileAccess.get_file_as_string(Store.SAVE_PATH) == save_before, "Failed save preserves prior bytes")
	_check(DirAccess.remove_absolute(Store.BACKUP_PATH) == OK, "Clear injected blocker")
	await _tap(view, game, "PauseConfirmExit")
	_check(not paused and _button(game, "TitleCampaigns") != null and _button(game, "TitleCampaigns").is_visible_in_tree(),
		"Successful save returns to the title screen")
	var after := Store.load_save()
	_check(int(after.get("campaigns", {}).get("love_beyond", {}).get("interludes", {}).get("homestead_haniel", {}).get("day", -1)) == day,
		"Success writes the current routine to the correct campaign")
	game.free()


func _test_battle(view: SubViewport) -> void:
	var game := _open_scene(view)
	game.set("save_data", _fixture())
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_party_battle_start", "cliffside_alley")
	await process_frame
	await process_frame
	var engine: Variant = game.get("party_battle")
	var cursor: int = engine.cursor
	var hp: int = engine.enemies[0]["hp"]
	await _tap(view, game, "OpenPauseMenu")
	_check(paused, "On-screen Pause works from a real party fight")
	var frozen := Timer.new()
	game.add_child(frozen)
	frozen.one_shot = true
	frozen.start(0.08)
	await create_timer(0.15).timeout
	_check(frozen.time_left > 0.075 and engine.cursor == cursor and int(engine.enemies[0]["hp"]) == hp,
		"Underlying timers and battle state are frozen")
	await _tap(view, game, "PauseResume")
	_check(not paused and is_same(game.get("party_battle"), engine), "Resume leaves the identical party fight running")
	await create_timer(0.13).timeout
	_check(frozen.is_stopped(), "Underlying gameplay timers resume")
	game.free()


func _test_saved_outing(view: SubViewport) -> void:
	var game := _open_scene(view)
	var fixture := _fixture()
	var seed := 1225
	var day := 0
	while int(game.call("_cliffside_boss_roll", seed, day)) >= 5:
		day += 1
	fixture["campaigns"]["love_beyond"]["adventures"] = {"cliffside_boss_seed": seed, "day": day}
	_check(Store.write_save(fixture), "Write isolated outing fixture")
	game.set("save_data", fixture)
	game.call("_enter_cliffside_day", "asmodeus")
	await process_frame
	await process_frame
	await _tap(view, game, "Daily_action_explore")
	await _tap(view, game, "CliffsideWyvernDiscovery")
	await _tap(view, game, "AdventureChoice_fight")
	var engine: Variant = game.get("party_battle")
	if engine == null:
		_check(false, "Optional encounter starts the real saved outing")
		game.free()
		return
	var hp: int = engine.enemies[0]["hp"]
	var bytes := FileAccess.get_file_as_string(Store.SAVE_PATH)
	await _tap(view, game, "OpenPauseMenu")
	var leave := _button(game, "PauseSaveExit")
	_check(leave != null and leave.text == "Exit to Saved Outing", "A persisted fight advertises its resumable outing")
	await _tap(view, game, "PauseSaveExit")
	await _tap(view, game, "PauseConfirmExit")
	_check(FileAccess.get_file_as_string(Store.SAVE_PATH) == bytes and not paused, "Exit does not withdraw from or resave the outing")
	var reopened := _open_scene(view)
	game.free()
	reopened.call("_enter_cliffside_day", "asmodeus")
	await process_frame
	await process_frame
	await _tap(view, reopened, "Daily_action_explore")
	await _tap(view, reopened, "AdventureResume")
	var resumed: Variant = reopened.get("party_battle")
	_check(resumed != null and int(resumed.enemies[0]["hp"]) == hp, "Reopen the exact same outing from disk")
	reopened.free()


func _test_blades(view: SubViewport) -> void:
	var game := _open_scene(view)
	await process_frame
	await process_frame
	var love_bytes := FileAccess.get_file_as_string(Store.SAVE_PATH)
	await _tap(view, game, "TitleCampaigns")
	await _tap(view, game, "CampaignChoice_blades")
	await _tap(view, game, "BladesBegin")
	var bytes := FileAccess.get_file_as_string(Blades.PATH)
	await _tap(view, game, "BladesAdvance")
	await _tap(view, game, "OpenPauseMenu")
	var leave := _button(game, "PauseSaveExit")
	_check(leave != null and leave.text == "Exit to Checkpoint", "Blades does not advertise saving an arbitrary line")
	await _tap(view, game, "PauseSaveExit")
	await _tap(view, game, "PauseCancelExit")
	await _tap(view, game, "PauseResume")
	_check(game.find_child("BladesStoryText", true, false) != null, "Cancel resumes the same Blades reader")
	await _tap(view, game, "OpenPauseMenu")
	await _tap(view, game, "PauseSaveExit")
	await _tap(view, game, "PauseConfirmExit")
	_check(FileAccess.get_file_as_string(Blades.PATH) == bytes and FileAccess.get_file_as_string(Store.SAVE_PATH) == love_bytes,
		"Leaving through Pause changes neither an existing Blades nor Love Beyond save")
	game.free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	await _test_routine(view)
	view.size = Vector2i(740, 360)
	await _test_battle(view)
	await _test_saved_outing(view)
	view.size = Vector2i(1280, 720)
	await _test_blades(view)
	view.free()
	_check(not paused, "No scene leaves the tree paused")
	if failures == 0:
		print("PAUSE MENU PASS: phone/desktop input, no scroll, focus, timers, save rollback, and campaign isolation.")
	quit(0 if failures == 0 else 1)
