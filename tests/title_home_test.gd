extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Store := preload("res://scripts/core/save_store.gd")
const Blades := preload("res://scripts/blades/blades_save.gd")
const Title := preload("res://scripts/core/title_home.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, why: String) -> void:
	if not ok:
		failed += 1
		push_error(why)


func _wait_layout() -> void:
	for i in 6:
		await process_frame


func _button(game: Node, id: String) -> Button:
	return game.find_child(id, true, false) as Button


func _tap(view: SubViewport, game: Node, id: String) -> void:
	var b := _button(game, id)
	_check(b != null and b.is_visible_in_tree() and not b.disabled, "%s is available at %s." % [id, view.size])
	if b == null or not b.is_visible_in_tree() or b.disabled:
		return
	var point := b.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		view.push_input(event, true)
	await _wait_layout()


func _open(view: SubViewport) -> Control:
	var game := Game.instantiate() as Control
	view.add_child(game)
	return game


func _layout_test(view: SubViewport, game: Node) -> void:
	var title := game.find_child("TitleHome", true, false) as Control
	_check(title != null and title.is_visible_in_tree(), "The release scene boots to the real title.")
	var brand := title.find_child("TitleBrand", true, false) as Label
	var nameplate := title.find_child("TitleGameName", true, false) as Label
	_check(brand != null and brand.text == "PALE HORSEMAN" and nameplate != null and nameplate.text == "BEYOND THE PAGE", "The exact new game branding is visible.")
	var art := title.find_child("TitleIllustration", true, false) as TextureRect
	var stack := title.find_child("TitleMenuActions", true, false) as Control
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.0)
	_check(art != null and art.texture.resource_path.ends_with("campaign_title.webp") and bounds.encloses(art.get_global_rect()),
		"The full original four-hero art stays inside the viewport.")
	_check(stack != null and bounds.encloses(stack.get_global_rect()), "The menu does not clip at %s (%s)." % [view.size, stack.get_global_rect()])
	if art != null and stack != null:
		if view.size.x < view.size.y * 1.22:
			_check(stack.get_global_rect().position.y >= art.get_global_rect().end.y, "Tall phones keep the menu below the art.")
		elif view.size.y >= 345:
			_check(stack.get_global_rect().position.x >= art.get_global_rect().position.x + art.size.x * 0.735,
				"Wide layouts leave the cast and foreground visible.")
		else:
			_check(stack.get_global_rect().position.x >= art.get_global_rect().end.x, "Short landscape menus stand beside the art.")
	for id in ["TitleContinue", "TitleCampaigns", "TitleCollection", "TitleSettings", "TitleCredits", "TitleOriginalStories"]:
		var b := _button(game, id)
		_check(b != null and b.is_visible_in_tree() and bounds.encloses(b.get_global_rect()),
			"%s fits at %s (without scrolling)." % [id, view.size])
	_check(title.find_children("*", "ScrollContainer", true, false).is_empty(), "The title screen never scrolls.")


