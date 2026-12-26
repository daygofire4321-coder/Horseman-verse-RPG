extends SceneTree
const BalanceSolver:=preload("res://tests/blades_balance_solver.gd")
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Adv := preload("res://scripts/blades/adventures.gd")
const Save := preload("res://scripts/blades/blades_save.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const Battle := preload("res://scripts/blades/story_battle.gd")
const Stage := preload("res://scripts/blades/story_battle_stage.gd")
var failures := 0
var game: Node
var view: SubViewport
var opener: Control
var screens := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error("BLADES ADVENTURES: " + note)

func settle() -> void:
	for i in 3:
		await process_frame

func enabled(id: String) -> bool:
	var button := game.find_child(id, true, false) as Button
	return button != null and button.is_visible_in_tree() and not button.disabled

func click(id: String) -> void:
	var b := game.find_child(id, true, false) as Button
	check(b != null and not b.disabled and b.is_visible_in_tree(), "available " + id)
	if b == null or b.disabled:
		return
	b.pressed.emit()
	await settle()

func bounds() -> void:
	var viewport := Rect2(Vector2.ZERO, Vector2(view.size)).grow(1)
	for b in opener.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			check(viewport.encloses(b.get_global_rect()), "%s offscreen %s/%s" % [b.name, str(view.size), str(b.get_global_rect())])
	var line := opener.find_child("BladesAdventureText", true, false) as Label
	if line != null:
		check(viewport.encloses(line.get_global_rect()) and line.get_visible_line_count() > 0, "readable adventure text")
		var beat: Dictionary = opener.adventure_lines[opener.adventure_line]
		var who: String = opener.adventure_actor
		var expected := str(beat.get("portrait", ""))
		if expected.is_empty() and str(beat.speaker).to_lower() == who:
			expected = who + "_neutral"
		var portrait := opener.find_child("BladesAdventurePortrait",true,false) as TextureRect
		if expected.is_empty():
			check(portrait == null,"Narrator/NPC/weapon partner never borrows the protagonist portrait")
		else:
			check(portrait!=null and portrait.texture!=null and portrait.texture.resource_path.get_file().get_basename()==expected,"Correct speaker portrait: "+expected)
	screens += 1

func checkpoint() -> String:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blades/chapters_04_06.json"))
	return str(source.sections[2].pages[0].id)

func fixture() -> Dictionary:
	var data := Save.initial()
	data.checkpoint = checkpoint()
	data.flags["blades_streets_unlocked"] = true
	data["adventures"] = {"seed":65489}
	return data

func pure_checks() -> void:
	var data := fixture()
	var ids := {}
	for who in ["clover", "calysta"]:
		var events := Adv.catalog(who)
		check(events.size() == 30 and Adv.order(data, who).size() == 30, "30 authored events for " + who)
		var combat := 0
		for event in events:
			check(Adv.valid_event(event, who) and not ids.has(event.id), "valid unique event " + str(event.id))
			ids[event.id] = true
			check(ResourceLoader.exists("res://assets/blades/story/%s.webp" % event.location, "Texture2D"), "background exists " + str(event.id))
			if event.kind != "combat":
				continue
			combat += 1
			var spec: Dictionary = event.battle.duplicate(true)
			spec["fighter"] = who
			spec["daily_adventure"] = true
			spec["nonlethal_ko"] = who == "calysta"
			var sprites: Array = [spec.enemy_sprite]
			sprites.append_array(spec.get("enemy_variants", []))
			for id in sprites:
				check(ResourceLoader.exists("res://assets/blades/practice/%s.png" % id, "Texture2D"), "standing enemy " + str(id))
				check(ResourceLoader.exists("res://assets/blades/practice/%s_ko.png" % id, "Texture2D"), "matching KO enemy " + str(id))
			for lv in [1, Adv.MAX_LEVEL]:
				spec.player_level = lv
				for difficulty in ["story", "normal", "hard", "nightmare"]:
					var b := Battle.new()
					check(b.configure(spec, difficulty), "valid difficulty battle")
					for turn in 30:
						if b.finished():
							break
						b.act("strike")
					if not b.success():
						# The toughest solo foes are meant to punish strike
						# spam. Confirm a legal guard/Blade route instead.
						var route:=BalanceSolver.best_route(spec,difficulty)
						check(not route.is_empty(),"Tactical route exists")
						b.configure(spec,difficulty)
						for action in route.get("path",[]):b.act(action)
					check(b.success() and b.target_hp == 0 and b.hp > 0, "every encounter winnable %s %s Lv%d" % [event.id,difficulty,lv])
		check(combat == (22 if who == "clover" else 7), "correct combat/dialogue distribution")
	var seen := {"clover": {}, "calysta": {}}
	for day in 30:
		for who in ["clover", "calysta"]:
			var event := Adv.next_event(data, who)
			check(not seen[who].has(event.id), "no repeated adventure before deck complete")
			seen[who][event.id] = true
			var before := data.duplicate(true)
			var invalid := Adv.complete(data, who, "other_event")
			check(invalid.is_empty() and data == before, "incorrect ID cannot claim")
			var reward := Adv.complete(data, who, event.id)
			check(reward.xp == 25, "same XP every combat and dialogue result")
			check(Adv.complete(data, who, event.id).is_empty(), "daily claim cannot repeat")
		check(Adv.xp(data, "clover") == Adv.xp(data, "calysta") and Adv.level(data, "clover") == Adv.level(data, "calysta"), "identical XP and level after equal outings")
		data.day += 1
		data.deed_today = false
		data.street_today = false
	check(Adv.xp(data, "clover") == 750 and Adv.xp(data, "calysta") == 750 and data.street_savings == 770 and data.deeds == 30, "30 outings yield equal XP; only Clover crime rewards cash")
	check(Adv.level(data, "clover") == 8 and Adv.level(data, "calysta") == 8, "level curve stays bounded")
	check(Save.write(data), "persist entire deck and progression")
	check(Adv.xp(Save.read(), "calysta") == 750 and Adv.next_event(Save.read(), "clover").id == Adv.next_event(data, "clover").id, "cold reload retains progress/deck")
	var legacy := Save.initial()
	legacy.checkpoint = checkpoint()
	legacy.deeds = 3
	legacy.street_savings = 70
	check(Adv.xp(legacy, "calysta") == 75 and Adv.xp(legacy,"clover") == 50, "retro-credit previous routine saves")
	legacy.street_savings_lost = 70
	legacy.street_savings = 0
	legacy.flags["ch12_savings_stolen"] = true
	check(Adv.xp(legacy,"clover") == 50 and not Adv.available(legacy,"clover"), "theft preserves XP, pauses outings")
	check(not Adv.valid_state({"adventures":{"clover":-1}}), "bad negative progression rejected")

func open_game(data: Dictionary, size: Vector2i, write_fixture := true) -> void:
	if is_instance_valid(view):
		view.free()
		await settle()
	if write_fixture:
		check(Save.write(data), "save test fixture")
	view = SubViewport.new()
	view.size = size
	root.add_child(view)
	game = Game.instantiate()
	view.add_child(game)
	game.call("_open_campaign", "blades")
	await settle()
	opener = game.get("_blades_opening")
	await click("BladesRoutines")

func play_event(who: String, choose: int) -> void:
	var event := Adv.next_event(Save.read(), who)
	var baseline := FileAccess.get_file_as_string(Save.PATH)
	var before := Adv.xp(Save.read(), who)
	await click("BladesCleanStreets" if who == "clover" else "BladesGoodDeeds")
	check(str(opener.adventure_event.get("id", "")) == event.id, "offered correct event")
	for i in 14:
		bounds()
		if not enabled("BladesAdventureNext"):
			break
		await click("BladesAdventureNext")
	if event.kind == "combat":
		await click("BladesAdventureFight")
		var b: RefCounted = opener.story_battle
		check(b != null and b.fighter == who, "actual adventure battle uses correct fighter")
		for turn in 36:
			bounds()
			if b.finished():
				break
			await click("BladesStoryStrike")
		check(b.success() and b.target_hp == 0, "actual battle victory")
		var stage := opener.find_child("BladesStoryBattleStage", true, false) as Control
		check(stage != null and not stage.get("target_present") and stage.call("keep_defeated_target") == (who == "calysta"), "ideological knockout vs vanishing " + who)
		if who == "calysta":
			check(stage.get("enemy_ko_texture") != null and stage.get("enemy_ko_region").size.x > stage.get("enemy_ko_region").size.y, "authored horizontal KO texture")
		stage.set("elapsed", 2.0)
		stage.queue_redraw()
		await settle()
		await click("BladesStoryBattleContinue")
	else:
		await click("BladesAdventureChoice%d" % choose)
	check(FileAccess.get_file_as_string(Save.PATH) == baseline, "no premature writes during an outing")
	for i in 14:
		bounds()
		if not enabled("BladesAdventureNext"):
			break
		await click("BladesAdventureNext")
	await click("BladesAdventureCollect")
	check(Adv.xp(Save.read(), who) == before + 25, "real completion yields exactly +25 XP")
	check(not enabled("BladesCleanStreets" if who == "clover" else "BladesGoodDeeds"), "same-day repeat disabled")

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	pure_checks()
	await open_game(fixture(), Vector2i(650, 320))
	var old_love := FileAccess.get_file_as_string(LoveSave.SAVE_PATH)
	var baseline := FileAccess.get_file_as_string(Save.PATH)
	var offered := str(Adv.next_event(Save.read(), "calysta").id)
	await click("BladesGoodDeeds")
	await click("BladesAdventureNext")
	await click("BladesAdventureBack")
	check(FileAccess.get_file_as_string(Save.PATH) == baseline and Adv.next_event(Save.read(), "calysta").id == offered, "abort cannot reroll or reward")
	# Traverse all 60 events at real UI entry points with four viewport sizes.
	var shapes := [Vector2i(650,320),Vector2i(818,320),Vector2i(360,640),Vector2i(1280,720)]
	for day in 30:
		view.size = shapes[day % shapes.size()]
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion", day % 4 == 1)
		await settle()
		await play_event("clover", day % 2)
		await play_event("calysta", (day + 1) % 2)
		check(Adv.level(Save.read(),"clover") == Adv.level(Save.read(),"calysta"), "real UI balanced levels")
		if day < 29:
			await click("BladesNextDay")
		if day == 10:
			await open_game(Save.read(), shapes[day % shapes.size()], false)
		if day % 5 == 4:
			print("Blades adventure day %d/30" % (day + 1))
	var finished := Save.read()
	check(Adv.xp(finished,"clover") == 750 and Adv.xp(finished,"calysta") == 750 and finished.street_savings == 770 and finished.deeds == 30, "all actual events complete")
	check(str(finished.checkpoint) == checkpoint(), "adventures never advance canon")
	check(FileAccess.get_file_as_string(LoveSave.SAVE_PATH) == old_love, "Love Beyond save unchanged")
	if is_instance_valid(view):
		view.free()
	print("BLADES ADVENTURES %s: 60 events, %d UI layout checks, 232 difficulty/level combinations, equal XP, cold reload and contrasting KOs." % ["PASS" if failures == 0 else "FAIL", screens])
	quit(int(failures > 0))
