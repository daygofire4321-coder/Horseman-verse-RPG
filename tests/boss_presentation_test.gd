extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failed += 1
		push_error(detail)

func _layout() -> void:
	for _i in range(6):
		await process_frame

func _find(game: Node, name: String) -> Control:
	return game.get("frontend_body").find_child(name, true, false) as Control

func _tap(view: SubViewport, target: Control) -> void:
	var pos := target.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = pos
		event.global_position = pos
		view.push_input(event, true)

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(420, 780)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var save := Save.new_save()
	save["campaigns"] = {"love_beyond": {"opening_parts_completed": 16,
		"party": {"active": ["asmodeus", "haniel", "alric"]}}}
	game.set("save_data", save)
	game.call("_party_battle_start", "forest_clearing")
	var engine: Variant = game.get("party_battle")
	engine.enemies = [{"id": "cliffside_wyvern", "name": "Cliffside Wyvern", "hp": 900, "max_hp": 900,
		"ai_damage": 20, "boss_rule": "wyvern_dive", "boss_phase": "marked", "boss_target_slot": 0}]
	game.call("_party_battle_draw")
	for dimensions in [Vector2i(360, 640), Vector2i(420, 780), Vector2i(818, 320), Vector2i(1280, 720)]:
		view.size = dimensions
		await _layout()
		var screen := Rect2(Vector2.ZERO, Vector2(dimensions)).grow(2)
		var stage := _find(game, "BattlefieldStage")
		var boss := _find(game, "EnemyBattler_0")
		var ally := _find(game, "AllyBattler_0")
		var hud := _find(game, "EnemyOverhead_0")
		var notice := _find(game, "BossRuleNotice") as Label
		var sprite := _find(game, "BattlerSprite_cliffside_wyvern") as TextureRect
		_check(sprite != null and sprite.texture != null and sprite.texture.resource_path.ends_with("wyvern_windup.webp") and sprite.flip_h,
			"Large sprite uses the facing and distinct marked frame at %s" % dimensions)
		_check(boss.get_global_rect().size.x > ally.get_global_rect().size.x * 1.27, "Wyvern is larger than an ally at %s" % dimensions)
		_check(screen.encloses(boss.get_global_rect()) and boss.get_global_rect().position.x >= stage.get_global_rect().get_center().x,
			"Wyvern fits on its own side at %s" % dimensions)
		var frame := boss.get_global_rect()
		var pixels := sprite.texture.get_image()
		if pixels.is_compressed():
			pixels.decompress()
		var native := sprite.texture.get_size()
		var scale_to_fit := minf(frame.size.x / native.x, frame.size.y / native.y)
		var painted_top := frame.position.y + (frame.size.y - native.y * scale_to_fit) * 0.5 \
			+ float(pixels.get_used_rect().position.y) * scale_to_fit
		var head_gap := painted_top - hud.get_global_rect().end.y
		_check(head_gap >= -2.0 and head_gap <= 17.0, "Overhead HP sits just above visible wing art, not transparent padding")
		_check(notice != null and screen.encloses(notice.get_global_rect()) and notice.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"A visible nonblocking hint survives rotation")
		for id in ["CombatTab_attack", "CombatTab_guard", "CombatTab_skills", "CombatOpenLog"]:
			var item := _find(game, id)
			_check(item != null and screen.encloses(item.get_global_rect()), "%s remains reachable at %s" % [id, dimensions])
	engine.enemies[0]["boss_phase"] = "grounded"
	game.call("_party_battle_draw")
	await _layout()
	var floor_pose := _find(game, "BattlerSprite_cliffside_wyvern") as TextureRect
	_check(is_instance_valid(floor_pose) and floor_pose.texture != null and floor_pose.texture.resource_path.ends_with("wyvern_grounded.webp"), "Grounded case has separate visible art")
	var old_hp: int = engine.enemies[0]["hp"]
	var attack: String = ""
	for move in engine.current_moves():
		if str(move.get("kind", "")) == "damage":
			attack = str(move["id"])
			break
	game.call("_party_battle_pick_target", attack)
	await _layout()
	var target := _find(game, "EnemyBattler_0")
	if target != null:
		_tap(view, target)
		await _layout()
		_check(int(engine.enemies[0]["hp"]) < old_hp, "Real pointer can select the large wyvern")
	if failed == 0:
		print("BOSS PRESENTATION PASS: distinct poses, large target, readable cue, rotation, no-scroll commands.")
	quit(int(failed > 0))
