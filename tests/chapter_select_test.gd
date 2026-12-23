extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Blades := preload("res://scripts/blades/blades_save.gd")
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _settle() -> void:
	for i in 7:
		await process_frame


func _tap(view: SubViewport, game: Node, key: String) -> void:
	var button := game.find_child(key, true, false) as Button
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "Reachable button: " + key)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		view.push_input(event, true)
	await _settle()


func _fits(view: SubViewport, node: Node, prefix: String) -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1)
	for button in node.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and str(button.name).begins_with(prefix):
			_check(bounds.encloses(button.get_global_rect()), "%s fits %s (%s)" % [button.name, view.size, button.get_global_rect()])


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	await _settle()
	await _tap(view, game, "TitleCampaigns")
	await _tap(view, game, "CampaignChoice_love_beyond")
	await _tap(view, game, "LoveChapterSelect")
	_check(game.find_child("LoveReplayPart1", true, false) == null, "Fresh Love Beyond save has no cleared chapter.")
	game._start_love_replay(1)
	_check(game._replay_part == 0 and not FileAccess.file_exists(Store.SAVE_PATH), "Direct locked launch is rejected without writing.")
	var chapters: Array = game._love_chapters()
	_check(chapters.size() == 17, "Finds all seventeen authored parts.")
	game.story_mode = true
	game.event_index = chapters[0].start
	game._show_event()
	game._skip_story_dialogue()
	_check(game._love_cleared_through() == 1 and game.story_events[game.event_index].kind == "gather",
		"Real skip unlocks Part One but doesn't skip Part Two gathering.")
	for i in 3:
		game._collect_branch()
	game._advance_event()
	game._skip_story_dialogue()
	_check(game._love_cleared_through() == 2 and game.story_events[game.event_index].kind == "battle",
		"Part Two becomes available only after entering Part Three.")
	_check(game._completed_story_part() == 0, "Early replays do not alter original gameplay milestones.")
	game._show_love_campaign()
	game.save_data = Store.new_save()
	game.save_data.campaigns["love_beyond"] = {"opening_parts_completed": 3,
		"interlude_checkpoint": {"id": "after_part_four", "event_index": 95}}
	_check(game._love_cleared_through() == 4, "Existing after-Part-Four checkpoints qualify without migration.")
	game.save_data.campaigns.love_beyond["interludes"] = {"after_part_five": {"day": 8}}
	_check(game._love_cleared_through() == 5, "Older post-Part-Five routine also qualifies.")

	var fixture := {"opening_parts_completed": 17, "arc1_continuation_checkpoint": "custom_marker",
		"arc1_story_flags": {"remember_this": true}, "inventory": {"gold": 700}, "other": [1, 2, 3]}
	game.save_data.campaigns["love_beyond"] = fixture
	_check(Store.write_save(game.save_data), "Seed existing campaign save and backup.")
	var live := FileAccess.get_file_as_string(Store.SAVE_PATH)
	var backup := FileAccess.get_file_as_string(Store.BACKUP_PATH)
	game._show_love_chapters()
	await _settle()
	await _tap(view, game, "LoveReplayPart1")
	await _settle()
	_check(game._replay_part == 1, "Player can select a replay by pointer.")
	game.save_data.campaigns.love_beyond["other"].append(99)
	_check(game._write_campaign_save(game.save_data), "Replay can discard a candidate write without touching disk.")
	game._skip_story_dialogue()
	_check(game._replay_part == 0 and game.save_data.campaigns.love_beyond.other.size() == 3, "Replay completion restores the campaign model.")

	var interactions := 0
	var fights := 0
	for row: Dictionary in chapters:
		game._start_love_replay(row.part)
		_check(game._replay_part == row.part and game.event_index == row.start, "Starts Part %d at its title." % row.part)
		for step in range(120):
			if game._replay_part == 0:
				break
			var choice := game.find_child("SecretBypass", true, false) as Button
			if choice != null and choice.is_visible_in_tree():
				choice.pressed.emit()
				continue
			_check(game.event_index < row.stop, "Replay cannot enter the next chapter or routine.")
			var beat: Dictionary = game.story_events[game.event_index]
			match str(beat.kind):
				"gather":
					interactions += 1
					for i in 3:
						game._collect_branch()
				"arc_interaction":
					interactions += 1
					game._arc_accept_interaction(beat.arc_key)
					continue
				"battle":
					_check(game.bear_mode and game.duel != null, "Grizzly battle is still playable in replay.")
					fights += 1
					game._bear_rescue()
					continue
				"alley_wave":
					_check(game.alley_mode and game.wave_engine != null, "Both scripted alley wave engines are loaded.")
					fights += 1
					game._finish_alley_wave()
					continue
			game._advance_event()
		_check(game._replay_part == 0, "Returns to Chapter Select after Part %d." % row.part)
		await process_frame
	_check(interactions >= 7 and fights == 3, "Replay retains gathering, scripted interactions, and all three battle beats.")
	for dimensions in [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(650, 320), Vector2i(320, 420)]:
		view.size = dimensions
		await _settle()
		_fits(view, game.frontend, "LoveReplayPart")
		_fits(view, game.frontend, "ChapterSelectBack")
		var deck := game.find_child("CampaignPageControls", true, false)
		if deck != null:
			for pg in deck.total:
				deck.page = pg
				deck._rebuild()
				await _settle()
				_fits(view, game.frontend, "LoveReplayPart")
				_fits(view, game.frontend, "CampaignPage")
				_fits(view, game.frontend, "ChapterSelectBack")
	game._start_love_replay(16)
	_check(game._pause_exit_description().action == "Exit Replay" and game._pause_team_gate().is_empty(), "Pause offers replay exit, not saving or team changes.")
	_check(game._pause_exit() == "" and game._replay_part == 0, "Exits playback through pause without changing progress.")
	_check(live == FileAccess.get_file_as_string(Store.SAVE_PATH) and backup == FileAccess.get_file_as_string(Store.BACKUP_PATH), "All seventeen Love Beyond replays leave save and backup byte-identical.")

	var blade_fixture := Blades.initial()
	blade_fixture["checkpoint"] = "before_the_bakery"
	_check(Blades.write(blade_fixture), "Seed partway through a Blades chapter.")
	var blades_original := FileAccess.get_file_as_string(Blades.PATH)
	game._open_campaign("blades")
	var opener = game._blades_opening
	opener._go("chapters")
	var cleared: Array = opener._cleared_sections()
	_check(cleared.size() == 1 and cleared[0].id == "calysta_opening", "Partial Chapter One only unlocks the finished opener.")
	opener._open_replay("clover_dream")
	_check(not opener.replaying, "Blades rejects a chapter that is in progress.")
	await _settle()
	await _tap(view, opener, "BladesReplay_calysta_opening")
	var stop: int = opener.replay_end
	for i in range(60):
		if not opener.replaying:
			break
		_check(opener.page_index < stop, "Blades stays in its selected chapter.")
		opener.primary.disabled = false
		opener._advance_story()
	_check(opener.mode == "chapters" and not opener.replaying, "Blades returns after the single selected section.")
	_check(blades_original == FileAccess.get_file_as_string(Blades.PATH), "Partial-progress Blades replay preserves its checkpoint.")

	blade_fixture["checkpoint"] = "opening_complete"
	_check(Blades.write(blade_fixture), "Seed all Blades chapters cleared.")
	blades_original = FileAccess.get_file_as_string(Blades.PATH)
	var blades_backup := FileAccess.get_file_as_string(Blades.PATH + ".bak")
	opener.progress = Blades.read()
	opener._go("chapters")
	_check(opener._cleared_sections().size() == 3, "All three authored Blades sections appear once cleared.")
	for dimensions in [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(650, 320)]:
		view.size = dimensions
		await _settle()
		_fits(view, opener, "BladesReplay")
		_fits(view, opener, "BladesChaptersBack")
	await _tap(view, opener, "BladesReplay_clover_dream")
	_check(opener.replaying and opener.story_pages[opener.page_index].section == "clover_dream", "Select Chapter One directly.")
	opener.leave_replay()
	await _settle()
	await _tap(view, opener, "BladesReplay_clover_store")
	_check(opener.page_index > 0 and opener.story_pages[opener.page_index].section == "clover_store", "Select Chapter Three directly.")
	_check(game._pause_exit() == "" and opener.mode == "chapters" and not opener.replaying, "Blades exits back to its chapter list.")
	_check(blades_original == FileAccess.get_file_as_string(Blades.PATH) and blades_backup == FileAccess.get_file_as_string(Blades.PATH + ".bak")
		and live == FileAccess.get_file_as_string(Store.SAVE_PATH), "Neither campaign nor the Blades backup changes.")
	game.free()
	view.free()
	if failures == 0:
		print("CHAPTER SELECT PASS: genuine clear gates, all 20 chapter starts, battle/interactions, touch-size paging, clean exits and byte-identical saves.")
	quit(0 if failures == 0 else 1)
