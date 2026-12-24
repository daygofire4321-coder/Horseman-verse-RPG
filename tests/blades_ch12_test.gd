extends SceneTree
## Real controls and independent disk fixtures for the extended Blades story.
## Run with PALEVERSE_ISOLATED_TEST=1 and isolated XDG_DATA_HOME.
const Game := preload("res://scenes/prototype_story_v29.tscn")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const SHAPES := [Vector2i(360, 640), Vector2i(740, 360), Vector2i(818, 320), Vector2i(1280, 720)]
const SECTIONS := ["calysta_opening", "clover_dream", "clover_store", "chapter_04", "chapter_05", "chapter_06", "chapter_07", "chapter_08", "chapter_09", "chapter_10", "chapter_11", "chapter_12"]

var failures := 0
var view: SubViewport
var game: Node
var opener: Control
var seen_pages: Dictionary = {}
var seen_fights: Dictionary = {}
var love_bytes := ""
var love_backup := ""
var street_earned := 0
var pre_theft := 0
var checked_reveal := false
var tested_reload := false
var tested_retry := false
var tested_street := false
var layout_checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _settle() -> void:
	for i in range(4):
		await process_frame

func _button(id: String) -> Button:
	return game.find_child(id, true, false) as Button

func _fits(control: Control) -> bool:
	return is_instance_valid(control) and control.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(control.get_global_rect())

func _enabled(id: String) -> bool:
	var b := _button(id)
	return is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled

func _click(id: String, use_pointer := false) -> bool:
	var b := _button(id)
	_check(_enabled(id), "Expected button enabled: " + id)
	if not _enabled(id):
		return false
	_check(_fits(b), "%s outside %s" % [id, view.size])
	if use_pointer and _fits(b):
		var point := b.get_global_rect().get_center()
		for down in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.position = point
			ev.global_position = point
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			ev.pressed = down
			view.push_input(ev, true)
	else:
		b.pressed.emit()
	await _settle()
	return true

func _current() -> Dictionary:
	if not is_instance_valid(opener):
		return {}
	var pages: Array = opener.get("story_pages")
	var i := int(opener.get("page_index"))
	if i < 0 or i >= pages.size():
		return {}
	return pages[i]

func _asset(kind: String, key: String) -> Texture2D:
	if key.is_empty():
		return null
	for ext in [".webp", ".png"]:
		var path := "res://assets/blades/%s/%s%s" % [kind, key, ext]
		if ResourceLoader.exists(path, "Texture2D"):
			return load(path) as Texture2D
	return null

func _check_love() -> void:
	_check(FileAccess.get_file_as_string(LoveSave.SAVE_PATH) == love_bytes, "Love Beyond live bytes unchanged")
	_check(FileAccess.get_file_as_string(LoveSave.BACKUP_PATH) == love_backup, "Love Beyond backup bytes unchanged")

func _new_game(size: Vector2i) -> void:
	if is_instance_valid(view):
		view.free()
		await _settle()
	view = SubViewport.new()
	view.size = size
	root.add_child(view)
	game = Game.instantiate()
	view.add_child(game)
	await _settle()
	# Use the same controls a player uses from the title and campaign selector.
	if not await _click("TitleCampaigns"):
		return
	if not await _click("CampaignChoice_blades", true):
		return
	opener = game.find_child("BladesOpening", true, false) as Control
	_check(opener != null, "Blades controller exists after campaign selection")

func _menu() -> bool:
	if str(opener.get("mode")) == "menu":
		return true
	if not await _click("OpenPauseMenu"):
		return false
	if _enabled("PauseBladesMenu"):
		if not await _click("PauseBladesMenu"):
			return false
		return await _click("PauseConfirmExit")
	if not await _click("PauseSaveExit"):
		return false
	if not await _click("PauseConfirmExit"):
		return false
	if not await _click("TitleCampaigns"):
		return false
	if not await _click("CampaignChoice_blades"):
		return false
	opener = game.find_child("BladesOpening", true, false) as Control
	return opener != null

