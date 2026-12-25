extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Moments := preload("res://scripts/core/bond_conversations.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)
func _frames() -> void:
	for i in 5:
		await process_frame
func _node(game: Node,id: String) -> Control:
	return game.find_child(id,true,false) as Control
func _tap(view: SubViewport,control: Control) -> void:
	_check(control != null and control.is_visible_in_tree(),"Clickable control")
	if control == null or not control.is_visible_in_tree():
		return
	_check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(control.get_global_rect()),"Fits %s: %s" % [control.name,control.get_global_rect()])
	var point := control.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		view.push_input(event,true)
	await _frames()
func _reveal(view: SubViewport,game: Node,id: String) -> void:
	for i in 14:
		var control := _node(game,id)
		if is_instance_valid(control) and control.is_visible_in_tree():
			return
		var next := _node(game,"RoutineNextPage") as Button
		if next == null or not next.is_visible_in_tree():
			next = _node(game,"CampaignPageNext") as Button
		if next == null or next.disabled:
			break
		await _tap(view,next)
func _fixture(part: int = 16) -> Dictionary:
	var data := Save.new_save()
	data["campaigns"]["love_beyond"] = {"opening_parts_completed":part,
		"training":{"asmodeus":{"points":10},"alric":{"points":10}},
		"household_food":{"food":6,"hunger":10},"economy":{"gold":70},
		"field_outcomes":{"quiet_walk":"done"},"party":{"active":["asmodeus","haniel","alric"]}}
	return data
func _without_record(data: Dictionary) -> Dictionary:
	var out := data.duplicate(true)
	out["campaigns"]["love_beyond"].erase("bond_conversations_seen")
	return out
func _play_scene(view: SubViewport,game: Node,id: String,finish: bool=true) -> void:
	await _reveal(view,game,"BondMoment_"+id)
	await _tap(view,_node(game,"BondMoment_"+id))
	var first := _node(game,"BondMomentSpeaker") as Label
	_check(first != null and first.is_visible_in_tree(),"Dialogue shown for "+id)
	var before: Dictionary = game.save_data.duplicate(true)
	if not finish:
		await _tap(view,_node(game,"BondMomentLeave"))
		_check(game.save_data == before,"Leaving scene doesn't write record")
		return
	for i in range(8):
		var next := _node(game,"BondMomentNext") as Button
		if next == null:
			break
		var who := _node(game,"BondMomentSpeaker") as Label
		var portrait := _node(game,"BondMomentPortrait") as TextureRect
		_check(portrait != null and portrait.texture != null,"Portrait available for each line: "+id)
		if who != null and who.text.begins_with("Haniel"):
			_check("signing" in who.text,"Haniel signs")
		var scroller := _node(game,"PartyPanelScroll") as ScrollContainer
		_check(scroller != null and scroller.vertical_scroll_mode==ScrollContainer.SCROLL_MODE_DISABLED,"Scene paged without scroll")
		await _tap(view,next)
	_check(Moments.seen(game.save_data,id),"Finished scene recorded: "+id)
	_check(_without_record(game.save_data)==_without_record(before),"No resource or story mutation")
func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	_check(Moments.rows().size()==13,"Thirteen authored scenes")
	_check(Moments.choices(_fixture(8),"extras",8).is_empty(),"No late-character spoilers")
	_check(Moments.choices(Save.new_save(),"forest",3).is_empty(),"No premature unlocks")
	var view := SubViewport.new()
	view.size=Vector2i(1280,720)
	root.add_child(view)
	var game=Game.instantiate()
	view.add_child(game)
	game.save_data = Save.new_save()
	game.selected_campaign = "love_beyond"
	game.save_data["campaigns"]["love_beyond"] = {"opening_parts_completed":3}
	# Synthetic progressed saves must seed recovery eligibility like real loads.
	game._seed_power_recoveries()
	game._enter_interlude("after_part_four")
	await _frames()
	_check(Moments.choices(game.save_data,"forest",4).is_empty(),"Meal moment initially locked")
	await _tap(view,_node(game,"RoutineManageTab"))
	await _reveal(view,game,"HouseholdShareMeal")
	var meal := _node(game,"HouseholdShareMeal")
	if meal == null or not meal.is_visible_in_tree():
		await _tap(view,_node(game,"RoutineTodayTab"))
		await _reveal(view,game,"HouseholdShareMeal")
	await _tap(view,_node(game,"HouseholdShareMeal"))
	_check(game.save_data.campaigns.love_beyond.get("bond_moment_first_meal",false),"Actual meal unlocks moment permanently")
	_check(not Moments.choices(game.save_data,"forest",4).is_empty(),"Successful meal exposes scene")
	game.save_data=_fixture(16)
	game._seed_power_recoveries()
	game.selected_campaign="love_beyond"
	game._enter_homestead("asmodeus")
	await _frames()
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(818,360),Vector2i(320,420)]:
		view.size=shape
		game._draw_interlude()
		await _frames()
		await _tap(view,_node(game,"RoutineManageTab"))
		await _reveal(view,game,"DailyQuietMoments")
		await _tap(view,_node(game,"DailyQuietMoments"))
		await _play_scene(view,game,"the_straight_row",false)
		await _play_scene(view,game,"the_straight_row")
		var seen: Array=game.save_data.campaigns.love_beyond.get("bond_conversations_seen",[])
		_check(seen.count("the_straight_row")==1,"Rewatch doesn't duplicate records")
		await _tap(view,_node(game,"BondMomentsBack"))
	_check(Save.load_save().campaigns.love_beyond.bond_conversations_seen.has("the_straight_row"),"Record persisted")
	game._show_bond_moments("homestead")
	await _frames()
	for id in ["not_yet","measure_twice","back_in_one_piece","backward_knees"]:
		await _play_scene(view,game,id)
	game._enter_cliffside_day("asmodeus")
	await _frames()
	game._show_bond_moments("cliffside")
	await _frames()
	for id in ["smiths_hands","an_honest_trade"]:
		await _play_scene(view,game,id)
	game._enter_interlude("after_part_four")
	await _frames()
	game._show_bond_moments("forest")
	await _frames()
	for id in ["good_piece","say_again","little_things"]:
		await _play_scene(view,game,id)
	game._show_love_extras()
	await _frames()
	await _reveal(view,game,"LoveBonusBondMoments")
	await _tap(view,_node(game,"LoveBonusBondMoments"))
	for id in ["strategic_paperwork","beneath_the_stars","a_very_serious_face"]:
		await _play_scene(view,game,id)
	_check(game.save_data.campaigns.love_beyond.bond_conversations_seen.size()==13,"Every optional scene once")
	game._replay_part=5
	var before: Dictionary=game.save_data.duplicate(true)
	game._finish_bond_moment("extras","strategic_paperwork")
	_check(game.save_data==before,"Replay cannot commit moments")
	print("Bond moments: %d failure(s)" % failures)
	quit(1 if failures else 0)
