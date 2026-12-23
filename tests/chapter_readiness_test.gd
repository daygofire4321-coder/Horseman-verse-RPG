extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Readiness := preload("res://scripts/core/chapter_readiness.gd")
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
func _tap(view: SubViewport, b: Button) -> void:
	_check(b != null and b.is_visible_in_tree() and not b.disabled, "Reachable control")
	if b == null or not b.is_visible_in_tree() or b.disabled:
		return
	_check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(2).encloses(b.get_global_rect()), "Button fits viewport")
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = b.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		view.push_input(event, true)
	await _settle()
func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for mode in ["story", "normal", "hard", "nightmare"]:
		var expected: Array = {"story":[1,1,2,3], "normal":[1,2,3,4], "hard":[2,3,4,5], "nightmare":[2,3,4,5]}[mode]
		for pair in [[3,0],[5,1],[7,2],[10,3],[17,3]]:
			_check(Readiness.recommended(pair[0],mode) == expected[pair[1]], "Mode-aware level at Part %d" % pair[0])
	var old := Store.new_save()
	old.campaigns["love_beyond"] = {"opening_parts_completed": 6, "interludes":{"after_part_four":{"level":3}}, "party":{"active":["asmodeus","haniel",""]}}
	var prior := old.duplicate(true)
	_check(Readiness.party_levels(old) == [3,1], "Legacy interlude snapshot retained")
	_check(old == prior, "Advisory calculation never changes save")
	var view := SubViewport.new()
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	for size_value in [Vector2i(1280,720),Vector2i(360,640),Vector2i(818,360)]:
		view.size = size_value
		game.save_data = Store.new_save()
		game.save_data.settings.difficulty = "nightmare"
		game.save_data.campaigns["love_beyond"] = {"opening_parts_completed":9,"progression":{"asmodeus":{"level":2},"haniel":{"level":3}}}
		game._show_love_campaign()
		await _settle()
		var start := game.find_child("ArcOneContinueStory", true, false) as Button
		_check(start != null and "Rec Lv 5" in start.text and "No food or daily actions" in start.tooltip_text, "Chapter preparation advertised without gate")
		# Compact deck can put the chapter on another page.
		var deck := game.find_child("CampaignPageControls", true, false)
		if deck != null:
			for i in deck.total:
				if start.is_visible_in_tree():
					break
				deck.page = i
				deck._rebuild()
				await _settle()
		await _tap(view, start)
		_check(game.story_events[game.event_index].get("arc_part") == 10, "Below recommended party enters Part Ten")
		_check("suggested Lv 5" in game.message.text and "Party Lv 2–3" in game.message.text, "Actual saved party compared nonblockingly")
		_check("Continue anytime" in game.message.text, "No mandatory level gate")
		var next := game.find_child("DialogueNextPage",true,false) as Button
		for i in 3:
			if next == null or not next.is_visible_in_tree() or next.disabled:
				break
			await _tap(view,next)
		var enter := game.action_row.get_child(0) as Button
		await _tap(view,enter)
		_check(game.story_events[game.event_index].get("kind") != "title", "Normal story progresses after guidance")
	quit(1 if failures else 0)