func _validate_page(page: Dictionary) -> void:
	var id := str(page.get("id", ""))
	_check(not str(page.get("text", "")).is_empty(), "Nonempty authored text: " + id)
	var expression_beats := {
		"ch04_accident": "calysta_grief", "ch04_sorry": "cali_phoenix_compassion",
		"ch05_changed": "clover_angry", "ch06_shadow_first_duel": "calysta_early_blade_heroic",
		"ch08_for_the_child": "clover_gentle", "ch09_streets": "clover_hood_claw_angry",
		"ch10_excalibur_contact": "cali_phoenix_neutral", "ch10_choice": "calysta_early_blade_protective",
		"ch10_no_choice": "clover_early_blade_frustrated", "ch11_siblings": "calysta_grief",
		"ch12_soda_tease": "annie_mischievous", "ch12_soda_belch": "vyrden_flustered", "ch12_warehouse_fight": "clover_hood_claw_exhausted",
	}
	if expression_beats.has(id):
		_check(page.get("portrait") == expression_beats[id], "Authored expression stays on its intended beat: " + id)
	if id in ["ch04_less_conspicuous", "ch06_warning", "ch09_look_closer"]:
		_check(not str(page.get("portrait", "")).begins_with("cali_phoenix_"), "Ring-form dialogue does not prematurely show a phoenix: " + id)
	var art := _asset("story", str(page.get("art", "")))
	_check(art != null, "Authored background exists: " + id)
	if page.has("art_fallback"):
		_check(_asset("story", str(page.get("art_fallback", ""))) != null, "Action fallback exists: " + id)
	if page.has("portrait"):
		var portrait_tex := _asset("portraits", str(page.get("portrait", "")))
		var bust := opener.find_child("BladesPortrait", true, false) as TextureRect
		_check(portrait_tex != null, "Portrait exists: " + id)
		_check(bust != null and bust.size.x > 0 and bust.size.y > 0 and _fits(bust) and bust.texture != null and bust.texture.resource_path == portrait_tex.resource_path, "Explicit portrait is actually visible at %s: %s" % [view.size, id])
	var counter := opener.find_child("BladesStorySavings", true, false) as Label
	if page.get("lead") == "clover":
		_check(_fits(counter), "Clover's savings counter fits: " + id)
		var pause := _button("OpenPauseMenu")
		if is_instance_valid(counter) and is_instance_valid(pause):
			_check(not counter.get_global_rect().intersects(pause.get_global_rect()), "Savings is clear of Pause: " + id)
		if not opener.get("replaying"):
			_check(counter != null and counter.text == "Saved: $%d" % int(BladesSave.read().get("street_savings", 0)), "Counter matches actual saved money: " + id)
	else:
		_check(counter == null, "Other leads do not have Clover's savings counter")
	var label := opener.find_child("BladesStoryText", true, false) as Label
	_check(_fits(label) and label.get_visible_line_count() > 0, "Readable in viewport %s: %s" % [view.size, id])
	var back := opener.find_child("BladesBackdrop", true, false) as TextureRect
	var frame := opener.find_child("BladesActionFrame", true, false) as TextureRect
	var displayed: Texture2D = frame.texture if is_instance_valid(frame) else (back.texture if is_instance_valid(back) else null)
	_check(art != null and displayed != null and displayed.resource_path == art.resource_path, "Authored illustration actually displays: " + id)
	if is_instance_valid(frame):
		_check(_fits(frame) and frame.size.x > 0 and frame.size.y > 0 and frame.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "Uncropped action art fits at %s: %s" % [view.size, id])
	_check(opener.find_children("*", "ScrollContainer", true, false).is_empty(), "No scroll containers in Blades story: " + id)
	for b in opener.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			_check(_fits(b), "%s outside %s on %s" % [b.name, view.size, id])
	layout_checks += 1

func _advance_text() -> bool:
	# Actual pager controls, not a forced page index. Read every screen segment.
	for i in range(50):
		if not _enabled("BladesTextNext"):
			break
		if not await _click("BladesTextNext"):
			return false
	if not _enabled("BladesAdvance"):
		_check(false, "Advance remains disabled after all visible text was read")
		return false
	return await _click("BladesAdvance")