func _check_credit_layout(view: SubViewport, game: Node, ids: Array) -> void:
	var title := game.find_child("TitleHome", true, false) as Control
	var bounds := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1.0)
	var stack := title.find_child("TitleMenuActions", true, false) as Control
	_check(bounds.encloses(stack.get_global_rect()), "Credits fit at %s (%s)." % [view.size, stack.get_global_rect()])
	for id in ids:
		var b := _button(game, id)
		_check(b != null and b.is_visible_in_tree() and bounds.encloses(b.get_global_rect()), "%s fits at %s." % [id, view.size])
	_check(title.find_children("*", "ScrollContainer", true, false).is_empty(), "The credits do not scroll.")


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	_check(ProjectSettings.get_setting("application/config/name") == "Pale Horseman: Beyond the Page", "Godot project has the new title.")
	_check(bool(ProjectSettings.get_setting("application/config/use_custom_user_dir")), "Project rename preserves the legacy data directory.")
	if OS.has_feature("linux") or OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("bsd"):
		_check(OS.get_user_data_dir().replace("\\", "/").to_lower().ends_with("/godot/app_userdata/paleverse"), "Save directory matches the pre-rename game.")
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var game := _open(view)
	for dimensions in [Vector2i(1280, 720), Vector2i(360, 640), Vector2i(740, 360), Vector2i(320, 420), Vector2i(650, 320)]:
		view.size = dimensions
		await _wait_layout()
		_layout_test(view, game)
		await _tap(view, game, "TitleCredits")
		_check_credit_layout(view, game, ["TitleCreditsStories", "TitleAudioCredits", "TitleBack"])
		await _tap(view, game, "TitleAudioCredits")
		_check_credit_layout(view, game, ["TitleAudioSource0", "TitleAudioSource1", "TitleAudioLicense", "TitleAudioBack"])
		var a := _button(game, "TitleAudioSource0")
		var b := _button(game, "TitleAudioSource1")
		_check(a.text.contains("elmasmalo1") and a.tooltip_text.ends_with("/350841/"), "Level-Up attribution and original source")
		_check(b.text.contains("CGEffex") and b.tooltip_text.ends_with("/94102/"), "Dragon attribution and original source")
		_check(_button(game, "TitleAudioLicense").tooltip_text == "https://creativecommons.org/licenses/by/4.0/", "License link")
		await _tap(view, game, "TitleAudioBack")
		await _tap(view, game, "TitleBack")
		await _tap(view, game, "TitleCollection")
		var roster := game.find_child("CrossTeamSelect", true, false)
		_check(roster != null, "Real roster opens.")
		if roster != null:
			for n in roster.find_children("*", "Button", true, false):
				_check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(n.get_global_rect()), "Roster fits %s at %s: %s" % [n.name, view.size, n.get_global_rect()])
			for n in roster.find_children("CrossCard_*", "Button", true, false):
				if n.disabled:
					_check(n.text == "?" and n.icon == null, "Locked card hides spoiler.")
			_check(roster.find_children("*", "ScrollContainer", true, false).filter(func(n):return n.is_visible_in_tree()).is_empty(), "No roster scrolling.")
		await _tap(view, game, "TitleBack")
	_check(_button(game, "TitleContinue").disabled, "No-save installs do not pretend there is something to continue.")
	_check(Title.CHANNEL_URL == "https://www.youtube.com/@Thepalehorsemanreads", "Stories link leads to the creator’s verified YouTube channel.")
	view.size = Vector2i(360, 640)
	await _wait_layout()
	await _tap(view, game, "TitleSettings")
	_check(paused and game.find_child("EffectsVolumeSlider", true, false) != null, "Settings opens the real shared options directly.")
	await _tap(view, game, "EffectsVolumeBack")
	_check(not paused and _button(game, "TitleSettings").is_visible_in_tree(), "Settings Back restores the title rather than the pause home.")
	await _tap(view, game, "TitleCollection")
	await _tap(view, game, "TitleBack")
	await _tap(view, game, "TitleCredits")
	await _tap(view, game, "TitleBack")
	await _tap(view, game, "TitleCampaigns")
	_check(_button(game, "CampaignChoice_love_beyond").is_visible_in_tree(), "Campaigns opens the existing selector.")
	await _tap(view, game, "TitleFromCampaigns")
	_check(not FileAccess.file_exists(Store.SAVE_PATH) and not FileAccess.file_exists(Blades.PATH), "Looking around the title cannot create either save.")
	game.free()
	await process_frame

	var love := Store.new_save()
	love["campaigns"]["love_beyond"] = {"opening_parts_completed": 10}
	_check(Store.write_save(love), "Seed an isolated Love Beyond checkpoint.")
	var original_love := FileAccess.get_file_as_string(Store.SAVE_PATH)
	var blades := Blades.initial()
	blades["checkpoint"] = "early_morning"
	_check(Blades.write(blades), "Seed the first Blades checkpoint.")
	var original_blades := FileAccess.get_file_as_string(Blades.PATH)
	game = _open(view)
	await _wait_layout()
	await _tap(view, game, "TitleContinue")
	_check(_button(game, "TitleResume_love_beyond") != null and _button(game, "TitleResume_blades") != null,
		"With two saves, Continue asks which campaign instead of guessing.")
	await _tap(view, game, "TitleResume_blades")
	var opener := game.find_child("BladesOpening", true, false)
	_check(opener != null and opener.get("mode") == "story" and int(opener.get("page_index")) == 0, "Blades opens the existing saved checkpoint.")
	_check(FileAccess.get_file_as_string(Store.SAVE_PATH) == original_love and FileAccess.get_file_as_string(Blades.PATH) == original_blades,
		"Selecting an existing checkpoint never overwrites either save.")
	game.free()
	await process_frame
	DirAccess.remove_absolute(Blades.PATH)
	game = _open(view)
	await _wait_layout()
	await _tap(view, game, "TitleContinue")
	_check(str(game.get("selected_campaign")) == "love_beyond" and bool(game.get("story_mode"))
		and int(game.get("story_events")[game.get("event_index")].get("arc_part", 0)) == 11,
		"A single Love Beyond save resumes its authored chapter without an extra chooser.")
	game.free()
	await process_frame
	# Exercise the real selection and saved preset with a campaign unlock.
	blades = Blades.initial()
	blades.checkpoint = "chapter18_complete"
	_check(Blades.write(blades), "Seed unlocked trio.")
	original_blades = FileAccess.get_file_as_string(Blades.PATH)
	view.size = Vector2i(1280,720)
	game = _open(view)
	await _wait_layout()
	await _tap(view, game, "TitleCollection")
	await _tap(view, game, "CrossFilterBlades")
	for id in ["clover_dragon","calysta_jacket","vyrden"]:
		await _tap(view, game, "CrossCard_blades_" + id)
	var heading := game.find_child("CrossTeamName",true,false) as Label
	_check(heading.text == "Team Blades", "Real lineup auto-name")
	await _tap(view, game, "CrossSavePreset")
	await _tap(view, game, "TitleBack")
	await _tap(view, game, "TitleCollection")
	heading = game.find_child("CrossTeamName",true,false) as Label
	_check(heading.text == "Team Blades", "Team restored after leaving selector")
	await _tap(view, game, "CrossSlot0")
	await _tap(view, game, "CrossFilterLoveBeyond")
	await _tap(view, game, "CrossCard_love_asmodeus")
	heading = game.find_child("CrossTeamName",true,false) as Label
	_check(heading.text == "Custom Team", "Name changes with new team")
	await _tap(view, game, "CrossFilterBlades")
	for dimensions in [Vector2i(360,640), Vector2i(740,360), Vector2i(320,420), Vector2i(650,320)]:
		view.size = dimensions
		await _wait_layout()
		var picker := game.find_child("CrossTeamSelect", true, false)
		var bounds := Rect2(Vector2.ZERO,Vector2(view.size)).grow(1)
		for n in picker.find_children("*","Button",true,false):
			_check(bounds.encloses(n.get_global_rect()), "Unlocked roster fits %s at %s (%s)" % [n.name,view.size,n.get_global_rect()])
		if not _button(game,"CrossNext").disabled:
			await _tap(view,game,"CrossNext")
			await _tap(view,game,"CrossPrev")

	# Exercise actual mixed party entry and target selection, including mobile.
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	await _tap(view,game,"CrossPractice")
	await _tap(view,game,"CrossStartBattle")
	var screen:=game.find_child("CrossBattleScreen",true,false)
	_check(screen!=null and screen.battle.team.size()==3, "Real mixed battle entry")
	for dimensions in [Vector2i(1280,720),Vector2i(818,370),Vector2i(360,640),Vector2i(320,420),Vector2i(650,320)]:
		view.size=dimensions
		await _wait_layout()
		var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(1)
		for n in screen.find_children("*","Button",true,false):
			_check(bounds.encloses(n.get_global_rect()), "Mixed battle control %s fits %s: %s" % [n.name,dimensions,n.get_global_rect()])
		_check(screen.find_children("*","ScrollContainer",true,false).is_empty(),"No scrolling in battle")
	view.size=Vector2i(818,370)
	await _wait_layout()
	var prev_health:=int(screen.battle.foes[0].hp)
	var actor:Dictionary=screen.battle.actor()
	var chosen:=""
	for m in screen.battle.moves():
		if m.kind=="damage" and screen.battle.reason(m).is_empty() and not _button(screen,"CrossAction_"+str(m.id)).disabled:
			chosen=str(m.id);break
	_check(not chosen.is_empty(),"Damage action visible")
	if not chosen.is_empty():
		await _tap(view,game,"CrossAction_"+chosen)
		await _tap(view,game,"CrossTarget_0")
		_check(int(screen.battle.foes[0].hp)<prev_health,"Real target click deals damage")
	# Run the actual animated route with reduced-motion off; the next fighter
	# uses its own existing combat art/FX, without changing the resolved turn.
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",false)
	screen._queue()
	await _wait_layout()
	actor=screen.battle.actor()
	chosen=""
	for m in screen.battle.moves():
		var action:=_button(screen,"CrossAction_"+str(m.id))
		if m.kind=="damage" and action!=null and not action.disabled:
			chosen=str(m.id);break
	if not chosen.is_empty():
		var foe_index:int=screen.battle.enemy_slots()[0]
		await _tap(view,game,"CrossAction_"+chosen)
		await _tap(view,game,"CrossTarget_"+str(foe_index))
		await create_timer(.7).timeout
		await _wait_layout()
		_check(not screen.locked,"Animated action unlocks controls")
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	await _tap(view,game,"CrossBattleBack")
	_check(game.find_child("CrossTeamSelect",true,false)!=null,"Back restores team picker")
	_check(FileAccess.get_file_as_string(Store.SAVE_PATH)==original_love and FileAccess.get_file_as_string(Blades.PATH)==original_blades, "Selector and practice never modify campaigns")
	game.free()
	view.free()
	if failed == 0:
		print("TITLE HOME PASS: unblocked artwork, five responsive viewports, real menu links, settings, dual saves and progress isolation.")
	quit(0 if failed == 0 else 1)
