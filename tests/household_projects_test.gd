extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Projects := preload("res://scripts/core/household_projects.gd")
const Household := preload("res://scripts/core/household_food.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func settle() -> void:
	for i in range(7): await process_frame

func tap(view: SubViewport, button: Button) -> void:
	check(button != null and button.is_visible_in_tree() and not button.disabled, "Visible enabled control")
	if button == null or button.disabled: return
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(2)
	check(bounds.encloses(button.get_global_rect()), str(button.name) + " fits: " + str(view.size))
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		view.push_input(event,true)
	await settle()

func show_page(view: SubViewport, game: Node, id: String, next_id: String) -> Button:
	for _i in range(15):
		var button := game.find_child(id,true,false) as Button
		if button != null and button.is_visible_in_tree():
			return button
		var next := game.find_child(next_id,true,false) as Button
		if next == null or next.disabled:
			break
		await tap(view,next)
	return null

func seeded(gold: int = 40) -> Dictionary:
	var data := Save.new_save()
	data.campaigns["love_beyond"] = {"opening_parts_completed":9,"economy":{"gold":gold},
		"interludes":{"homestead_asmodeus":{"gardening_sessions":1},"homestead_haniel":{"woodwork_sessions":2}},
		"household_food":{"food":4,"hunger":25}}
	return data

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	check(Projects.stage(Save.new_save()) == 0 and Projects.art(Save.new_save()) == Projects.BASE_ART, "Legacy saves keep original background")
	var low := seeded(2)
	check(Projects.contribute(low,0).is_empty() and int(low.campaigns.love_beyond.economy.gold) == 2,"Insufficient resources never spent")
	var early := seeded()
	early.campaigns.love_beyond.interludes.clear()
	check(Projects.contribute(early,0).is_empty(),"Existing woodwork lesson required")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(818,360)]:
		var data := seeded()
		if shape == Vector2i(1280,720):
			data.campaigns.love_beyond.interludes.clear()
		Save.write_save(data)
		var view := SubViewport.new()
		view.size = shape
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		await settle()
		game.selected_campaign = "love_beyond"
		if shape == Vector2i(1280,720):
			game._enter_homestead("haniel")
			await settle()
			for i in range(2):
				var work := await show_page(view,game,"Daily_action_woodwork","RoutineNextPage")
				await tap(view,work)
			check(Projects.status(game.save_data)["woodwork"] == 2,"Actual Haniel woodworking lessons count toward projects")
		game._enter_homestead("asmodeus")
		await settle()
		if shape == Vector2i(1280,720):
			var garden := await show_page(view,game,"Daily_action_garden","RoutineNextPage")
			await tap(view,garden)
			check(Projects.status(game.save_data)["garden"] == 1,"Actual Asmodeus gardening lesson counts toward project")
		check(game.current_curated_image == Projects.BASE_ART or game.current_curated_image == "part_09/06_cave_homestead.webp","Unimproved view is original")
		var manage := game.find_child("RoutineManageTab",true,false) as Button
		await tap(view,manage)
		var home := await show_page(view,game,"DailyHomeProjects","RoutineNextPage")
		await tap(view,home)
		var actions: int = game.interlude_engine.state.actions_left
		var cursor: int = game.event_index
		for level in range(3):
			var build := await show_page(view,game,"HomeProjectContribute","CampaignPageNext")
			await tap(view,build)
			check(Projects.stage(game.save_data) == level + 1,"Actual click completes next stage only")
			check(Projects.stage(Save.load_save()) == level + 1,"Stage persisted")
			check(game.current_curated_image == Projects.art(game.save_data),"Actual upgraded plate used")
			var gold: int = game.save_data.campaigns.love_beyond.economy.gold
			game._commit_home_project(level)
			await settle()
			check(int(game.save_data.campaigns.love_beyond.economy.gold) == gold,"Stale contribution cannot pay twice")
		check(game.save_data.campaigns.love_beyond.economy.gold == 10,"Exact shared gold remaining")
		check(Household.read(game.save_data) == {"food":6,"hunger":25},"Only two food once; hunger unchanged")
		check(game.interlude_engine.state.actions_left == actions and game.event_index == cursor,"No action, story cursor or gate change")
		game._replay_part = 9
		game._commit_home_project(2)
		check(game.save_data.campaigns.love_beyond.economy.gold == 10,"Replay is read-only")
		game._replay_part = 0
		game._enter_homestead("haniel")
		await settle()
		check(game.current_curated_image == Projects.art(game.save_data),"Both POVs share staged background")
		if shape == Vector2i(360,640):
			game.save_data = seeded(2)
			game._enter_homestead("asmodeus")
			await settle()
			game._show_home_projects()
			await settle()
			var blocked := game.find_child("HomeProjectContribute",true,false) as Button
			check(blocked != null and blocked.disabled,"Insufficient gold disables actual contribute control")
		view.queue_free()
		await settle()
	print("HOME PROJECTS failures: ", failures)
	quit(0 if failures == 0 else 1)
