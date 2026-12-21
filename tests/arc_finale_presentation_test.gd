extends SceneTree

const Game := preload("res://scenes/prototype_story_v29.tscn")
const Save := preload("res://scripts/core/save_store.gd")
const Finale := preload("res://scripts/core/arc_finale_presentation.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const REDUCED := "paleverse/accessibility/reduced_motion"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)


func _show(game: Control, key: String) -> void:
	var index: int = game.arc_key_index.get(key, -1)
	_check(index >= 0, "Authored beat is present: " + key)
	if index < 0:
		return
	game.event_index = index
	game._show_event()
	await process_frame
	await process_frame


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	var save := Save.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 17, "permanent_check": true}
	_check(Save.write_save(save), "Seed existing clear on the real save format.")
	var bytes := FileAccess.get_file_as_string(Save.SAVE_PATH)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var game := Game.instantiate() as Control
	viewport.add_child(game)
	game._show_love_campaign()
	game._start_love_replay(16)
	await _show(game, Finale.TOWER_REACTION)
	var stage: Finale = game._arc_finale
	_check(stage != null and stage.wash.visible and not stage.tone.playing, "Softer tower vignette, with no added sound.")
	_check(game.portrait_left.texture.resource_path.ends_with("asmodeus/smile.webp"),
		"Asmodeus's reaction accompanies the authored silent laugh.")
	await _show(game, Finale.TOWER_SIGN)
	_check(game.speaker.text == "HANIEL [SIGNING]" and game.message.text == "Let’s go home." and
		game.portrait_right.texture.resource_path.ends_with("haniel/sign_relieved.webp"), "Canonical sign and both hands are preserved.")
	_check(game.action_row.get_child(0).disabled == false and stage.wash.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"No forced wait or input-blocking overlay.")
	game._skip_story_dialogue()
	_check(game._replay_part == 0 and not stage.wash.visible and not stage.tone.playing, "Skip leaves no effects behind.")

	viewport.size = Vector2i(740, 360)
	game._start_love_replay(17)
	await _show(game, "17/heaven_office_confrontation/16")
	_check(stage.tone.playing and stage.target_db > Finale.SILENT_DB and stage.tone.bus == Audio.BUS, "First clash starts a local effects-bus tone.")
	var loop := stage.tone.stream as AudioStreamWAV
	_check(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.loop_end == loop.mix_rate * 2,
		"Original room tone loops without an asset/service dependency.")
	await _show(game, "17/heaven_banquet_duel/11")
	await _show(game, "17/father_speaks/9")
	_check(stage.tone.playing and stage.target_db == -25.0, "Chamber tone drops below the battle.")
	await _show(game, Finale.FATHER_ENOUGH)
	_check(game.message.text == "Enough." and stage.target_db == Finale.SILENT_DB, "Father’s command cuts off the bed.")
	await create_timer(0.38).timeout
	_check(not stage.tone.playing, "Room tone really stops, not just a visual cue.")
	await _show(game, "17/father_speaks/12")
	await _show(game, Finale.FATHER_STANDS)
	_check(not stage.tone.playing and stage.wash.visible and not game.dialogue_portrait_layer.visible,
		"Father’s original full plate has a short silent reveal, not overlapping portraits.")
	_check(game.action_row.get_child(0).visible and viewport.get_visible_rect().has_point(
		game.action_row.get_child(0).get_global_rect().get_center()), "Landscape phone keeps Continue reachable.")
	await _show(game, "17/father_speaks/14")
	_check(not stage.wash.visible and not stage.tone.playing and game.portrait_left.texture.resource_path.ends_with("michael/stunned.webp"),
		"Michael’s existing reaction follows the silent reveal without lingering effects.")
	game._pause_exit()
	_check(stage.current_key == "" and not stage.tone.playing, "Exit Replay clears the finale controller.")

	var previous: Variant = ProjectSettings.get_setting(REDUCED, false)
	ProjectSettings.set_setting(REDUCED, true)
	game._start_love_replay(17)
	await _show(game, Finale.FATHER_STANDS)
	_check(not stage.wash.visible and not stage.tone.playing, "Reduced-motion play shows Father immediately and silently.")
	game._pause_exit()
	ProjectSettings.set_setting(REDUCED, previous)
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH) == bytes, "Presentation cannot change replay save bytes.")
	game.free()
	viewport.free()
	if failures == 0:
		print("ARC FINALE PASS: canonical tower sign, sound cut, silent reveal, immediate input, reduced motion, and replay isolation.")
	quit(0 if failures == 0 else 1)
