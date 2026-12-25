extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Tech := preload("res://scripts/blades/techniques.gd")
const Save := preload("res://scripts/blades/blades_save.gd")
const Practice := preload("res://scripts/blades/weapon_practice.gd")
const Story := preload("res://scripts/blades/story_battle.gd")
const Stage := preload("res://scripts/blades/practice_stage.gd")
const Trio := preload("res://scripts/blades/trio_battle.gd")
var failures := 0
var game: Node

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		push_error("BLADES TRAINING: " + note)

func settle() -> void:
	for i in 4:
		await process_frame

func click(id: String) -> void:
	var b := game.find_child(id, true, false) as Button
	check(b != null and not b.disabled, "enabled button " + id)
	if b != null and not b.disabled:
		b.pressed.emit()
	await settle()

func bounds(node: Node, size: Vector2i) -> void:
	for b in node.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			check(Rect2(Vector2.ZERO, Vector2(size)).grow(1).encloses(b.get_global_rect()), "%s outside %s: %s" % [b.name, size, b.get_global_rect()])

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(2)
		return
	for p in range(32):
		var contour := Stage.flame_shape(Vector2.ZERO, Vector2.RIGHT, 190.0, 34.0, p * 0.5, sin(p * 0.61), true)
		check(Geometry2D.triangulate_polygon(contour).size() > 0, "tapering fire jet stays drawable")
	var fresh := Save.initial()
	check(not Tech.can_train(fresh, "clover"), "training disabled before opener")
	fresh.checkpoint = "opening_complete"
	check(Tech.train(fresh, "clover").contains("practiced"), "first Clover session")
	check(Tech.train(fresh, "clover").is_empty(), "same-day double tap is a no-op")
	check(not Tech.train(fresh, "calysta").is_empty(), "other fighter independently trains")
	fresh.day += 1
	check(Tech.train(fresh, "clover").contains("learned"), "points unlock a technique")
	fresh.day += 1
	check(not Tech.can_train(fresh, "clover") and Tech.known(fresh, "clover") == ["street_counter"], "later technique gated by chapter")
	check(Tech.valid_training(fresh) and Save.write(fresh), "persist first learned move")
	check(Tech.known(Save.read(), "clover") == ["street_counter"], "cold read retains progress")
	var invalid := fresh.duplicate(true)
	invalid.training.clover.points = -1
	check(not Save.write(invalid), "reject negative training")
	invalid = fresh.duplicate(true)
	invalid.training.clover.learned.append("street_counter")
	check(not Save.write(invalid), "reject duplicate learned move")
	invalid = fresh.duplicate(true)
	invalid.training.clover.last_day = 999
	check(not Save.write(invalid), "reject impossible future training day")

	# Existing saves have no training object. Enter the actual Daily Routines
	# screen, train across two game days and re-read the committed file.
	var legacy := Save.initial()
	legacy.checkpoint = "opening_complete"
	check(Save.write(legacy), "legacy save accepted")
	var view := SubViewport.new()
	view.size = Vector2i(818, 320)
	root.add_child(view)
	game = Game.instantiate()
	view.add_child(game)
	game.call("_open_campaign", "blades")
	await settle()
	await click("BladesRoutines")
	await click("BladesTraining")
	bounds(game, view.size)
	await click("BladesTrainSession")
	check(int(Tech.entry(Save.read(), "calysta").points) == 1, "session persisted via UI")
	var train := game.find_child("BladesTrainSession", true, false) as Button
	check(train != null and train.disabled, "same-day disabled")
	await click("BladesTrainingBack")
	await click("BladesNextDay")
	await click("BladesTraining")
	await click("BladesTrainSession")
	check(Tech.known(Save.read(), "calysta") == ["turning_kick"], "actual training unlock")
	await click("BladesTrainingBack")
	await click("BladesRoutineBack")
	view.free()
	await settle()

	# Complete authored training milestones with the same one-session rule.
	var all := Save.initial()
	all.checkpoint = "chapter12_complete"
	for day in 15:
		all.day = day + 1
		for who in ["calysta", "clover"]:
			check(not Tech.train(all, who).is_empty(), "every training session reachable")
	for who in ["calysta", "clover"]:
		check(Tech.known(all, who).size() == 6 and not Tech.can_train(all, who), "mastered all six")
		for id in Tech.known(all, who):
			var move := Tech.definition(id)
			var practice := Practice.new(who, Tech.known(all, who))
			var story := Story.new()
			check(story.configure({"fighter":who,"enemy":"Training dummy","enemy_hp":220,"enemy_attack":12,"known_moves":Tech.known(all, who)}), "configure story skills")
			var other := "calysta" if who == "clover" else "clover"
			check(not Practice.new(other, [id]).can_use(id), "no cross-fighter skills")
			check(not Practice.new(who).can_use(id), "no unlearned skill")
			if move.form == "blade":
				check(not practice.can_use(id) and not story.can_use(id), "Blade gate")
				practice.active_turns = 2
				story.active_turns = 2
			check(practice.can_use(id) and story.can_use(id), "learned move usable")
			var hp := practice.target_hp
			check(not practice.act(id).is_empty() and practice.target_hp == hp - int(move.damage), "practice applies exact damage")
			check(not story.act(id).is_empty() and story.last_damage == int(move.damage), "story applies exact damage")
			var turn := practice.turn
			check(practice.act(id).is_empty() and practice.turn == turn, "cooldown failure consumes no turn")
			check(story.act(id).is_empty() and story.turn == 1, "story cooldown failure consumes no turn")
			for count in int(move.cooldown):
				Tech.tick(practice.cooldowns)
				Tech.tick(story.cooldowns)
			check(not practice.cooldowns.has(id) and not story.cooldowns.has(id), "cooldown expires")
			check(Stage.beat(who, id, Stage._cue_length(id) * 0.53, false).contact > 0.0, "distinct skill motion " + id)
		var scripted := Story.new()
		check(scripted.configure({"fighter":who,"enemy":"fixed","enemy_hp":125,"enemy_attack":10,"outcome":"scripted_loss","known_moves":Tech.known(all, who)}), "scripted encounter valid")
		check(scripted.known_moves.is_empty(), "canon forced defeat cannot be overridden")
	# Old prefixes remain valid, while a full later roster has independent
	# training ledgers and all new move effects share the real stage renderer.
	var late:=Save.initial()
	late.checkpoint="chapter18_complete"
	for day in 10:
		late.day=day+1
		for who in [Tech.DRAGON,Tech.JACKET,Tech.VYRDEN,Tech.CHAMP]:
			check(not Tech.train(late,who).is_empty(),"late training available")
	for who in [Tech.DRAGON,Tech.JACKET,Tech.VYRDEN,Tech.CHAMP]:
		check(Tech.known(late,who).size()==6 and not Tech.can_train(late,who),"six late techniques")
		for id in Tech.known(late,who):
			var spec:=Tech.definition(id)
			if not Stage.MoveFX.DRILLS.has(id):continue
			if who==Tech.CHAMP:
				var trial:=Trio.new()
				check(trial.configure({"enemy":"Trial echo","enemy_sprite":"ch17_mordred","enemy_hp":300,"enemy_attack":10,"lineup":"champ_calysta"},late,"normal",true),"Champ practice")
				for i in range(3):
					if trial.actor()==who:break
					trial.act("guard")
				check(trial.actor()==who and trial.unavailable(id).is_empty(),"Champ new move available")
				var hp:=trial.enemy_hp
				check(not trial.act(id).is_empty() and trial.enemy_hp<hp,"Champ attack damages "+id)
				check(trial.members[who].cooldowns.has(id),"Champ cooldown "+id)
			else:
				var practice:=Practice.new(who,Tech.known(late,who))
				if spec.form=="blade":practice.active_turns=2
				check(practice.can_use(id),"new late technique available "+id)
				var hp:=practice.target_hp
				check(not practice.act(id).is_empty() and practice.target_hp<hp,"new attack damages "+id)
				check(not practice.can_use(id),"new attack cooldown "+id)
			check(Stage.beat(who,id,Stage._cue_length(id)*Stage.MoveFX.contact_at(id),false).contact>.5,"authored timing "+id)
			check(Stage.MoveFX.drill_texture(id)!=null,"generated atlas loaded "+id)
	check(Tech.valid_training(late),"late training validates")
	check(Save.write(late) and Tech.known(Save.read(),Tech.VYRDEN).size()==6,"late state persists")
	var late_before:=FileAccess.get_file_as_string(Save.PATH)
	# Real optional roster model gets every learned move, while chapter
	# caps prevent late drills appearing before their introduction.
	for lineup in ["trio","champ_calysta"]:
		var b:=Trio.new()
		check(b.configure({"enemy":"Trial echo","enemy_sprite":"ch17_mordred","enemy_hp":300,"enemy_attack":10,"lineup":lineup},late,"normal",true),"late trio configures "+lineup)
		for who in b.party:
			check(b.members[who].moves.size()==6,"trio keeps expanded kit "+who)
	for dims in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view=SubViewport.new()
		view.size=dims
		root.add_child(view)
		game=Game.instantiate()
		view.add_child(game)
		game.call("_open_campaign","blades")
		await settle()
		await click("BladesRoutines")
		await click("BladesTraining")
		for who in [Tech.DRAGON,Tech.JACKET,Tech.VYRDEN,Tech.CHAMP]:
			await click("BladesTrain"+who.capitalize())
			bounds(game,dims)
		await click("BladesTrainingBack")
		await click("BladesRoutineBack")
		await click("BladesPractice")
		await click("BladesPracticeHalfDragon")
		await click("BladesMoves")
		bounds(game,dims)
		await click("BladesTechnique_dragon_ember_spiral")
		var stage:=game.find_child("BladesPracticeStage",true,false) as Control
		check(stage!=null and stage.get("move")=="dragon_ember_spiral","live new practice animation")
		view.free()
		await settle()
	check(FileAccess.get_file_as_string(Save.PATH)==late_before,"late practice read-only")

	check(Tech.known(all, "clover", 7) == ["street_counter", "dragon_breath"], "prior chapter replay cap")
	# Actual street battle consumes turns but only its collected bounty
	# can write money. Carry the trained state into a pre-theft checkpoint.
	var street := all.duplicate(true)
	street.flags["blades_streets_unlocked"] = true
	# Use the first real Part 9 checkpoint rather than relying on a guess.
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/blades/chapters_07_09.json"))
	street.checkpoint = parsed.sections[2].pages[0].id
	check(Save.write(street), "street fixture")
	var street_before := FileAccess.get_file_as_string(Save.PATH)
	view = SubViewport.new()
	view.size = Vector2i(650, 320)
	root.add_child(view)
	game = Game.instantiate()
	view.add_child(game)
	game.call("_open_campaign", "blades")
	await settle()
	await click("BladesRoutines")
	await click("BladesCleanStreets")
	for i in 12:
		if game.find_child("BladesAdventureNext", true, false) == null:
			break
		await click("BladesAdventureNext")
	await click("BladesAdventureFight")
	await click("BladesMoves")
	bounds(game, view.size)
	await click("BladesTechnique_dragon_breath")
	var real_battle: RefCounted = game.get("_blades_opening").get("story_battle")
	check(real_battle != null and real_battle.last_damage == 18+real_battle.damage_bonus and real_battle.turn == 1,
		"street battle accepts learned dragon breath")
	await click("BladesStoryBattleLeave")
	check(FileAccess.get_file_as_string(Save.PATH) == street_before, "abandoning outing never writes training or rewards")
	view.free()
	await settle()
	check(Save.write(all), "all learned state persisted")
	var baseline := FileAccess.get_file_as_string(Save.PATH)
	# Actual campaign practice entry, all 12 human moves, mobile and desktop with
	# no scrolling or out-of-bounds buttons, including reduced motion.
	for dims in [Vector2i(650,320), Vector2i(818,320), Vector2i(360,640), Vector2i(1280,720)]:
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion", dims.x == 818)
		view = SubViewport.new()
		view.size = dims
		root.add_child(view)
		game = Game.instantiate()
		view.add_child(game)
		game.call("_open_campaign", "blades")
		await settle()
		await click("BladesRoutines")
		bounds(game, dims)
		await click("BladesTraining")
		bounds(game, dims)
		await click("BladesTrainClover")
		bounds(game, dims)
		await click("BladesTrainingBack")
		await click("BladesRoutineBack")
		await click("BladesPractice")
		for who in ["calysta", "clover"]:
			for id in Tech.known(all, who):
				await click("BladesPractice" + str(who).capitalize())
				var move := Tech.definition(id)
				if move.form == "blade":
					for charge in 3:
						await click("BladesGuard")
					await click("BladesActivate")
				await click("BladesMoves")
				bounds(game, dims)
				await click("BladesTechnique_" + str(id))
				var stage := game.find_child("BladesPracticeStage", true, false) as Control
				check(stage != null and stage.get("move") == id, "real stage cue " + str(id))
				if stage != null:
					for p in [0.16, 0.49, 0.65, 0.92]:
						stage.set("elapsed", Stage._cue_length(id) * p)
						stage.queue_redraw()
						await process_frame
					if id in ["dragon_breath", "turning_kick", "claw_rush"]:
						var texture: Texture2D = stage.call("pose_texture", 1, 0.5)
						var expected := "clover_breath_atlas.png" if id == "dragon_breath" else ("calysta_kick_atlas.png" if id == "turning_kick" else "ch12_clover_claw_action_atlas.png")
						check(texture.resource_path.ends_with(expected), "uses specific authored attack pose")
				await click("BladesPracticeBack")
		view.free()
		await settle()
	check(FileAccess.get_file_as_string(Save.PATH) == baseline, "practice never spends training progress or writes saves")
	print("BLADES TRAINING: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(int(failures > 0))
