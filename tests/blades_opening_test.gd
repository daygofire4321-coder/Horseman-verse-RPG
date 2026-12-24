extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const EXPECTED_PLATES := {
	"early_morning": "calysta_bedroom", "goodbye_mom": "calysta_home", "the_bouncing_ball": "alley",
	"wake_in_glass": "glass_grounds", "search_the_hall": "glass_hall", "the_narrow_bridge": "sword_chamber",
	"reach_for_him": "rescue_reach", "back_mid_jump": "rescue_boost", "safe_in_the_bin": "rescue_bin",
	"eww": "rescue_bin", "tree_at_the_edge": "glass_tree", "pulling_gram": "gram_brace",
	"only_strength": "gram_brace", "fall_from_the_tree": "gram_fall", "before_the_bakery": "clover_bedroom",
	"two_jobs": "grocery_lockers", "trouble_at_the_door": "grocery_register",
	"find_the_pendant": "store_pendant", "fire_breaks_free": "store_black_flame",
	"smoke_and_silence": "store_aftermath", "owner_offers_help": "store_aftermath",
	"physician_handoff": "store_aftermath"
}
const EXPECTED_PORTRAITS := {
	"eww":"alley_boy", "mother_thanks":"alley_boys_mother", "the_girl":"store_owners_daughter",
	"owner_offers_help":"store_owner", "physician_handoff":"store_owner",
	"second_chances":"calysta_compassion", "goodbye_mom":"calysta_excited", "wake_in_glass":"calysta_grief",
	"not_yet":"calysta_curious", "the_choice_below":"calysta_resolve", "take_excalibur":"calysta_resolve",
	"on_to_school":"calysta_excited", "relics_on_the_ground":"clover_dry", "a_different_life":"clover_grief",
	"nothing_to_lose":"clover_wary", "before_the_bakery":"clover_facepalm", "for_annie_and_stephen":"clover_gentle"
}
var failures := 0
var plate_checks := 0
var portrait_checks := 0
var portrait_action_checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _settle() -> void:
	for i in 5:
		await process_frame

func _button(game: Node, id: String) -> Button:
	return game.find_child(id, true, false) as Button

func _on_screen(button: Control, view: SubViewport) -> bool:
	return button != null and button.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(button.get_global_rect())

func _press(game: Node, id: String) -> bool:
	var button := _button(game, id)
	_check(button != null and button.is_visible_in_tree() and not button.disabled, id + " is available")
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return false
	button.pressed.emit()
	return true

func _finish_good_deed(game: Node) -> void:
	for i in 18:
		if _button(game, "BladesAdventureNext") != null:
			_press(game, "BladesAdventureNext")
		elif _button(game, "BladesAdventureChoice0") != null:
			_press(game, "BladesAdventureChoice0")
		elif _button(game, "BladesAdventureCollect") != null:
			_press(game, "BladesAdventureCollect")
			await _settle()
			return
		else:
			_check(false, "Expected a dialogue good-deed action")
			return
		await _settle()


func _pause_back_to_blades(game: Node) -> void:
	_press(game, "OpenPauseMenu")
	_press(game, "PauseBladesMenu")
	_press(game, "PauseConfirmExit")


func _pause_exit_blades(game: Node) -> void:
	_press(game, "OpenPauseMenu")
	_press(game, "PauseSaveExit")
	_press(game, "PauseConfirmExit")
	_press(game, "TitleCampaigns")


func _pointer(view: SubViewport, button: Button) -> void:
	var pos := button.get_global_rect().get_center()
	for pressed in [true, false]:
		var evt := InputEventMouseButton.new()
		evt.button_index = MOUSE_BUTTON_LEFT
		evt.pressed = pressed
		evt.position = pos
		evt.global_position = pos
		view.push_input(evt, true)
	await _settle()

func _asset_path(kind: String, id: String) -> String:
	for extension in [".webp", ".png"]:
		var path := "res://assets/blades/%s/%s%s" % [kind, id, extension]
		if ResourceLoader.exists(path, "Texture2D"):
			return path
	return ""

