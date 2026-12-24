extends SceneTree
const Game = preload("res://scenes/prototype_story_v29.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const Party = preload("res://scripts/core/party_engine.gd")
const Content = preload("res://scripts/core/content_store.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)

func _tap(game: Node, key: String, w: Vector2i) -> void:
	var button := game.find_child(key, true, false) as Button
	_check(is_instance_valid(button) and button.is_visible_in_tree(), key + " visible")
	if is_instance_valid(button):
		await process_frame
		_check(Rect2(Vector2.ZERO, Vector2(w)).grow(2).encloses(button.get_global_rect()), key + " fits")
		var view := game.get_viewport() as SubViewport
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = button.get_global_rect().get_center()
			event.global_position = event.position
			event.pressed = pressed
			view.push_input(event, true)
		for i in 3:
			await process_frame

func _test_secret_pose_actions(game: Node, id: String, size: Vector2i) -> void:
	var fight: RefCounted = game.get("party_battle")
	if id == "azrael_michael":
		fight.allies[0]["hp"] = 170
		await _tap(game, "CombatTab_skills", size)
		await _tap(game, "CombatAction_Skill_angelic_mend", size)
		var ally := game.find_child("CombatSpriteTarget_Ally_0", true, false)
		if is_instance_valid(ally):
			await _tap(game, "CombatSpriteTarget_Ally_0", size)
		var heal := game.find_child("CombatMoveGlyph", true, false)
		_check(int(fight.allies[0]["hp"]) > 170 and heal != null and heal.get("glyph") == "grace",
			"Angelic Mend heals with a distinct stationary recipient cue.")
	elif id == "joren_spar":
		var before := int(fight.enemies[0]["hp"])
		await _tap(game, "CombatTab_skills", size)
		await _tap(game, "CombatAction_Skill_precision_stone", size)
		if is_instance_valid(game.find_child("CombatSpriteTarget_Enemy_0", true, false)):
			await _tap(game, "CombatSpriteTarget_Enemy_0", size)
		var shot := game.find_child("CombatMoveTrail", true, false)
		_check(int(fight.enemies[0]["hp"]) < before and shot != null and shot.get("style") == "quick_sling",
			"Precision Shot uses a dedicated sling trajectory against the clicked opponent.")
		await _tap(game, "CombatTab_guard", size)
		await _tap(game, "CombatAction_Guard_secret_guard", size)
		var guard := game.find_child("CombatMoveGlyph", true, false)
		_check(guard != null and guard.get("glyph") == "brace", "Joren's secret Guard is a human brace, not magic.")


func _autoplay(engine: RefCounted) -> bool:
	# Michael now grows stronger by round; Uriel must use his weaken and
	# ward tools, not merely spam the highest-power attack.
	if engine.secret_rule == "uriel_michael":
		for id in ["lantern_disruption","lantern_ward","secret_guard","lantern_disruption","lantern_ward","lantern_ray"]:
			if engine.finished: return engine.victory
			var valid: Array = engine.targets(id)
			if not engine.use_move(id,valid[0] if not valid.is_empty() else -1).get("ok",false): break
		if engine.finished: return engine.victory
	for i in range(160):
		if engine.finished:
			return engine.victory
		var actor: Dictionary = engine.current_actor()
		if actor.is_empty():
			return false
		var move: Dictionary = {}
		var target := -1
		for option: Dictionary in engine.current_moves():
			if engine.move_cooldown_left(option.id) > 0:
				continue
			var kind: String = option.kind
			if kind == "guard" and engine.secret_rule in ["uriel_michael", "azrael_michael", "joren_spar"] and engine.round_number % 3 == 0:
				move = option
				break
			if kind == "heal" and int(actor.get("hp", 0)) <= int(actor["max_hp"]) - int(option.power) and (engine.secret_rule != "azrael_michael" or engine.round_number % 3 != 0):
				move = option
				target = engine.targets(option.id)[0]
				break
			if kind == "damage" and int(move.get("power", 0)) < int(option.power):
				move = option
				var valid: Array = engine.targets(option.id)
				if not valid.is_empty():
					target = valid[0]
					for j in valid:
						if engine.secret_rule != "militia_gate" and int(engine.enemies[j]["hp"]) < int(engine.enemies[target]["hp"]):
							target = j
		if move.is_empty() or not engine.use_move(move.id, -1 if move.kind == "guard" else target).get("ok", false):
			return false
	return false


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var viewport := SubViewport.new()
	root.add_child(viewport)
	var game = Game.instantiate()
	viewport.size = Vector2i(360, 640)
	viewport.add_child(game)
	await process_frame
	game.selected_campaign = "love_beyond"
	game.save_data = Save.new_save()
	game.save_data["campaigns"]["love_beyond"] = {"opening_parts_completed":17,"economy":{"gold":31},"household_food":{"food":4,"hunger":25}}
	game._load_story_if_needed()
	var roster := Party.new()
	var config := Content.read_dictionary("res://data/party/love_beyond.json")
	roster.begin(game.save_data, config)
	_check(not roster.unlocked.has("michael") and not roster.unlocked.has("uriel"), "Old completed save doesn't unlock secrets")
	_check(not game._guard_station_unlocked(game.save_data), "Old completed save without a militia victory keeps the Guard Station locked")
	for row: Dictionary in game._secret_rows():
		var found := -1
		for i in game.story_events.size():
			if game._secret_anchor(game.story_events[i]).get("id", "") == row.id:
				found = i
				break
		_check(found >= 0, "Story anchor: " + row.id)
		if found < 0:
			continue
		var size := Vector2i(360, 640) if int(row.part) % 2 == 0 else Vector2i(1280, 720)
		viewport.size = size
		await process_frame
		game.story_mode = true
		game.event_index = found
		game._secret_seen.clear()
		game._show_event()
		await _tap(game, "SecretBypass", size)
		_check(not game.party_battle_active, "Bypass never launches " + row.id)
		game._secret_seen.clear()
		game.story_mode = true
		game.event_index = found
		game._show_event()
		await _tap(game, "SecretTrigger", size)
		await _tap(game, "SecretBegin", size)
		_check(game.party_battle_active and game.party_battle.enemies.size() == row.enemies.size(), "Correct battle lineup: " + row.id)
		if not game.party_battle_active:
			continue
		for foe: Dictionary in game.party_battle.enemies:
			_check(game.save_data.campaigns.love_beyond.get("enemy_intel",{}).has(foe.id), "Secret foe learned only on encounter: " + str(foe.id))
			_check(not foe.has("tactical_profile"), "Secret balance preserved")
		await _test_secret_pose_actions(game, row.id, size)
		game.party_battle.finished = true
		game.party_battle.victory = false
		game._party_battle_draw()
		await _tap(game, "SecretContinue", size)
		_check(not game.party_battle_active and game.event_index == found, "Defeat rejoins story: " + row.id)
		_check(game._secret_ledger(game.save_data).has(row.id), "Discovery recorded")
		if row.id == "militia_gate":
			_check(not game._guard_station_unlocked(game.save_data), "Discovered but defeated: station is locked")
	var difficulty: Array = Content.read_dictionary("res://data/difficulties.json").profiles
	for profile: Dictionary in difficulty:
		game.selected_profile = profile
		for row: Dictionary in game._secret_rows():
			game._secret_current = row
			game._secret_launch()
			_check(_autoplay(game.party_battle), "Winnable: %s / %s" % [profile.id, row.id])
			game.party_battle = null
			game.party_battle_active = false
	# A real live win (not mere discovery) unlocks the station.
	var militia: Dictionary = game._secret_rows().filter(func(row): return row.id == "militia_gate")[0]
	game.selected_profile = difficulty[1]
	game._secret_seen.clear()
	game._secret_archive = false
	game._secret_current = militia
	game._secret_launch()
	_check(_autoplay(game.party_battle), "Actual militia live win")
	game._party_battle_draw()
	_check(game._guard_station_unlocked(game.save_data), "A saved militia victory unlocks town Guard Station")
	_check(game._unlock_known.has("location/guard_station"), "The committed win triggers a location unlock notification")
	var militia_save: Dictionary = game.save_data.duplicate(true)
	_check(game._secret_write(militia, true) and game.save_data == militia_save, "Repeated live win grants nothing twice")
	game.party_battle = null
	game.party_battle_active = false
	game._secret_current = {}
	var supply: Dictionary = game._secret_rows()[0]
	game._secret_archive = false
	_check(game._secret_write(supply, true), "First live reward writes")
	var after_reward: Dictionary = game.save_data.duplicate(true)
	_check(int(after_reward.campaigns.love_beyond.household_food.food) == 6, "Forest reward supplies, once")
	_check(game._secret_write(supply, true) and game.save_data == after_reward, "Duplicate win cannot repay")
	for id in ["uriel_michael", "azrael_michael"]:
		var row: Dictionary
		for candidate: Dictionary in game._secret_rows():
			if candidate.id == id:
				row = candidate
		game._replay_original_save = game.save_data.duplicate(true)
		game._replay_part = row.part
		var old: Dictionary = game._replay_original_save.duplicate(true)
		game.save_data.campaigns.love_beyond["economy"]["gold"] = 9999
		_check(game._secret_write(row, true), "Replay save for " + id)
		var actual: Dictionary = game._replay_original_save.duplicate(true)
		actual.campaigns.love_beyond.erase("secret_subchapters")
		old.campaigns.love_beyond.erase("secret_subchapters")
		actual.campaigns.love_beyond.erase("arc1_story_flags")
		old.campaigns.love_beyond.erase("arc1_story_flags")
		_check(actual == old, "Replay writes only unlock/record: " + id)
		game.save_data = game._replay_original_save
		game._replay_part = 0
		roster.begin(game.save_data, config)
		_check(roster.unlocked.has(row.unlock) and roster.assign(0, row.unlock), "Unlocked and eligible: " + id)
	# Actual Chapter Select entry and fast-forward, including a previously missed secret.
	var clean: Dictionary = game.save_data.duplicate(true)
	clean.campaigns.love_beyond.erase("secret_subchapters")
	clean.campaigns.love_beyond.erase("arc1_story_flags")
	game.save_data = clean
	game.story_mode = false
	game.selected_profile = difficulty[1]
	viewport.size = Vector2i(818, 360)
	await process_frame
	game._show_love_chapters()
	await process_frame
	for page in range(20):
		var part := game.find_child("LoveReplayPart7", true, false) as Button
		if part != null and part.is_visible_in_tree():
			break
		var next := game.find_child("CampaignPageNext", true, false) as Button
		if next == null or next.disabled:
			break
		next.pressed.emit()
		await process_frame
	await _tap(game, "LoveReplayPart7", viewport.size)
	game._skip_story_dialogue()
	await process_frame
	_check(game._replay_part == 7, "Skip cannot jump past the missed secret")
	await _tap(game, "SecretTrigger", viewport.size)
	await _tap(game, "SecretBegin", viewport.size)
	_check(game.party_battle_active and _autoplay(game.party_battle), "Real Chapter Select route earns Uriel")
	if game.party_battle_active:
		game._party_battle_draw()
		await _tap(game, "SecretContinue", viewport.size)
	game._leave_love_replay()
	roster.begin(game.save_data, config)
	_check(roster.unlocked.has("uriel") and not roster.unlocked.has("michael"), "Only the replayed character persists")
	var migrated: Dictionary = Save.load_save()
	roster.begin(migrated, config)
	_check(roster.unlocked.has("uriel"), "On-disk unlock survives reload")
	_check(not game._guard_station_unlocked(migrated), "No unrelated secret victory opens the Guard Station")
	# The optional fight can be missed on the first run. Chapter Select gives
	# a genuine victory a permanent unlock, without replay XP or gold.
	game._show_love_chapters()
	await process_frame
	for page in range(20):
		var part6 := game.find_child("LoveReplayPart6", true, false) as Button
		if part6 != null and part6.is_visible_in_tree():
			break
		var next6 := game.find_child("CampaignPageNext", true, false) as Button
		if next6 == null or next6.disabled:
			break
		next6.pressed.emit()
		await process_frame
	var old_guard: Dictionary = game.save_data.duplicate(true)
	await _tap(game, "LoveReplayPart6", viewport.size)
	await _tap(game, "SecretTrigger", viewport.size)
	await _tap(game, "SecretBegin", viewport.size)
	_check(game.party_battle_active and _autoplay(game.party_battle), "Real Chapter Select route wins Trouble at the Gate")
	if game.party_battle_active:
		game._party_battle_draw()
		await _tap(game, "SecretContinue", viewport.size)
	game._leave_love_replay()
	_check(game._guard_station_unlocked(game.save_data) and game._guard_station_unlocked(Save.load_save()), "Replay victory unlocks station on disk")
	var actual_guard: Dictionary = game.save_data.duplicate(true)
	actual_guard.campaigns.love_beyond.erase("secret_subchapters")
	old_guard.campaigns.love_beyond.erase("secret_subchapters")
	_check(actual_guard == old_guard, "Replay station unlock preserves all non-ledger campaign state")
	print("Secret subchapters failures: ", failed)
	viewport.queue_free()
	await process_frame
	await process_frame
	quit(0 if failed == 0 else 1)
