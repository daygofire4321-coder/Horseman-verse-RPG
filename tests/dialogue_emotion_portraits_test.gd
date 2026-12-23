extends SceneTree
## Exercise the actual story renderer, not just the portrait catalog.
const Game := preload("res://scenes/prototype_story_v29.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _visit(game: Control, dim: Vector2i, index: int, speaker_id: String, expression: String) -> void:
	game.set("story_mode", true)
	game.set("event_index", index)
	game.call("_show_event")
	for _frame in range(4):
		await process_frame
	var found: TextureRect
	for slot in ["portrait_left", "portrait_right"]:
		var view: TextureRect = game.get(slot)
		if view.visible and view.texture != null and view.texture.resource_path.ends_with("/%s/%s.webp" % [speaker_id, expression]):
			found = view
			break
	_check(found != null, "%s/%s is visible on its authored line at %s" % [speaker_id, expression, dim])
	if found != null and expression in ["sign_sad", "sign_relieved"]:
		_check(bool(found.get_meta("signing_fit", false)), "Expressive signing retains the hand-clearance layout")
		var rect := found.get_global_rect()
		var texture_size := found.texture.get_size()
		var scaled_h := texture_size.y * minf(rect.size.x / texture_size.x, rect.size.y / texture_size.y)
		# Both hands remain above 80% from the top in the approved cutout.
		var hands_end := rect.get_center().y + 0.30 * scaled_h
		var panel: Control = (game.get("message") as Control).get_parent().get_parent()
		_check(hands_end + 8.0 <= panel.get_global_rect().position.y, "Signing hands clear dialogue at %s" % dim)

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var poses := {
		"Oi, Asmodeus": ["joren", "neutral"],
		"Please don’t tell Alric": ["joren", "vulnerable"],
		"I hope he feels better": ["toren", "concerned"],
		"Happy now?": ["asmodeus", "pained"],
		"Let’s go home.": ["haniel", "sign_relieved"],
		"Yes… Father.": ["michael", "stunned"]
	}
	for dim in [Vector2i(360, 640), Vector2i(740, 420), Vector2i(1280, 720)]:
		var view := SubViewport.new()
		view.size = dim
		root.add_child(view)
		var game := Game.instantiate()
		view.add_child(game)
		game.set("party_disable_disk_writes", true)
		game.call("_load_story_if_needed")
		var events: Array = game.get("story_events")
		var seen := {}
		for i in range(events.size()):
			var beat: Dictionary = events[i]
			if str(beat.get("speaker", "")) == "HANIEL [SIGNING]" and str(beat.get("portrait_expression", "")) == "sad" and not seen.has("sign_sad"):
				await _visit(game, dim, i, "haniel", "sign_sad")
				seen["sign_sad"] = true
			for opening in poses:
				if str(beat.get("text", "")).begins_with(opening) and not seen.has(opening):
					await _visit(game, dim, i, poses[opening][0], poses[opening][1])
					seen[opening] = true
		_check(seen.size() == poses.size() + 1, "All authored emotion fixtures found")
		_check(str(game.call("_portrait_default", "joren")) == "sheepish", "Existing sheepish default is preserved")
		view.free()
	if failures == 0:
		print("DIALOGUE EMOTIONS PASS: both portrait batches, signing clearance, and retained original defaults.")
	quit(int(failures > 0))
