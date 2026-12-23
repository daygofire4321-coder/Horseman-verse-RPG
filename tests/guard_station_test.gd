extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _frames() -> void:
	for i in range(4):
		await process_frame

func _node(game: Node, id: String) -> Control:
	return game.get("frontend_body").find_child(id, true, false) as Control

func _tap(view: SubViewport, control: Button) -> void:
	_check(control != null and control.is_visible_in_tree() and not control.disabled, "Clickable station control")
	if control == null or control.disabled:
		return
	var point := control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		view.push_input(event, true)

func _test(size: Vector2i) -> void:
	var view := SubViewport.new()
	view.size = size
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	game.set("party_disable_disk_writes", true)
	var fixture := Save.new_save()
	fixture["campaigns"] = {"love_beyond": {"opening_parts_completed": 17,
		"economy": {"gold": 100}, "secret_subchapters": {"militia_gate": {"cleared": true, "rewarded": false}}}}
	game.set("save_data", fixture)
	game.set("selected_campaign", "love_beyond")
	# Existing replay-only or live victory records open the station immediately, without migration.
	game.call("_show_love_adventure")
	await _frames()
	(_node(game, "LoveMarket") as Button).pressed.emit()
	await _frames()
	var town_button := _node(game, "TownGuardStation") as Button
	_check(town_button != null and not town_button.disabled, "Existing saved victory opens guard station")
	var before: Dictionary = game.get("save_data").duplicate(true)
	_tap(view, town_button)
	await _frames()
	var panel := _node(game, "MarketCatalogView")
	_check(panel != null and panel.get("model").mode == "station", "Dedicated quest station opens")
	_check(_node(game, "BountyQuietDeaths") != null, "One authored bounty appears")
	_check(panel.find_children("*", "Button", true, false).size() == 2, "Only one bounty and return; no future quests exist")
	var art := _node(game, "TownIllustration") as TextureRect
	_check(art != null and art.texture != null and art.texture.resource_path.ends_with("cliffside_guard_station.webp"), "Station uses its own people-free background")
	var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1)
	_check(bounds.encloses(art.get_global_rect()) and bounds.encloses(_node(game, "MarketBack").get_global_rect()), "Station art and return fit on screen")
	_tap(view, _node(game, "MarketBack") as Button)
	await _frames()
	_check(_node(game, "TownGuardStation") != null, "Back returns to Cliffside")
	_check(game.get("save_data") == before, "Visiting the station changes no campaign data")
	game.get("save_data").campaigns.love_beyond.secret_subchapters.militia_gate.cleared = false
	game.call("_market_menu")
	await _frames()
	_check((_node(game, "TownGuardStation") as Button).disabled, "Loss/discovery alone leaves station locked")
	game.call("_open_guard_station")
	_check(str(_node(game, "MarketCatalogView").get("model").mode) == "market", "Direct call cannot bypass gate")
	view.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	for shape in [Vector2i(1280,720), Vector2i(360,740), Vector2i(740,360), Vector2i(420,380)]:
		await _test(shape)
	if failures == 0:
		print("GUARD STATION PASS: victory gate, direct-call guard, first bounty board, art and return on desktop/mobile.")
	quit(0 if failures == 0 else 1)