func _check_battle_layout() -> void:
	var stage := opener.find_child("BladesStoryBattleStage", true, false) as Control
	_check(_fits(stage), "Story battle art fits %s" % str(view.size))
	if stage != null:
		_check(stage.get("enemy_texture") != null, "Story encounter uses actual authored enemy art")
		_check(stage.get("scenery") != null, "Story encounter uses actual location background")
	for b in opener.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			_check(_fits(b), "Battle button %s outside %s" % [b.name, view.size])
	_check(opener.find_children("*", "ScrollContainer", true, false).is_empty(), "Battle requires no scrolling")

func _win_or_scripted() -> bool:
	# Play through regular controls rather than mutating HP or forcing an outcome.
	for round_no in range(80):
		var battle = opener.get("story_battle")
		if battle == null:
			_check(false, "Story battle engine missing")
			return false
		if battle.finished():
			return true
		var action := "BladesStoryActivate" if _enabled("BladesStoryActivate") else "BladesStoryStrike"
		if not await _click(action, round_no == 0):
			return false
	_check(false, "Battle never completed")
	return false

func _battle(page: Dictionary, replay := false) -> bool:
	var spec: Dictionary = page.get("battle", {})
	var id := str(page.get("id", ""))
	var outcome := str(spec.get("outcome", "win"))
	var saved_before := FileAccess.get_file_as_string(BladesSave.PATH)
	_check(str(opener.get("mode")) == "story_battle", "Story action opens a battle for " + id)
	if str(opener.get("mode")) != "story_battle":
		return false
	var battle = opener.get("story_battle")
	if battle == null:
		_check(false, "Battle state not created for " + id)
		return false
	_check(battle.turn == 0 and battle.hp > 0 and battle.target_hp > 0, "Battle opens at a real fresh state")
	_check(str(battle.fighter) == str(spec.get("fighter")), "Correct fighter: " + id)
	_check(str(battle.enemy) == str(spec.get("enemy")), "Correct enemy: " + id)
	_check_battle_layout()
	var stage := opener.find_child("BladesStoryBattleStage", true, false) as Control
	if stage != null and stage.get("enemy_texture") != null:
		_check(stage.get("enemy_texture").resource_path.ends_with(str(spec.get("enemy_sprite", "")) + ".png"), "Correct authored opponent sprite: " + id)
	if bool(spec.get("initial_blade", false)) and str(spec.get("outcome", "")) != "scripted_loss":
		_check(int(battle.active_turns) > 0, "Canon manifestation starts in Blade mode: " + id)
		if stage != null:
			_check(str(stage.call("pose_texture", -1, 1.0).resource_path).ends_with(str(spec.get("fighter")) + "_blade.png"), "Visible canonical weapon at battle start: " + id)
	if outcome == "scripted_loss" and id == "ch12_warehouse_fight":
		_check(not battle.allow_blade and not _enabled("BladesStoryActivate"), "Warehouse blackout uses canonical swordless claw form")
		if stage != null:
			_check(str(stage.call("pose_texture", -1, 1.0).resource_path).ends_with("ch12_clover_claw.png") and str(stage.call("pose_texture", 1, 0.5).resource_path).ends_with("ch12_clover_claw_action_atlas.png"), "Clawed Clover art displays during the warehouse struggle")
			_check(stage.get("enemy_variants").size() == 2, "The warehouse group displays three opponents")
	if not replay:
		_check(BladesSave.read().get("checkpoint") == id, "Fight begins from saved battle checkpoint " + id)
		var shape_before := view.size
		for shape in SHAPES:
			view.size = shape
			await _settle()
			_check_battle_layout()
		view.size = shape_before
		await _settle()
		# Retry after deliberately losing a regular encounter; loss never advances canon.
		if outcome == "win" and not tested_retry:
			for i in range(80):
				if battle.finished():
					break
				if not await _click("BladesStoryGuard"):
					return false
			_check(battle.finished() and not battle.success(), "Guard-only ordinary defeat is retryable")
			_check(_enabled("BladesStoryBattleRetry") and not _enabled("BladesStoryBattleContinue"), "Ordinary defeat does not advance the novel")
			_check(FileAccess.get_file_as_string(BladesSave.PATH) == saved_before, "Ordinary KO never writes progression")
			if not await _click("BladesStoryBattleRetry", true):
				return false
			battle = opener.get("story_battle")
			_check(battle.turn == 0 and battle.hp > 0 and battle.target_hp > 0, "Retry resets battle")
			tested_retry = true
		# Exit a different encounter after a real action; reopen the whole scene and resume.
		elif outcome == "win" and not tested_reload:
			if not await _click("BladesStoryStrike"):
				return false
			_check(FileAccess.get_file_as_string(BladesSave.PATH) == saved_before, "Midfight no advance save")
			await _new_game(view.size)
			if not _enabled("BladesContinue") or not await _click("BladesContinue", true):
				return false
			_check(str(_current().get("id")) == id, "Full scene recreation restores battle checkpoint")
			if not await _advance_text():
				return false
			battle = opener.get("story_battle")
			_check(battle != null and battle.turn == 0, "Checkpoint reopens fight at turn zero")
			tested_reload = true
	if not await _win_or_scripted():
		return false
	battle = opener.get("story_battle")
	if outcome == "win":
		_check(battle.success() and battle.target_hp == 0, "Canon combat is winnable: " + id)
	elif outcome == "scripted_loss":
		_check(battle.target_hp > 0, "Scripted loss isn't represented as a fake victory")
		_check(battle.turn <= int(spec.get("turns", 3)), "Canonical loss converges in bounded turns")
	else:
		_check(battle.finished(), "Survival encounter resolves")
	_check(_enabled("BladesStoryBattleContinue"), "Canon-compatible outcome offers continuation")
	if not await _click("BladesStoryBattleContinue", true):
		return false
	_check(str(opener.get("mode")) in ["story", "chapters", "menu"], "Battle continues narrative")
	if not replay:
		seen_fights[id] = outcome
	else:
		_check(FileAccess.get_file_as_string(BladesSave.PATH) == saved_before, "Replay encounter writes no story bytes")
	return true

