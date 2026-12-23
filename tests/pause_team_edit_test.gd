extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, what: String) -> void:
	if not condition:
		failures += 1
		push_error(what)


func _button(game: Node, id: String) -> Button:
	return game.find_child(id, true, false) as Button


func _tap(view: SubViewport, game: Node, id: String) -> void:
	var b := _button(game, id)
	var available := b != null and b.is_visible_in_tree() and not b.disabled
	_expect(available, "%s is visible and enabled at %s" % [id, view.size])
	if not available:
		return
	_expect(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(b.get_global_rect()), "%s fits without scrolling" % id)
	var p := b.get_global_rect().get_center()
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		input.global_position = p
		input.position = p
		view.push_input(input, true)
	for i in 3:
		await process_frame


func _open(view: SubViewport) -> Control:
	var game := Game.instantiate() as Control
	view.add_child(game)
	return game


func _find_move(game: Control, view: SubViewport, id: String) -> Button:
	for i in 5:
		var prev := _button(game, "TeamMovePrev")
		if prev == null or prev.disabled:
			break
		await _tap(view, game, "TeamMovePrev")
	for i in 5:
		var b := _button(game, "TeamMove_" + id)
		if b != null:
			return b
		var next := _button(game, "TeamMoveNext")
		if next == null or next.disabled:
			break
		await _tap(view, game, "TeamMoveNext")
	_expect(false, "Move is reachable on the paged editor: " + id)
	return null


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var fixture := Store.new_save()
	fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 17,
		"arc1_continuation_checkpoint": "fixture_checkpoint",
		"party": {"active": ["asmodeus", "haniel", "alric"]},
		"training": {"asmodeus": {"points": 7, "learned": ["black_ice_lance", "ice_aegis", "hellfire_ember", "dread_grasp"]}}}
	_expect(Store.write_save(fixture), "Seed the isolated Love Beyond save")
	var baseline: Dictionary = Store.load_save()["campaigns"]["love_beyond"]
	var blades_before := FileAccess.get_file_as_string(BladesSave.PATH) if FileAccess.file_exists(BladesSave.PATH) else ""
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	var game := _open(view)
	game.call("_enter_homestead", "asmodeus")
	await process_frame
	await process_frame
	var initial_routine: Variant = game.get("interlude_engine")
	await _tap(view, game, "OpenPauseMenu")
	await _tap(view, game, "PauseTeamEdit")
	await _tap(view, game, "TeamSlot_1")
	await _tap(view, game, "TeamPick_joren")
	_expect(Store.load_save()["campaigns"]["love_beyond"]["party"]["active"] == ["asmodeus", "joren", "alric"],
		"Choosing a reserve for the slot persists the real party")
	await _tap(view, game, "TeamEditMoves")
	await _tap(view, game, "TeamMoves_asmodeus")
	var starter := await _find_move(game, view, "attack")
	_expect(starter != null and starter.disabled and "Starter" in starter.text, "Starter moves are clearly protected")
	view.size = Vector2i(740, 360)
	for i in 4:
		await process_frame
	var fire := await _find_move(game, view, "hellfire_ember")
	_expect(fire != null and fire.text.ends_with("On"), "Trained moves start enabled")
	await _tap(view, game, "TeamMove_hellfire_ember")
	fire = _button(game, "TeamMove_hellfire_ember")
	_expect(fire != null and fire.text.ends_with("Off"), "The toggled move reports Off in the same panel")
	var disk := Store.load_save()
	_expect(disk["campaigns"]["love_beyond"]["move_loadouts"]["asmodeus"] == ["hellfire_ember"],
		"Only that optional move is removed from the loadout")
	_expect(disk["campaigns"]["love_beyond"]["training"] == baseline["training"]
		and disk["campaigns"]["love_beyond"]["arc1_continuation_checkpoint"] == "fixture_checkpoint",
		"Editing never spends training or rewinds the story")
	var saved_bytes := FileAccess.get_file_as_string(Store.SAVE_PATH)
	DirAccess.remove_absolute(Store.BACKUP_PATH)
	_expect(DirAccess.make_dir_absolute(Store.BACKUP_PATH) == OK, "Inject an isolated save failure")
	await _tap(view, game, "TeamMove_hellfire_ember")
	fire = _button(game, "TeamMove_hellfire_ember")
	_expect(fire != null and fire.text.ends_with("Off") and FileAccess.get_file_as_string(Store.SAVE_PATH) == saved_bytes,
		"A failed write neither changes the selection nor overwrites the save")
	DirAccess.remove_absolute(Store.BACKUP_PATH)
	await _tap(view, game, "TeamShowAllMoves")
	var restored: Dictionary = Store.load_save()["campaigns"]["love_beyond"]
	_expect(not restored.get("move_loadouts", {}).has("asmodeus"), "Show All restores the default move set")
	await _tap(view, game, "TeamMove_hellfire_ember")
	await _tap(view, game, "TeamBack")
	await _tap(view, game, "TeamBack")
	await _tap(view, game, "TeamBack")
	await _tap(view, game, "PauseResume")
	_expect(not paused and is_same(game.get("interlude_engine"), initial_routine), "Resume keeps the same day and actions")
	game.free()

	game = _open(view)
	game.call("_enter_homestead", "asmodeus")
	game.call("_party_battle_start", "cliffside_alley")
	await process_frame
	await process_frame
	var active := game.get("party_battle") as RefCounted
	var asmo: Dictionary = active.allies.filter(func(x: Dictionary) -> bool: return x.id == "asmodeus")[0]
	var ids: Array = asmo.moves.map(func(x: Dictionary) -> String: return str(x.get("id", "")))
	_expect(not ids.has("hellfire_ember") and ids.has("black_ice_lance"), "The next live party battle obeys the saved move set")
	await _tap(view, game, "OpenPauseMenu")
	var edit := _button(game, "PauseTeamEdit")
	_expect(edit != null and edit.disabled, "Team Edit is unavailable during a fight")
	await _tap(view, game, "PauseResume")
	game.call("_show_menu")
	await process_frame
	await process_frame
	await _tap(view, game, "CampaignChoice_love_beyond")
	var save_data: Dictionary = game.get("save_data")
	save_data["campaigns"]["love_beyond"]["adventures"] = {"outing": {"phase": "battle"}}
	await _tap(view, game, "OpenPauseMenu")
	edit = _button(game, "PauseTeamEdit")
	_expect(edit != null and edit.disabled and "Outing" in edit.text, "A pending saved outing locks team changes too")
	await _tap(view, game, "PauseResume")
	game.call("_show_menu")
	await process_frame
	await process_frame
	await _tap(view, game, "CampaignChoice_blades")
	await _tap(view, game, "OpenPauseMenu")
	_expect(_button(game, "PauseTeamEdit") == null, "Blades’ opening does not expose Love Beyond’s editor")
	_expect((FileAccess.get_file_as_string(BladesSave.PATH) if FileAccess.file_exists(BladesSave.PATH) else "") == blades_before,
		"Love Beyond Team Edit does not write to Blades")
	await _tap(view, game, "PauseResume")
	game.free()
	view.free()
	if failures == 0:
		print("TEAM EDIT PASS: pointer, reserve swap, paging, enabled/disabled, save rollback, battle loadout and campaign isolation.")
	quit(0 if failures == 0 else 1)
