extends SceneTree
## Pure engine assertions + the actual story battle stage with existing Blade
## assets; no save writer or Love Beyond system is imported.
const Battle := preload("res://scripts/blades/story_battle.gd")
const Stage := preload("res://scripts/blades/story_battle_stage.gd")
const Adv:=preload("res://scripts/blades/adventures.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Solver:=preload("res://tests/blades_balance_solver.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(ok: bool, reason: String) -> void:
	if not ok:
		errors += 1
		push_error("BLADES STORY BATTLE: " + reason)


func _fight_spec(who: String, hp: int, attack: int, armed: bool) -> Dictionary:
	return {"id": "test_encounter", "fighter": who, "enemy": "Test adversary",
		"enemy_hp": hp, "enemy_attack": attack, "initial_blade": armed,
		"always_blade": armed, "outcome": "win"}


func _verify_authored_data(b: RefCounted) -> void:
	var battles: Array[Dictionary] = []
	for file in ["chapters_04_06", "chapters_07_09", "chapters_10_12"]:
		var path := "res://data/blades/%s.json" % file
		var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_expect(content is Dictionary, "actual chapter file exists: " + file)
		if not content is Dictionary:
			continue
		for section in content.get("sections", []):
			for page in section.get("pages", []):
				if page.has("battle"):
					var spec: Dictionary = page.battle.duplicate(true)
					var milestone:=Save.initial();milestone.checkpoint=str(page.id)
					spec["player_level"]=Adv.level(milestone,str(spec.fighter))
					# Match the controller's presentation and canon gates.
					if spec.get("initial_blade", false):
						spec["always_blade"] = true
					if spec.get("outcome") == "scripted_loss":
						spec["allow_blade"] = false
					if spec.get("id") == "ch12_warehouse_fight":
						spec["player_sprite"] = "ch12_clover_claw"
						spec["player_action_atlas"] = "ch12_clover_claw_action_atlas"
						spec["enemy_variants"] = ["ch12_warehouse_criminal_2", "ch12_warehouse_criminal_3"]
					battles.append(spec)
	_expect(battles.size() == 3, "three canon fights are wired to the chapter data")
	for spec in battles:
		var path := str(spec.get("enemy_sprite", ""))
		if not path.begins_with("res://"):
			path = "res://assets/blades/practice/" + path
			if path.get_extension().is_empty():
				path += ".png"
		_expect(ResourceLoader.exists(path, "Texture2D"),
			"authored opponent texture imports: " + path)
		if spec.has("player_sprite"):
			_expect(b.configure(spec), "canon alternate form validates")
			var stage := Stage.new()
			stage.setup_story(b, Color.WHITE, "")
			_expect(stage.pose_texture(-1, 1.0).resource_path.ends_with("ch12_clover_claw.png")
				and stage.pose_texture(1, 0.5).resource_path.ends_with("ch12_clover_claw_action_atlas.png"),
				"warehouse uses actual authored claw art")
			_expect(stage.enemy_texture != null and stage.enemy_variants.size() == 2 and
				stage.enemy_variants[0].resource_path != stage.enemy_variants[1].resource_path,
				"warehouse renders three distinct criminals with one shared HP pool")
			stage.free()
		for mode in ["story", "normal", "hard", "nightmare"]:
			_expect(b.configure(spec, mode), "actual chapter battle validates: " + str(spec.id))
			# The no-grind milestone must remain achievable, but newly
			# challenging bosses are not required to lose to strike spam.
			if spec.outcome=="win":
				var route:=Solver.best_route(spec,mode)
				for action in route.get("path",[]):
					b.act(action)
			else:
				for i in 25:
					if b.finished():break
					b.act("strike")
			_expect(b.success() and b.hp >= 0 and b.target_hp >= 0,
				"authored fight has a valid canon outcome on " + mode + ": " + str(spec.id))
			if b.outcome == "scripted_loss":
				_expect(b.turn == b.turn_limit and b.result == "story_defeat" and b.target_hp > 0,
					"real warehouse interruption lasts its authored turns")


func _run() -> void:
	var b := Battle.new()
	_expect(not b.configure({}), "reject empty spec")
	_expect(b.finished() and not b.success() and b.act("strike").is_empty(),
		"unconfigured engine can't start")
	for spec in [
		_fight_spec("calysta", 70, 7, true),
		_fight_spec("clover", 92, 10, true),
	]:
		var last_enemy_hp := 0
		var last_enemy_attack := 0
		for mode in ["story", "normal", "hard", "nightmare"]:
			_expect(b.configure(spec, mode), "valid authored fight starts")
			_expect(b.hp == 100 and b.turn == 0 and b.active_turns == 2,
				"canon armed start preserves full health")
			_expect(b.max_target_hp >= last_enemy_hp and b.enemy_attack >= last_enemy_attack,
				"enemy HP and attack escalate monotonically")
			last_enemy_hp = b.max_target_hp
			last_enemy_attack = b.enemy_attack
			_expect(not b.can_activate() and b.act("activate").is_empty() and b.turn == 0,
				"invalid activation does not consume turns")
			for i in 25:
				if b.finished():
					break
				b.act("strike")
				_expect(b.hp >= 0 and b.target_hp >= 0 and b.gauge in range(0, 101),
					"stats stay in valid ranges")
			_expect(b.finished() and b.success() and b.result == "victory",
				"every authored win is achievable on " + mode + " (" + str(spec.fighter) + ")")
			_expect(b.hp > 0 and b.target_hp == 0 and b.last_counter == 0,
				"no post-KO counter attack")
			var end_turn := b.turn
			_expect(b.act("strike").is_empty() and b.turn == end_turn, "terminal action ignored")
	# Full gauge and restart behavior.
	_expect(b.configure(_fight_spec("clover", 122, 8, false), "normal"), "restart")
	for i in 3:
		b.act("guard")
	_expect(b.gauge == 100 and b.turn == 3 and b.can_activate(), "guard fills personal gauge")
	b.act("activate")
	_expect(b.gauge == 0 and b.active_turns == 2 and b.turn == 4,
		"activate consumes gauge and leaves two turns")
	b.act("strike")
	_expect(b.last_damage == 28 and b.active_turns == 1, "Gram empowered strike reduced by Watchful once")
	b.act("strike")
	_expect(b.last_damage == 29 and b.active_turns == 0, "last powered turn remains powered")
	b.act("strike")
	_expect(b.last_damage == 14 and b.gauge == 25, "normal form returns and charges")
	# Must-win losses cannot silently advance, but a fresh config retries.
	var loss_spec := _fight_spec("calysta", 200, 100, false)
	_expect(b.configure(loss_spec), "hard loss fixture")
	b.act("strike")
	_expect(b.finished() and not b.success() and b.hp == 0 and b.result == "retry",
		"must-win KO requires retry")
	_expect(b.configure(loss_spec) and b.hp == b.max_hp and b.turn == 0 and not b.finished(),
		"retry resets battle without save write")
	# Warehouse scene's canon blackout is always reached after three moves
	# regardless of difficulty, and swords are not introduced prematurely.
	for mode in ["story", "normal", "hard", "nightmare"]:
		var warehouse := _fight_spec("clover", 125, 15, false)
		warehouse["outcome"] = "scripted_loss"
		warehouse["turns"] = 3
		warehouse["allow_blade"] = false
		_expect(b.configure(warehouse, mode), "scripted defeat starts")
		for i in 3:
			_expect(not b.finished() and not b.can_activate(), "scripted fight remains playable")
			b.act("strike" if i != 1 else "guard")
			_expect(b.gauge == 0 and b.active_turns == 0, "no Blade mode in claw-only canon scene")
		_expect(b.finished() and b.success() and b.result == "story_defeat" and b.turn == 3,
			"authored defeat concludes after three turns")
		_expect(b.hp == 0 and b.target_hp > 0, "canonical defeat cannot turn into victory")
	var nonkill := _fight_spec("clover", 1, 1, true)
	nonkill["outcome"] = "scripted_loss"
	nonkill["turns"] = 2
	_expect(b.configure(nonkill), "low HP edge")
	b.act("strike")
	_expect(b.target_hp == 1 and not b.finished(), "can't kill scripted-loss enemy early")
	b.act("strike")
	_expect(b.success() and b.result == "story_defeat", "scripted result unchanged")
	var survival := _fight_spec("calysta", 99, 9, false)
	survival["outcome"] = "survive"
	survival["turns"] = 2
	_expect(b.configure(survival), "survival fixture")
	b.act("guard")
	b.act("guard")
	_expect(b.finished() and b.success() and b.result == "survived" and b.hp > 0,
		"survival completes without forced defeat")
	_verify_authored_data(b)
	# Test the exact stage used by the campaign, not a mock drawing.
	var stage_spec := _fight_spec("clover", 92, 10, true)
	stage_spec["enemy_sprite"] = "calysta.png" # existing RGBA fixture
	stage_spec["enemy_faces_right"] = true
	_expect(b.configure(stage_spec), "stage fixture")
	b.act("strike")
	b.act("strike")
	_expect(b.active_turns == 0, "ability boost expires")
	var stage := Stage.new()
	stage.setup_story(b, Color("#ad94dc"), "strike", true,
		load("res://assets/blades/story/alley.webp"))
	stage.size = Vector2(684, 215)
	root.add_child(stage)
	await process_frame
	_expect(stage.name == "BladesStoryBattleStage" and stage.enemy_texture != null and
		stage.enemy_region.size.x > 0 and stage.scenery != null and stage.enemy_flipped,
		"story stage uses actual loaded opponent and location")
	_expect(stage.pose_texture(-1, 1.0).resource_path.ends_with("clover_blade.png"),
		"canon sword remains visible after temporary mechanical boost expires")
	stage.queue_free()
	await process_frame
	var alternate := _fight_spec("clover", 100, 10, false)
	alternate["allow_blade"] = false
	alternate["player_sprite"] = "calysta"
	alternate["player_action_atlas"] = "res://assets/blades/practice/calysta_action_atlas.png"
	_expect(b.configure(alternate), "alternate art fixture")
	stage = Stage.new()
	stage.setup_story(b, Color.WHITE, "")
	_expect(stage.pose_texture(-1, 1.0).resource_path.ends_with("calysta.png")
		and stage.pose_texture(1, 0.5).resource_path.ends_with("calysta_action_atlas.png"),
		"dynamic alternate idle and four-frame atlas are used")
	stage.free()
	alternate["player_sprite"] = "../story/alley.webp"
	alternate["player_action_atlas"] = "calysta.png" # dimensions do not match atlas
	_expect(b.configure(alternate), "invalid override fixture")
	stage = Stage.new()
	stage.setup_story(b, Color.WHITE, "")
	_expect(stage.pose_texture(-1, 1.0).resource_path.ends_with("clover.png")
		and stage.pose_texture(1, 0.5).resource_path.ends_with("clover_action_atlas.png"),
		"unsafe/mismatched alternate art silently retains default pose")
	stage.free()
	print("BLADES STORY BATTLE %s: all difficulties, retry, scripted defeat, survival, gauge, and stage." %
		("PASS" if errors == 0 else "FAIL"))
	quit(0 if errors == 0 else 1)
