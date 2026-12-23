extends SceneTree
## Uses real story indices and v28's shipped texture slots and dialogue panel.
const Game = preload("res://scenes/prototype_story_v29.tscn")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _frames() -> void:
	await process_frame
	await process_frame

func _run_view(size: Vector2i) -> void:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	var game := Game.instantiate()
	viewport.add_child(game)
	game.set("party_disable_disk_writes", true)
	game.call("_load_story_if_needed")
	var keys: Dictionary = game.get("arc_key_index")
	var events: Array = game.get("story_events")
	var examples := [
		["16/call_azazel/7", "sign_neutral", 0.77],
		["16/call_azazel/9", "sign_urgent", 0.70],
		["11/homestead_table/13", "sign_reassurance", 0.65],
		["16/call_azazel/5", "neutral", 0.0],
		["16/call_azazel/10", "sign_neutral", 0.77],
		["16/call_azazel/11", "neutral", 0.0],
	]
	for example in examples:
		var key: String = example[0]
		if example[1] == "sign_reassurance":
			for event in events:
				if str(event.get("speaker", "")) == "HANIEL [SIGNING]" and str(event.get("portrait_expression", "")) == "smile" and event.has("arc_key"):
					key = event["arc_key"]
					break
		_check(keys.has(key), "Story fixture exists: " + key)
		if not keys.has(key):
			continue
		game.set("story_mode", true)
		game.set("event_index", int(keys[key]))
		game.call("_show_event")
		await _frames()
		var portrait: TextureRect = game.get("portrait_right")
		var panel := (game.get("message") as Control).get_parent().get_parent() as Control
		_check(portrait.visible and portrait.texture != null, "%s Haniel shown at %s." % [key, size])
		if portrait.texture == null:
			continue
		_check(portrait.texture.resource_path.ends_with("/haniel/%s.webp" % example[1]),
			"%s used %s at %s (wanted %s)." % [key, portrait.texture.resource_path, size, example[1]])
		if float(example[2]) > 0.0:
			var rect := portrait.get_global_rect()
			var ts := portrait.texture.get_size()
			var scale_factor := minf(rect.size.x / ts.x, rect.size.y / ts.y)
			var art_h := ts.y * scale_factor
			var top := rect.get_center().y - art_h * 0.5
			var hands_bottom := top + art_h * float(example[2])
			var panel_top := panel.get_global_rect().position.y
			_check(hands_bottom + 4.0 <= panel_top,
				"%s hands bottom %.1f must clear actual dialogue panel %.1f at %s." % [key, hands_bottom, panel_top, size])
			print("%s %s: hands end %.1f, panel starts %.1f" % [size, example[1], hands_bottom, panel_top])
	viewport.free()

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use an isolated test save.")
		quit(1)
		return
	for size in [Vector2i(1280, 720), Vector2i(420, 780), Vector2i(740, 420), Vector2i(640, 360)]:
		await _run_view(size)
	if failures == 0:
		print("HANIEL SIGNING PASS: signed lines, thought/listening isolation, and hands clear of dialogue.")
	quit(int(failures > 0))
