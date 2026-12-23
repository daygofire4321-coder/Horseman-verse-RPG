extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Combat := preload("res://scripts/core/party_battle_engine.gd")
const Intel := preload("res://scripts/core/tactical_intel.gd")
const Adventure := preload("res://scripts/core/field_adventure.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	if not ok:
		failed += 1
		push_error(note)

func settle() -> void:
	for i in range(7): await process_frame

func click(view: SubViewport, b: Button) -> void:
	check(b != null and b.is_visible_in_tree(), "Button is visible")
	if b == null: return
	check(Rect2(Vector2.ZERO, Vector2(view.size)).grow(1).encloses(b.get_global_rect()), str(b.name) + " fits")
	var point := b.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		view.push_input(event,true)
	await settle()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	var sheets := {"asmodeus":{"id":"asmodeus","name":"Asmodeus","hp":500,"max_hp":500,
		"attack":20,"speed":20,"moves":[{"id":"black_ice","power":20,"kind":"damage"},{"id":"black_ice_lance","power":20,"kind":"damage","pierce":2}]}}
	var old := Combat.new()
	old.setup(["asmodeus"],[],sheets,["cliffside_wyvern"], {"trained_tactics":true})
	var modern := Combat.new()
	modern.setup(["asmodeus"],[],sheets,["cliffside_wyvern"], {"trained_tactics":true,"tactical_matchups":true})
	old.use_move("black_ice",0)
	modern.use_move("black_ice",0)
	check(modern.allies[0]["hp"] > old.allies[0]["hp"], "Marked dive chilled without skipping turn")
	check(modern.enemies[0]["boss_phase"] == "grounded" and modern.round_number == old.round_number, "Dive cycle unchanged")
	check(not old.enemies[0].has("tactical_profile") and not old.enemies[0].has("dive_chilled"), "Old battle snapshot stays frozen")
	var saved := Adventure.capture(modern)
	var restored := Combat.new()
	Adventure.restore(restored,saved)
	check(restored.enemies == modern.enemies, "Tactical states survive save restore")
	var defense := Combat.new()
	defense.setup(["asmodeus"],[],sheets,["bandit_shield","bandit_heavy"], {"trained_tactics":true,"tactical_matchups":true})
	var start: int = defense.enemies[1]["hp"]
	defense.use_move("black_ice",1)
	check(start - int(defense.enemies[1]["hp"]) < 22, "Shield cover modestly mitigates ordinary attack")
	check(str(defense.last_log).contains("covers an ally"), "Cover clearly logged")
	var state := Save.new_save()
	check(Intel.known_ids(state).is_empty(), "Old saves reveal no enemies")
	check(Intel.record(state,[{"id":"gray_wolf"}]) and not Intel.record(state,[{"id":"gray_wolf"}]), "Discovery idempotent")
	check(Intel.known_ids(state) == ["gray_wolf"], "Only encountered foe is visible")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(818,360)]:
		var view := SubViewport.new()
		view.size = shape
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		await settle()
		game.selected_campaign = "love_beyond"
		game.save_data = Save.new_save()
		game.party_battle = Combat.new()
		game.party_battle.setup(["asmodeus"],[],sheets,["gray_wolf","bandit_shield"], {"tactical_matchups":true})
		game.party_battle_area = "forest_clearing"
		game.party_battle_active = true
		game.live_outlaw_active = false
		game._party_battle_draw()
		await settle()
		check(Intel.known_ids(game.save_data).is_empty(), "Practice cannot record enemy")
		var before := Adventure.capture(game.party_battle)
		await click(view, game.find_child("CombatInspect",true,false) as Button)
		check(game.find_child("InspectEnemyName",true,false) != null, "Inspector opens")
		await click(view, game.find_child("InspectNext",true,false) as Button)
		await click(view, game.find_child("InspectBack",true,false) as Button)
		check(Adventure.capture(game.party_battle) == before, "Inspect doesn't spend turn")
		game.live_outlaw_active = true
		game._party_battle_draw()
		await settle()
		check(Intel.known_ids(game.save_data).size() == 2, "Live battle records encounters")
		check(Intel.known_ids(Save.load_save()).has("gray_wolf"), "Discovery persisted")
		game.party_battle_active = false
		game._show_love_extras()
		await settle()
		var bestiary := game.find_child("LoveBestiary",true,false) as Button
		for page in range(12):
			if bestiary != null and bestiary.is_visible_in_tree(): break
			var next := game.find_child("CampaignPageNext",true,false) as Button
			if next == null or next.disabled: break
			await click(view,next)
		await click(view,bestiary)
		await settle()
		check(game.find_child("BestiaryEnemyName",true,false) != null, "Bestiary lists discovered records")
		if shape == Vector2i(1280,720):
			game.story_mode = true
			game._start_bear_battle({"image":"bear_boss.jpg"})
			await settle()
			check(Intel.known_ids(game.save_data).has("grizzly_bear"),"Actual story bear records encounter")
			game.bear_mode = false
			game._start_alley_wave(1,"cliffside_alley.jpg")
			await settle()
			check(Intel.known_ids(game.save_data).has("bandit_thug") and Intel.known_ids(game.save_data).has("bandit_club"),"Actual alley story records foes")
			check(not Intel.known_ids(game.save_data).has("michael"),"Unseen secret stays hidden")
		view.queue_free()
		await settle()
	print("TACTICAL INTEL failures: ",failed)
	quit(0 if failed == 0 else 1)
