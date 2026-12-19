extends SceneTree
const Game = preload("res://scenes/prototype_story_v29.tscn")
const Save = preload("res://scripts/core/save_store.gd")
const IDS := ["wild_boar", "gray_wolf", "forest_lynx"]
const ART := "res://assets/love_beyond/pixel_battles/"
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		fails += 1

func _frames() -> void:
	await process_frame
	await process_frame

func _exercise(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {
		"opening_parts_completed": 16, "party": {"active": ["asmodeus", "haniel", "alric"]},
	}}
	game.set("save_data", fixture)
	game.call("_show_love_adventure")
	await _frames()
	var frontend: Node = game.get("frontend_body")
	var road := frontend.find_child("LoveForestRoad", true, false) as Button
	_check(road != null, "Forest Road is reachable from Adventure")
	if road != null:
		road.pressed.emit()
	await _frames()
	for child in frontend.find_children("*", "Button", true, false):
		if child.text == "WALK WITH ASMODEUS":
			child.pressed.emit()
			break
	await _frames()
	var engine: RefCounted = game.get("interlude_engine")
	_check(engine != null, "Enter Forest Road")
	if engine == null:
		view.free()
		return
	var all_prey: Array = engine.call("hunt_pool")
	for id in IDS:
		_check(all_prey.has(id), id + " appears in the actual Forest Road hunting pool")
		engine.get("profile")["hunting_pool"] = [id]
		var hunt := frontend.find_child("Daily_Hunt", true, false) as Button
		_check(hunt != null and not hunt.disabled, "Hunt control is enabled")
		if hunt != null and not hunt.disabled:
			hunt.pressed.emit()
			await _frames()
			_check(bool(game.get("hunt_mode")), "Hunt started")
			var sprite := game.get("enemy_sprite") as TextureRect
			var fallback := game.get("enemy_placeholder") as Label
			_check(sprite != null and sprite.visible and sprite.texture != null and sprite.texture.resource_path == ART + id + ".png", id + " loads in the current hunt scene")
			_check(fallback != null and not fallback.visible, id + " no longer shows the fallback text")
			game.call("_retreat_balanced_hunt")
			await _frames()
	engine.get("profile")["hunting_pool"] = all_prey
	game.call("_take_interlude_action", "explore")
	await _frames()
	game.call("_show_adventure_story", int(game.get("field_visit")), "cornered_beast")
	await _frames()
	var fight := frontend.find_child("AdventureChoice_fight", true, false) as Button
	_check(fight != null and not fight.disabled, "A Cornered Beast offers the live wolf encounter")
	if fight != null and not fight.disabled:
		fight.pressed.emit()
		await _frames()
		var wolf := frontend.find_child("BattlerSprite_gray_wolf", true, false) as TextureRect
		_check(wolf != null and wolf.visible and wolf.texture != null and wolf.texture.resource_path == ART + "gray_wolf.png", "A Cornered Beast renders the wolf instead of a fallback")
	view.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for size in [Vector2i(1280, 720), Vector2i(420, 780), Vector2i(740, 420)]:
		await _exercise(size)
	if fails == 0:
		print("WILDLIFE ART PASS: all Forest Road hunts and the Cornered Beast party battle load their mapped sprites at desktop, portrait, and landscape sizes.")
	quit(1 if fails else 0)
