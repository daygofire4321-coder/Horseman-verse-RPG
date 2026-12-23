extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const SaveStore := preload("res://scripts/core/save_store.gd")
const ACTIONS := {
	"set_beam": "Help Joren set the beam",
	"inspect_table": "Back to Joren",
	"return_toren": "Walk to Alric’s door",
	"buy_sculpture": "Buy the peacock-otter sculpture",
	"give_sculpture": "Bring the gift to Asmodeus",
	"enter_tower": "Enter the ruined tower"
}
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		if failures <= 16:
			push_error(note)

func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame

func _press_button(row: Node, text: String) -> bool:
	for option in row.get_children():
		if option is Button and option.text == text and not option.disabled:
			option.pressed.emit()
			return true
	return false

func _continue(game: Node) -> bool:
	var button := game.get("frontend_body").find_child("ArcOneContinueStory", true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true

func _chapter_pass(size: Vector2i) -> void:
	var save := SaveStore.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 10}
	_check(SaveStore.write_save(save), "Write isolated story fixture.")
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var game := Game.instantiate()
	viewport.add_child(game)
	game.call("_show_love_campaign")
	_check(_continue(game), "Part 11 can be opened with Continue Story.")
	var screen := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
	var reached: Array[int] = []
	var lines := 0
	var settled_pages := 0
	var checked_bookmark := false
	for _index in range(380):
		await _settle()
		var secret := game.find_child("SecretBypass", true, false) as Button
		if is_instance_valid(secret) and secret.is_visible_in_tree():
			# This suite follows the canon conversation, not optional battles.
			_check(screen.encloses(secret.get_global_rect()), "Secret choice stays reachable in compact layout.")
			secret.pressed.emit()
			continue
		var events: Array = game.get("story_events")
		var beat: Dictionary = events[game.get("event_index")]
		var kind: String = beat.get("kind", "")
		var part: int = beat.get("arc_part", 0)
		var key: String = beat.get("arc_key", "")
		var row: HBoxContainer = game.get("action_row")
		var message: Label = game.get("message")
		if kind == "line":
			lines += 1
			_check(message.text == beat["text"], "Wrong text at " + key)
		if kind in ["line", "title", "arc_interaction", "arc_end"]:
			_check(message.is_visible_in_tree() and message.get_visible_line_count() > 0 and screen.encloses(message.get_global_rect()),
				"Dialogue is clipped/offscreen for %s at %s." % [key, size])
			_check(screen.encloses(row.get_global_rect()), "Story action bar offscreen for %s at %s." % [key, size])
			settled_pages += 1
		if kind == "arc_end":
			reached.append(part)
			if part == 17:
				break
			if not _press_button(row, "Continue to Part %d" % (part + 1)):
				_check(false, "Cannot continue after Part %d." % part)
				break
			continue
		var reader = game.get("_reader")
		if reader != null and reader.active:
			while reader.next.visible and not reader.next.disabled:
				var old: int = message.lines_skipped
				reader.next.pressed.emit()
				await _settle()
				_check(message.lines_skipped > old and message.get_visible_line_count() > 0,
					"Paging lost text at %s, %s." % [key, size])
				settled_pages += 1
				if message.lines_skipped <= old:
					break
		if not checked_bookmark and kind == "line" and part == 11 and lines >= 5:
			checked_bookmark = true
			var frame := game.call("_legacy_dialogue_frame") as Control
			var left: TextureRect = game.get("portrait_left")
			if left.visible and not bool(left.get_meta("signing_fit", false)):
				_check(absf(left.get_global_rect().end.y - frame.get_global_rect().position.y) <= 5.0,
					"Standing portrait is grounded against the dialogue frame.")
			_check(_press_button(row, "Save and exit"), "A Part 11 line can be bookmarked.")
			game.free()
			game = Game.instantiate()
			viewport.add_child(game)
			game.call("_show_love_campaign")
			_check(_continue(game), "Part 11 bookmark can resume from a fresh instance.")
			await _settle()
			var reloaded: Dictionary = game.get("story_events")[game.get("event_index")]
			_check(reloaded["arc_key"] == key, "Bookmark did not resume the exact authored line.")
			row = game.get("action_row")
			reader = game.get("_reader")
			while reader.next.visible and not reader.next.disabled:
				reader.next.pressed.emit()
		if kind == "line":
			if not _press_button(row, "Continue"):
				_check(false, "Line cannot advance: " + key)
				break
		elif kind == "title":
			var button := row.get_child(0) as Button
			_check(not button.disabled, "Chapter title can be entered.")
			button.pressed.emit()
		elif kind == "arc_interaction":
			if not _press_button(row, ACTIONS.get(beat["interaction"], "")):
				_check(false, "Missing active story interaction at " + key)
				break
		else:
			_check(false, "Unexpected Chapter 11–17 event: " + key)
			break
	_check(reached == [11, 12, 13, 14, 15, 16, 17], "Every chapter reaches its authored end: " + str(reached))
	_check(checked_bookmark and lines >= 225, "All expected dialogue was tested (found %d)." % lines)
	print("Dialogue route ", size, ": ", lines, " authored lines; ", settled_pages, " visible pages including transitions.")
	viewport.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	for size in [Vector2i(360, 640), Vector2i(740, 360)]:
		await _chapter_pass(size)
	print("PLAYTEST READABLE DIALOGUE: %s (%d failures)." % ["PASS" if failures == 0 else "FAIL", failures])
	quit(int(failures > 0))
