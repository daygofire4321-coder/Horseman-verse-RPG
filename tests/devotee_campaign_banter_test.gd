extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Content := preload("res://scripts/core/content_store.gd")
const Devotee := "infernal_devotee_ally"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _settle() -> void:
	for i in 5:
		await process_frame

func _click_next(view: SubViewport, game: Node) -> void:
	await _settle()
	var reader: RefCounted = game._reader
	while reader.pages.visible and not reader.next.disabled:
		reader.next.pressed.emit()
		await _settle()
	var button := game.action_row.get_child(0) as Button
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "Continue reachable.")
	if button == null or button.disabled or not button.is_visible_in_tree():
		return
	_check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2.0).encloses(button.get_global_rect()), "Continue fits %s: %s" % [view.size, button.get_global_rect()])
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		view.push_input(event, true)
	await _settle()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	var cues: Array = Content.read_dictionary("res://data/conversations/devotee_campaign.json").cues
	var count := 0
	for size in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:
		var view := SubViewport.new()
		view.size = size
		root.add_child(view)
		var game = Game.instantiate()
		view.add_child(game)
		await _settle()
		game.save_data = Store.new_save()
		game.save_data.campaigns["love_beyond"] = {"opening_parts_completed":17,
			"arc1_story_flags":{"bounty_devotee_recruited":true},
			"party":{"active":["asmodeus","haniel",Devotee]}, "economy":{"gold":50}}
		_check(Store.write_save(game.save_data), "Saved recruited fixture.")
		game._show_love_campaign()
		var events: Array = game.story_events.duplicate(true)
		# The replay menu is a legitimate way for a recruit obtained late to see earlier asides.
		var live := FileAccess.get_file_as_string(Store.SAVE_PATH)
		var backup := FileAccess.get_file_as_string(Store.BACKUP_PATH)
		for cue: Dictionary in cues:
			game._start_love_replay(int(cue.part))
			await _settle()
			_check(game._replay_part == int(cue.part),"Replay open.")
			var anchor := -1
			for i in range(game.event_index,game._replay_end):
				if game.story_events[i].get("text","") == cue.after_text:
					_check(anchor == -1,"Unique cue " + str(cue.id))
					anchor = i
			_check(anchor >= 0,"Canon anchor exists " + str(cue.id))
			if anchor < 0:
				game._leave_love_replay()
				continue
			game.event_index = anchor
			game._show_event()
			await _click_next(view,game)
			for line: Array in cue.lines:
				_check(game.event_index == anchor and game.speaker.text == line[0] and game.message.text == line[1], "Rendered banter " + str(cue.id) + " " + str(line[0]))
				_check(not game._devotee_banter.is_empty() and game._vn_current_key == game._devotee_banter_key(), "Independent history key.")
				_check(game.portrait_left.texture != null and game.portrait_right.texture != null, "Banter portraits installed.")
				if line[0] == "HANIEL [SIGNING]":
					_check(bool(game.portrait_right.get_meta("signing_fit",false)), "Haniel signs.")
				await _click_next(view,game)
			_check(game._devotee_banter.is_empty() and game.event_index == anchor+1, "Returned to exact next canon event.")
			game._leave_love_replay()
			count += 1
		_check(game.story_events == events,"Canon event array remains byte-equivalent.")
		_check(FileAccess.get_file_as_string(Store.SAVE_PATH) == live and FileAccess.get_file_as_string(Store.BACKUP_PATH) == backup, "Replays preserve both save files.")
		# Recruited but benched, or injected into a locked roster, never speaks.
		for recruited in [true,false]:
			game.save_data.campaigns.love_beyond.arc1_story_flags.bounty_devotee_recruited = recruited
			game.save_data.campaigns.love_beyond.party.active = ["asmodeus","haniel","alric"] if recruited else ["asmodeus","haniel",Devotee]
			game._start_love_replay(11)
			game.event_index = int(game.arc_key_index["11/homestead_table/5"])
			game._show_event()
			var anchor: int = game.event_index
			await _click_next(view,game)
			_check(game._devotee_banter.is_empty() and game.event_index == anchor+1,"Bench/locked character excluded.")
			game._leave_love_replay()
		# Actual main story: keep stable checkpoint, skip, change party while speaking.
		game.save_data.campaigns.love_beyond.arc1_story_flags.bounty_devotee_recruited = true
		game.save_data.campaigns.love_beyond.party.active = ["asmodeus","haniel",Devotee]
		game.save_data.campaigns.love_beyond.opening_parts_completed = 10
		game.save_data.campaigns.love_beyond.arc1_continuation_checkpoint = "11/homestead_table/5"
		game._arc_begin_or_resume()
		await _click_next(view,game)
		_check(game._devotee_banter.get("id","") == "table","Live continue reaches cameo.")
		game._arc_bookmark_and_exit()
		_check(game.save_data.campaigns.love_beyond.arc1_continuation_checkpoint == "11/homestead_table/5","Bookmark retains stable canon anchor.")
		game._arc_begin_or_resume()
		await _click_next(view,game)
		# Auto uses the same transition, without moving a canon cursor mid-aside.
		var first_page: int = game._devotee_banter_page
		game._vn_speed = 1
		await _settle()
		game._vn_tick()
		game._vn_cancel_auto()
		_check(game._devotee_banter_page == first_page+1, "Auto advances an optional line.")
		game.save_data.campaigns.love_beyond.party.active = ["asmodeus","haniel","alric"]
		await _click_next(view,game)
		_check(game._devotee_banter.is_empty() and game.story_events[game.event_index].arc_key == "11/homestead_table/6","Removing from party ends optional comment.")
		game.save_data.campaigns.love_beyond.party.active = ["asmodeus","haniel",Devotee]
		game.event_index = int(game.arc_key_index["11/homestead_table/5"])
		game._show_event()
		await _click_next(view,game)
		game._skip_story_dialogue()
		_check(game._devotee_banter.is_empty(),"Skip scene dismisses optional dialogue.")
		game.event_index = int(game.arc_key_index["11/homestead_table/5"])
		game._show_event()
		await _click_next(view,game)
		# All six replays were read, so read-skip can walk the aside but must
		# stop before the next unread original dialogue or an interaction.
		game._vn_skip_read()
		_check(game._devotee_banter.is_empty() and game.event_index > int(game.arc_key_index["11/homestead_table/5"]), "Read skip passes acknowledged optional dialogue.")
		view.free()
		await _settle()
	print("Devotee campaign banter: %d cue presentations, 3 layouts; failures=%d" % [count,failures])
	quit(1 if failures else 0)