func _street_routine() -> bool:
	var checkpoint := str(BladesSave.read().get("checkpoint", ""))
	if not await _menu():
		return false
	if not await _click("BladesRoutines"):
		return false
	var routine_shape := view.size
	for shape in SHAPES:
		view.size = shape
		await _settle()
		for control in opener.find_children("*", "Button", true, false):
			if control.is_visible_in_tree():
				_check(_fits(control), "Routine button %s outside %s" % [control.name, shape])
	view.size = routine_shape
	await _settle()
	_check(_enabled("BladesCleanStreets"), "Clover's crime-fighting routine unlocks only after chapter five")
	if not _enabled("BladesCleanStreets"):
		return false
	var before := int(BladesSave.read().get("street_savings", 0))
	if not await _click("BladesCleanStreets", true):
		return false
	for i in range(12):
		if not _enabled("BladesAdventureNext"):
			break
		if not await _click("BladesAdventureNext"):
			return false
	if not await _click("BladesAdventureFight"):
		return false
	var battle = opener.get("story_battle")
	if battle != null:
		if not await _win_or_scripted():
			return false
		if not await _click("BladesStoryBattleContinue", true):
			return false
		for i in range(12):
			if not _enabled("BladesAdventureNext"):
				break
			if not await _click("BladesAdventureNext"):
				return false
		if not await _click("BladesAdventureCollect"):
			return false
	var after := int(BladesSave.read().get("street_savings", 0))
	_check(after > before, "Successful street outing awards savings")
	street_earned = after
	_check(not _enabled("BladesCleanStreets"), "One street outing per day awards at most once")
	_check(bool(BladesSave.read().get("street_today", false)), "Street reward commits the daily gate")
	_check(str(BladesSave.read().get("checkpoint")) == checkpoint, "Optional routine preserves story checkpoint")
	if str(opener.get("mode")) == "routines":
		if not await _click("BladesRoutineBack"):
			return false
	elif str(opener.get("mode")) != "menu":
		if not await _menu():
			return false
	if not await _click("BladesContinue"):
		return false
	_check(str(_current().get("id")) == checkpoint, "Routine returns to exact story checkpoint")
	tested_street = true
	return true