func _active_art(blades: Control) -> Texture2D:
	for id in ["BladesActionFrame", "BladesBackdrop"]:
		var region := blades.find_child(id, true, false) as TextureRect
		if region != null and region.texture != null:
			return region.texture
	return null

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var love := LoveSave.new_save()
	love["campaigns"]["love_beyond"] = {"opening_parts_completed":6, "economy":{"gold":37}}
	_check(LoveSave.write_save(love), "Love fixture saved")
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	await _settle()
	var baseline := FileAccess.get_file_as_string(LoveSave.SAVE_PATH)
	_press(game, "TitleCampaigns")
	await _settle()
	var choice := _button(game, "CampaignChoice_blades")
	_check(_on_screen(choice, view) and not choice.disabled, "Blades campaign reachable on phone")
	if not _on_screen(choice, view):
		quit(1)
		return
	await _pointer(view, choice)
	_check(not FileAccess.file_exists(BladesSave.PATH), "Opening campaign menu does not create a save")
	_check(_button(game, "BladesPractice") == null, "Practice sealed before story completion")
	var locked_blades: Node = game.find_child("BladesOpening", true, false)
	locked_blades.call("_begin_practice", "clover")
	_check(locked_blades.get("practice") == null, "A locked Blades practice callback cannot start a drill.")
	_check(_press(game, "BladesBegin"), "Begin creates the Blades checkpoint")
	await _settle()
	var blades: Control = game.find_child("BladesOpening", true, false)
	_check(blades != null and blades.get("story_pages").size() >= 50, "Authored opening data loaded")
	if blades == null:
		quit(1)
		return
	_check(_on_screen(_button(game, "BladesInspect0"), view), "Optional inspection is visible on phone")
	if _on_screen(_button(game, "BladesInspect0"), view):
		_press(game, "BladesInspect0")
		await _settle()
		_check(int(blades.get("page_index")) == 0 and str(blades.get("inspection")) != "", "Inspection does not advance story")
		_press(game, "BladesAdvance")
	var traversed := {}
	for i in range(80):
		await _settle()
		if blades.get("mode") != "story":
			break
		var current: Dictionary = blades.get("story_pages")[int(blades.get("page_index"))]
		traversed[current["id"]] = str(_button(game, "BladesAdvance").text)
		var id: String = current["id"]
		var dialogue := blades.find_child("BladesStoryText", true, false) as Label
		_check(_on_screen(dialogue, view) and dialogue.get_visible_line_count() > 0, "Blades dialogue is readable: " + id)
		if EXPECTED_PLATES.has(id):
			var art_id: String = EXPECTED_PLATES[id]
			var expected_plate := _asset_path("story", art_id)
			_check(current.get("art") == art_id, "Art key for %s stays on its intended page" % id)
			if expected_plate != "":
				var visible_plate := _active_art(blades)
				_check(visible_plate != null and visible_plate.resource_path == expected_plate,
					"Art actually displays at %s: %s" % [id, art_id])
				plate_checks += 1
				if current.get("art_has_lead", false):
					var saved_size := view.size
					if view.size != Vector2i(360, 640):
						view.size = Vector2i(360, 640)
						await _settle()
					var frame := blades.find_child("BladesActionFrame", true, false) as TextureRect
					var button := _button(game, "BladesAdvance")
					_check(frame != null and frame.texture.resource_path == expected_plate
						and frame.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						and frame.size.x > 0 and frame.size.y > 0
						and Rect2(Vector2.ZERO, Vector2(view.size)).encloses(frame.get_global_rect())
						and button.get_global_rect().position.y >= frame.get_global_rect().end.y,
						"The full action frame fits above the portrait-phone controls: %s" % id)
					if not EXPECTED_PORTRAITS.has(id):
						_check(blades.find_child("BladesPortrait", true, false) == null,
							"Do not duplicate an action-plate lead: %s" % id)
					portrait_action_checks += 1
					view.size = saved_size
					await _settle()
		if EXPECTED_PORTRAITS.has(id):
			var portrait_id: String = EXPECTED_PORTRAITS[id]
			_check(current.get("portrait") == portrait_id, "Portrait key stays on its intended page: %s" % id)
			var expected_portrait := _asset_path("portraits", portrait_id)
			if expected_portrait != "":
				var portrait_size := view.size
				for dimensions: Vector2i in [Vector2i(360, 640), Vector2i(740, 360)]:
					view.size = dimensions
					await _settle()
					var portrait := blades.find_child("BladesPortrait", true, false) as TextureRect
					_check(portrait != null and portrait.texture.resource_path == expected_portrait
						and portrait.size.y > 0 and _on_screen(_button(game, "BladesAdvance"), view),
						"Explicit side portrait displays without hiding action at %s: %s" % [dimensions, id])
					portrait_checks += 1
				view.size = portrait_size
				await _settle()
		if current["id"] == "the_bouncing_ball":
			view.size = Vector2i(740, 360)
			await _settle()
		if current["id"] == "reach_for_him":
			_pause_back_to_blades(game)
			await _settle()
			_press(game, "BladesContinue")
			await _settle()
			_check(blades.get("story_pages")[int(blades.get("page_index"))]["id"] == "the_bouncing_ball",
				"Continue resumes cleanly at last reached story checkpoint")
			_press(game, "BladesAdvance")
			await _settle()
		if current["id"] == "both_blades":
			for item in ["BladesInspect1", "BladesInspect0"]:
				_check(_on_screen(_button(game, item), view), "Both sword inspections fit in landscape")
				_press(game, item)
				await _settle()
				_check(blades.get("story_pages")[int(blades.get("page_index"))]["id"] == "both_blades", "Sword inspection cannot select a branch")
				_press(game, "BladesAdvance")
				await _settle()
		if current["id"] == "before_the_bakery":
			view.size = Vector2i(1280, 720)
			await _settle()
		var advance := _button(game, "BladesAdvance")
		var extra := 0
		while advance.disabled and extra < 12:
			_check(_on_screen(_button(game, "BladesTextNext"), view), "Story pagination fits without scrolling")
			if not _press(game, "BladesTextNext"):
				break
			await _settle()
			extra += 1
		_check(_on_screen(advance, view), "Action fits at %s: %s" % [view.size, current["id"]])
		_check(blades.find_child("BladesStoryText", true, false).get_parent() is VBoxContainer, "Dialogue not inside scroll")
		if not _press(game, "BladesAdvance"):
			break
	_check(traversed.get("reach_for_him") == "Reach for him"
		and traversed.get("take_excalibur") == "Take Excalibur"
		and traversed.get("only_strength") == "Pull Gram free"
		and traversed.get("stand_up") == "Stand up"
		and traversed.get("physician_handoff") == "Finish Chapter Three", "All canon transitions reached in sequence")
	var completed := BladesSave.read()
	_check(completed["checkpoint"] == "opening_complete" and completed["flags"].size() == 6,
		"Excalibur, rescue, Gram, pendant, injury, and scripted resolution recorded")
	_pause_exit_blades(game)
	await _settle()
	_check(not is_instance_valid(blades), "Campaign exit removes overlay")
	_press(game, "CampaignChoice_blades")
	await _settle()
	_check(_button(game, "BladesPractice") != null and _button(game, "BladesBegin") == null, "Complete state is restored from disk")
	var completed_bytes := FileAccess.get_file_as_string(BladesSave.PATH)
	_press(game, "BladesChapterSelect")
	_press(game, "BladesReplay_calysta_opening")
	await _settle()
	_press(game, "BladesAdvance")
	_press(game, "OpenPauseMenu")
	_press(game, "PauseSaveExit")
	_press(game, "PauseConfirmExit")
	await _settle()
	_check(_button(game, "BladesChaptersBack") != null, "Pause exits replay to Chapter Select")
	_check(FileAccess.get_file_as_string(BladesSave.PATH) == completed_bytes, "Replaying never resets a completed save")
	_press(game, "BladesChaptersBack")
	_press(game, "BladesRoutines")
	await _settle()
	_check(_button(game, "BladesCleanStreets").disabled, "Clover’s street outings never open early")
	_check(game.find_child("HungerBar", true, false) == null, "Routine has no hunger meter")
	view.size = Vector2i(740, 360)
	await _settle()
	_check(_on_screen(_button(game, "BladesRoutineBack"), view), "Routine fits short landscape")
	_press(game, "BladesGoodDeeds")
	await _settle()
	await _finish_good_deed(game)
	_check(BladesSave.read()["deeds"] == 1 and _button(game, "BladesGoodDeeds").disabled, "One good deed per day, saved atomically")
	_press(game, "BladesNextDay")
	await _settle()
	_check(BladesSave.read()["day"] == 2 and not _button(game, "BladesGoodDeeds").disabled, "Next day restores a deed")
	for i in range(2):
		_press(game, "BladesGoodDeeds")
		await _settle()
		await _finish_good_deed(game)
		if i == 0:
			_press(game, "BladesNextDay")
			await _settle()
	var goal := game.find_child("BladesCommunityGoal", true, false) as Label
	_check(BladesSave.read()["deeds"] == 3 and goal != null and "Community goal met" in goal.text, "Community milestone follows three actual deed days")
	_check(_on_screen(_button(game, "BladesRoutineBack"), view), "Community milestone fits short landscape")

	_press(game, "BladesRoutineBack")
	await _settle()
	_press(game, "BladesPractice")
	await _settle()
	_press(game, "BladesPracticeCalysta")
	await _settle()
	_check(_on_screen(_button(game, "BladesPracticeBack"), view), "Practice fits short landscape")
	var start_snapshot := FileAccess.get_file_as_string(BladesSave.PATH)
	var live = game.find_child("BladesOpening", true, false).get("practice")
	_check(_button(game, "BladesActivate").disabled and live.act("activate") == "" and live.turn == 0, "Early activation consumes nothing")
	for action in ["BladesStrike", "BladesGuard", "BladesGuard", "BladesStrike"]:
		_press(game, action)
		await _settle()
	_check(live.gauge == 100 and live.turn == 4 and not _button(game, "BladesActivate").disabled, "Guard and strike fill personal gauge")
	_press(game, "BladesActivate")
	await _settle()
	_check(live.gauge == 0 and live.turn == 5 and live.active_turns == 2 and live.hp == 77, "Excalibur wards immediately; two Heroic Resolve guards each reduce damage by one")
	_press(game, "BladesPracticeBack")
	await _settle()
	_press(game, "BladesPracticeClover")
	await _settle()
	live = game.find_child("BladesOpening", true, false).get("practice")
	_check(live.gauge == 0 and live.partner == "Gram", "Clover starts with a different empty gauge")
	for i in 4:
		_press(game, "BladesStrike")
		await _settle()
	_press(game, "BladesActivate")
	await _settle()
	var old_hp: int = live.target_hp
	_press(game, "BladesStrike")
	_check(live.target_hp == old_hp - 29 and live.active_turns == 1, "Gram’s empowered strike differs from Excalibur’s ward")
	_check(FileAccess.get_file_as_string(BladesSave.PATH) == start_snapshot, "Practice writes no campaign state")
	_check(FileAccess.get_file_as_string(LoveSave.SAVE_PATH) == baseline, "Love Beyond save bytes unchanged")
	_press(game, "BladesPracticeBack")
	await _settle()
	_press(game, "BladesPracticePickerBack")
	await _settle()
	_pause_exit_blades(game)
	await _settle()
	_press(game, "CampaignChoice_love_beyond")
	await _settle()
	_check(_button(game, "LoveBegin") != null and str(game.get("selected_campaign")) == "love_beyond",
		"Love Beyond can reopen from the same menu after playing Blades")

	var newer := FileAccess.open(BladesSave.PATH, FileAccess.WRITE)
	var protected_text := '{"version":999,"checkpoint":"unknown"}'
	newer.store_string(protected_text)
	newer.close()
	_check(BladesSave.is_blocked() and not BladesSave.write(completed)
		and FileAccess.get_file_as_string(BladesSave.PATH) == protected_text, "Future Blades save remains untouched")
	view.free()
	if failures == 0:
		print("BLADES OPENING PASS: campaign entry, authored route, checkpoints, phone bounds, routines, weapon partners, and save isolation.")
		print("BLADES ART CHECKS: %d scene pages, %d side portraits across both layouts, %d uncropped portrait action frames." % [plate_checks, portrait_checks, portrait_action_checks])
	quit(int(failures > 0))
