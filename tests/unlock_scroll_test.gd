extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
var failures := 0
var presses := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _settle() -> void:
	for i in 6:
		await process_frame


func _expect_scroll(game: Node, title: String, content: String) -> void:
	var scroll = game._unlock_scroll
	_check(scroll.card.is_visible_in_tree() and scroll.caption.text == title and scroll.unlocked_name.text == content,
		"Expected %s: %s" % [title, content])
	var bounds := Rect2(Vector2.ZERO, game.get_viewport().get_visible_rect().size).grow(1)
	_check(bounds.encloses(scroll.card.get_global_rect()), "Unlock scroll fits %s" % bounds)
	_check(scroll.caption.size.x > 80 and scroll.unlocked_name.size.y > 13, "Unlock lettering remains readable.")
	_check(scroll.card.mouse_filter == Control.MOUSE_FILTER_IGNORE and scroll.paper.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Notification can't interrupt input.")


func _expect_theme(game:Node,blades:bool)->void:
	var scroll=game._unlock_scroll
	var expected:="blades_unlock_scroll.webp" if blades else "unlock_scroll.webp"
	_check(scroll.paper.texture!=null and scroll.paper.texture.resource_path.get_file()==expected,"Correct campaign banner "+expected)
	_check((scroll.current.get("theme","love_beyond")=="blades")==blades,"Theme retained on individual queued event")
	_check(not scroll.fallback.visible,"Generated artwork loaded")

func _finish(game: Node) -> void:
	game._unlock_scroll._finish_current()


func _no_scroll(game: Node, note: String) -> void:
	_check(game._unlock_scroll.current.is_empty() and game._unlock_scroll.pending.is_empty() and not game._unlock_scroll.card.visible, note)


func _click_through(view: SubViewport, game: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 124
	view.add_child(layer)
	var probe := Button.new()
	probe.position = game._unlock_scroll.lettering.get_global_rect().position
	probe.size = game._unlock_scroll.lettering.size
	probe.pressed.connect(func(): presses += 1)
	layer.add_child(probe)
	await _settle()
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		input.position = probe.get_global_rect().get_center()
		input.global_position = input.position
		view.push_input(input, true)
	await _settle()
	_check(presses == 1, "A real click reaches the active control underneath the parchment.")
	layer.queue_free()


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion", true)
	var origin := Save.new_save()
	origin.campaigns["love_beyond"] = {"opening_parts_completed": 5}
	_check(Save.write_save(origin), "Write isolated prior saves.")
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var game = Game.instantiate()
	view.add_child(game)
	await _settle()
	_no_scroll(game, "Startup doesn't announce existing characters.")
	game._record_part(6)
	await _settle()
	_expect_scroll(game, "Character unlocked", "Alric")
	_expect_theme(game,false)
	_check(game._unlock_scroll.card.modulate.a == 1.0, "Reduced Motion skips the entrance fade.")
	await _click_through(view, game)
	await create_timer(2.75).timeout
	_no_scroll(game, "Scroll dismisses itself.")
	view.size = Vector2i(360, 640)
	await _settle()
	game._record_part(9)
	await _settle()
	_expect_scroll(game, "Character unlocked", "Joren")
	_finish(game)
	game._record_part(9)
	_no_scroll(game, "Retaking a story checkpoint doesn't repeat a banner.")
	game._record_part(15)
	_no_scroll(game, "Azazel and Azrael don't appear before their unlocks.")
	game._load_story_if_needed()
	var legacy_key: String
	for beat: Dictionary in game.story_events:
		var flag: String = beat.get("arc_flag", "")
		if flag not in ["azazel_roster_unlocked", "azrael_roster_unlocked"]:
			continue
		game._arc_save_event(beat, true)
		_expect_scroll(game, "Character unlocked", "Azazel" if flag.begins_with("azazel") else "Azrael")
		_finish(game)
		legacy_key = beat["arc_key"]
	game._record_part(16)
	_no_scroll(game, "Part 16 fallback milestone can't announce the two angels again.")
	view.size = Vector2i(740, 360)
	await _settle()
	game._record_part(17)
	_expect_scroll(game, "Full Power form unlocked", "Asmodeus · Full Power")
	_check(game._unlock_scroll.pending.size() == 1, "Simultaneous notifications are queued instead of overwritten.")
	_finish(game)
	_expect_scroll(game, "Full Power form unlocked", "Haniel · Full Power")
	_finish(game)

	var secret: Dictionary
	for row: Dictionary in game._secret_rows():
		if row.id == "uriel_michael":
			secret = row
			break
	_check(not secret.is_empty(), "Known secret definition loaded.")
	game.selected_campaign = "love_beyond"
	game._start_love_replay(7)
	_no_scroll(game, "Entering chapter replay reveals no secret.")
	game._secret_start(secret, false)
	_expect_scroll(game, "Secret subchapter unlocked", "Uriel vs. Michael")
	_finish(game)
	_check(game._secret_write(secret, true), "New Uriel win may commit through Chapter Select.")
	_expect_scroll(game, "Character unlocked", "Uriel")
	_finish(game)
	_check(game._secret_write(secret, true), "Existing win is an idempotent no-op.")
	_no_scroll(game, "Winning the same secret again shows no extra scroll.")
	game._secret_leave()
	game._leave_love_replay()
	_no_scroll(game, "Leaving a replay doesn't reannounce records.")
	_check(Save.load_save().campaigns.love_beyond.arc1_story_flags.secret_uriel, "The actual unlock persists to disk.")

	game._open_campaign("blades")
	var blades = game._blades_opening
	_check(blades._save_checkpoint(blades._section_start("chapter_04"), true), "Original Blades opening completion commits.")
	_expect_scroll(game, "Practice fighter unlocked", "Calysta & Excalibur")
	_expect_theme(game,true)
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await _settle()
		_expect_scroll(game,"Practice fighter unlocked","Calysta & Excalibur")
		_expect_theme(game,true)
	_finish(game)
	_expect_scroll(game, "Practice fighter unlocked", "Clover & Gram")
	_expect_theme(game,true)
	_finish(game)
	# The original two have already been announced at opening completion.
	# Check each new incarnation at the exact authored reveal checkpoint.
	var jacket_index := -1
	var dragon_index := -1
	for i in blades.story_pages.size():
		var key:String=blades.story_pages[i].id
		if key=="ch13_annie_door":jacket_index=i
		if key=="ch14_gram_transforms":dragon_index=i
	_check(jacket_index>=0 and dragon_index>=0,"Found both late incarnation reveal checkpoints.")
	_check(blades._save_checkpoint(jacket_index),"Jacket reveal commits.")
	_expect_scroll(game,"Practice fighter unlocked","Calysta (Jacket) & Excalibur")
	_finish(game)
	_check(blades._save_checkpoint(jacket_index),"Existing jacket checkpoint commits safely.")
	_no_scroll(game,"Jacket reveal announced once.")
	_check(blades._save_checkpoint(dragon_index),"Half-dragon manifestation commits.")
	_expect_scroll(game,"Practice fighter unlocked","Clover (Half-Dragon) & Gram")
	_finish(game)
	_check(blades._save_checkpoint(dragon_index),"Existing manifestation commits safely.")
	_no_scroll(game,"Half-dragon reveal announced once.")
	_check(blades._save_checkpoint(blades._section_start("chapter_18"), false, false, false, true), "Existing Chapter 17 completion remains valid.")
	_no_scroll(game, "Earlier Blades completion is announced once.")
	_check(blades._save_checkpoint(blades._section_start("chapter_19"), false, false, false, false, true), "Chapter 18 completion commits.")
	_expect_scroll(game,"Practice fighter unlocked","Vyrden • White Butterflies")
	_finish(game)
	_expect_scroll(game,"Activity unlocked","Explore Tremors & Trio Bonds")
	_finish(game)
	_expect_scroll(game,"Companion unlocked","Champ")
	_expect_theme(game,true)
	_finish(game)
	_expect_scroll(game,"Bond Ultimate unlocked","Six Paws, One Shadow")
	_expect_theme(game,true)
	_finish(game)
	_check(blades._save_checkpoint(blades._section_start("chapter_19"), false, false, false, false, true), "Repeating Chapter 18 checkpoint is safe.")
	_no_scroll(game,"Trio unlocks announce once.")
	# Deliberately mix two queued campaigns and switch the currently selected
	# campaign while they display. Each keeps the art encoded in its own entry.
	var mixed:Array[Dictionary]=[{"kind":"Test","name":"Cali & Fafnir","theme":"blades"},{"kind":"Test","name":"Azrael & Azazel","theme":"love_beyond"}]
	game._unlock_scroll.announce(mixed)
	_expect_theme(game,true)
	game.selected_campaign="love_beyond"
	_finish(game)
	_expect_theme(game,false)
	_finish(game)
	_no_scroll(game,"Mixed queue clears.")

	game.free()
	game = Game.instantiate()
	view.add_child(game)
	await _settle()
	_no_scroll(game, "Reload doesn't repeat either campaign's earned unlocks.")
	game.free()
	var migrated := Save.new_save()
	migrated.campaigns["love_beyond"] = {"opening_parts_completed":15, "arc1_continuation_checkpoint":legacy_key}
	_check(Save.write_save(migrated), "Write old Part 16 bookmark without modern flags.")
	game = Game.instantiate()
	view.add_child(game)
	await _settle()
	game._party_load()
	_check(game._write_campaign_save(game.save_data), "Persist recovered legacy roster normally.")
	_no_scroll(game, "Silent save migration doesn't masquerade as a new recruit.")
	view.queue_free()
	await _settle()
	print("UNLOCK SCROLL failures: ", failures)
	quit(int(failures > 0))