func _story_path(replay := false) -> bool:
	var last_section := ""
	for i in range(600):
		var mode := str(opener.get("mode"))
		if mode != "story":
			_check(mode in ["menu", "chapters"], "Reached story boundary, not unexpected screen: " + mode)
			return mode in ["menu", "chapters"]
		var current := _current()
		if current.is_empty():
			_check(false, "Invalid story page")
			return false
		var section := str(current.get("section"))
		var id := str(current.get("id"))
		if section != last_section:
			last_section = section
			var section_index := SECTIONS.find(section)
			view.size = SHAPES[maxi(0, section_index) % SHAPES.size()]
			await _settle()
			if not replay:
				print("BLADES CH12 visiting ", section)
				if section == "chapter_06" and not tested_street:
					if not await _street_routine():
						return false
					current = _current()
					id = str(current.get("id"))
		_validate_page(current)
		if not replay:
			seen_pages[id] = section
			if id == "ch05_custody":
				_check(int(BladesSave.read().get("street_savings", 0)) == 105, "Chapter five's documented savings deposit occurs once")
			if id == "ch12_hidden_money":
				pre_theft = int(BladesSave.read().get("street_savings", 0))
				_check(pre_theft == street_earned + 35, "Dealer's story earnings increase savings before the reveal")
				_check(not bool(BladesSave.read().get("flags", {}).get("ch12_savings_stolen", false)), "No premature theft")
			if id == "ch12_savings_stolen":
				_check(pre_theft > 0 and int(BladesSave.read().get("street_savings", -1)) == 0 and int(BladesSave.read().get("street_savings_lost", -1)) == pre_theft, "Exact reveal zeros all savings")
				for shape in SHAPES:
					view.size = shape
					await _settle()
					_validate_page(current)
				# Cold reload the actual reveal checkpoint, without a second debit.
				await _new_game(view.size)
				if not await _click("BladesContinue"):
					return false
				_check(_current().get("id") == id, "Reload stays exactly at the theft")
				_validate_page(_current())
				_check(int(BladesSave.read().get("street_savings_lost", -1)) == pre_theft, "Reload preserves exact amount lost")
				checked_reveal = true
		elif id in ["ch12_hidden_money", "ch12_savings_stolen"]:
			var counter := opener.find_child("BladesStorySavings", true, false) as Label
			_check(counter != null and counter.text == "Saved: $%d" % (pre_theft if id == "ch12_hidden_money" else 0), "Replay shows the theft at the correct moment")
		if not await _advance_text():
			return false
		if current.has("battle"):
			if not await _battle(current, replay):
				return false
		if not replay:
			_check_love()
	_check(false, "Story did not end within page limit")
	return false

func _select_replay(section: String) -> bool:
	for i in range(25):
		if _enabled("BladesReplay_" + section):
			return await _click("BladesReplay_" + section, true)
		if _enabled("BladesChaptersNext"):
			if not await _click("BladesChaptersNext"):
				return false
		else:
			break
	for i in range(25):
		if _enabled("BladesReplay_" + section):
			return await _click("BladesReplay_" + section, true)
		if _enabled("BladesChaptersPrev"):
			if not await _click("BladesChaptersPrev"):
				return false
		else:
			break
	_check(false, "Cleared section not selectable: " + section)
	return false

func _all_replay_buttons() -> void:
	for shape in SHAPES:
		view.size = shape
		await _settle()
		for i in range(25):
			if not _enabled("BladesChaptersPrev"):
				break
			if not await _click("BladesChaptersPrev"):
				return
		var seen: Dictionary = {}
		for i in range(25):
			for child in opener.find_children("BladesReplay_*", "Button", true, false):
				if child.is_visible_in_tree():
					_check(_fits(child), "Chapter Select entry fits %s: %s" % [shape, child.name])
					seen[str(child.name).trim_prefix("BladesReplay_")] = true
			for child in opener.find_children("*", "Button", true, false):
				if child.is_visible_in_tree():
					_check(_fits(child), "Chapter Select control fits %s: %s" % [shape, child.name])
			if not _enabled("BladesChaptersNext"):
				break
			if not await _click("BladesChaptersNext", true):
				return
		_check(seen.size() == 12 and SECTIONS.all(func(k): return seen.has(k)), "All twelve sections selectable at " + str(shape))

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var love := LoveSave.new_save()
	love["campaigns"]["love_beyond"] = {"opening_parts_completed": 6, "economy": {"gold": 37}}
	_check(LoveSave.write_save(love), "Seed separate Love Beyond save")
	love["campaigns"]["love_beyond"]["economy"]["gold"] = 42
	_check(LoveSave.write_save(love), "Seed Love Beyond backup")
	love_bytes = FileAccess.get_file_as_string(LoveSave.SAVE_PATH)
	love_backup = FileAccess.get_file_as_string(LoveSave.BACKUP_PATH)
	var legacy := {"version": 1, "checkpoint": "opening_complete", "flags": {}, "day": 1, "deeds": 0, "deed_today": false}
	# Write the exact old schema, without any new fields; migration must be compatible.
	_check(BladesSave.write(legacy), "Legacy opening_complete save remains accepted")
	await _new_game(Vector2i(360, 640))
	if opener == null:
		quit(1)
		return
	_check(_enabled("BladesContinue") and not _enabled("BladesBegin"), "Legacy completion offers continuation")
	_check(opener.call("_cleared_sections").size() == 3, "Legacy completion unlocks only the original three")
	if not await _click("BladesContinue", true):
		quit(1)
		return
	_check(str(_current().get("section")) == "chapter_04", "Legacy continuation begins exactly Chapter Four")
	var normal_path := await _story_path(false)
	_check(normal_path and BladesSave.read().get("checkpoint") == "chapter12_complete", "New campaign reaches chapter12_complete")
	_check(seen_fights.size() == 3, "Exactly three authored encounters played")
	_check(tested_retry and tested_reload, "Ordinary defeat/retry and cold checkpoint reload covered")
	_check(tested_street and street_earned > 0, "Optional street savings actually earned")
	_check(int(BladesSave.read().get("street_savings", -1)) == 0, "Chapter twelve theft resets accrued savings")
	_check(checked_reveal and int(BladesSave.read().get("street_savings_lost", -1)) == pre_theft, "Theft preserves the exact amount lost for story state")
	_check(int(BladesSave.read().get("adventures", {}).get("clover", -1)) == 1, "Canon money never grants adventure XP")
	_check(bool(BladesSave.read().get("flags", {}).get("ch12_savings_stolen", false)), "Theft recorded only once")
	for section in SECTIONS.slice(3):
		_check(seen_pages.values().has(section), "Visited entire new section: " + section)
	_check_love()
	# Preserve the exact completed bytes including backup for replay isolation.
	var done := FileAccess.get_file_as_string(BladesSave.PATH)
	var done_bak := FileAccess.get_file_as_string(BladesSave.PATH + ".bak")
	if normal_path:
		await _new_game(Vector2i(1280, 720))
		_check(opener.call("_cleared_sections").size() == 12, "All twelve sections cleared after reload")
		if await _click("BladesRoutines"):
			_check(not _enabled("BladesCleanStreets"), "Post-theft outings suspended")
			await _click("BladesRoutineBack")
		if await _click("BladesChapterSelect"):
			await _all_replay_buttons()
			for section in ["chapter_06", "chapter_12"]:
				if not await _select_replay(section):
					break
				_check(opener.get("replaying") and str(_current().get("section")) == section, "Replay begins correct authored chapter")
				_check(await _story_path(true), "Replay finishes cleanly: " + section)
				_check(str(opener.get("mode")) == "chapters" and not opener.get("replaying"), "Replay returns to chapter selector")
				_check(FileAccess.get_file_as_string(BladesSave.PATH) == done and FileAccess.get_file_as_string(BladesSave.PATH + ".bak") == done_bak, "Replay preserves primary and backup bytes")
				_check_love()
	if is_instance_valid(view):
		view.free()
	print("BLADES CH12 %s: %d story pages, %d authored battles, %d layout checks, retry, cold reload, street rewards/theft, 12 paged replays, two battle replays, separate save bytes." % ["PASS" if failures == 0 else "FAIL", seen_pages.size(), seen_fights.size(), layout_checks])
	quit(0 if failures == 0 else 1)
