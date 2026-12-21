extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const Save := preload("res://scripts/core/save_store.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _find(game: Node, id: String) -> Node:
	return game.get("frontend_body").find_child(id, true, false)


func _sound(game: Node, id: String, limit: int) -> AudioStreamPlayer:
	var until := Time.get_ticks_msec() + limit
	while Time.get_ticks_msec() < until:
		var player := _find(game, "CombatSfx_" + id) as AudioStreamPlayer
		if player != null:
			return player
		await process_frame
	return null


func _run() -> void:
	_expect(CombatAudio.cue_file("ricochet") == "stone" and CombatAudio.cue_file("ricochet", true) == "bounce",
		"Ricochet’s two hits use different audio.")
	var samples: Array = CombatAudio.FILES.values()
	samples.append("bounce")
	for id in samples:
		var sound := load(CombatAudio.ROOT + id + ".wav") as AudioStreamWAV
		_expect(sound != null and sound.get_length() > 0.15 and sound.get_length() <= 0.45,
			"%s should load as a short baked audio clip." % id)
	var view := SubViewport.new()
	view.size = Vector2i(420, 780)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	var original_master := AudioServer.get_bus_volume_db(0)
	var open := game.find_child("OpenPauseMenu", true, false) as Button
	if open == null:
		_expect(false, "Audio settings must be accessible from the live campaign title.")
		view.free()
		quit(1)
		return
	open.pressed.emit()
	var options := game.find_child("PauseOptions", true, false) as Button
	if options == null:
		_expect(false, "Pause needs a visible Options route.")
		view.free()
		quit(1)
		return
	options.pressed.emit()
	var slider := game.find_child("EffectsVolumeSlider", true, false) as HSlider
	var back := game.find_child("EffectsVolumeBack", true, false) as Button
	var preview := game.find_child("EffectsVolumePreview", true, false) as Button
	if slider == null or back == null or preview == null:
		_expect(false, "Audio settings controls are missing.")
		view.free()
		quit(1)
		return
	var bus := AudioServer.get_bus_index(CombatAudio.BUS)
	slider.value = 0
	preview.pressed.emit()
	_expect(AudioServer.is_bus_mute(bus) and game.find_child("CombatSfx_ice", true, false) == null, "Zero volume fully mutes the preview.")
	slider.value = 42
	preview.pressed.emit()
	var preview_sound := game.find_child("CombatSfx_ice", true, false) as AudioStreamPlayer
	_expect(preview_sound != null and preview_sound.bus == CombatAudio.BUS, "Black Ice preview uses the dedicated SFX bus.")
	_expect(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.42)) and is_equal_approx(AudioServer.get_bus_volume_db(0), original_master),
		"Effects adjustment must not touch the master mix.")
	back.pressed.emit()
	(game.find_child("PauseResume", true, false) as Button).pressed.emit()
	_expect(CombatAudio.saved_percent() == 42, "Settings persist separately from campaign saves.")
	var fixture := Save.new_save()
	fixture["campaigns"]["love_beyond"] = {"opening_parts_completed": 17,
		"party": {"active": ["joren", "haniel", "asmodeus"]},
		"training": {"joren": {"points": 0, "learned": ["sling_quick_shot", "ricochet"]}}}
	game.set("save_data", fixture)
	game.set("party_disable_disk_writes", true)
	game.call("_enter_homestead", "haniel")
	game.call("_party_battle_start", "cliffside_alley")
	var fight: RefCounted = game.get("party_battle")
	var hp := int(fight.enemies[1]["hp"])
	game.call("_party_battle_use", "ricochet", 0)
	_expect(int(fight.enemies[1]["hp"]) == hp - 7, "An animation and its sound cannot delay actual damage.")
	_expect(_find(game, "CombatSfx_stone") == null, "Sling audio must not start before the projectile arrives.")
	var first := await _sound(game, "stone", 850)
	_expect(first != null and _find(game, "CombatSfx_bounce") == null, "First impact clicks before the bounce.")
	var second := await _sound(game, "bounce", 850)
	_expect(second != null, "Ricochet plays its second tick at the second impact.")
	game.call("_show_menu")
	await process_frame
	await process_frame
	_expect(not is_instance_valid(first) and not is_instance_valid(second), "Leaving battle cleans up the sounds and their pending effects.")
	# Give the headless audio mixer a buffer to retire detached playback.
	await create_timer(0.45).timeout
	view.free()
	if failures == 0:
		print("Combat audio: PASS (baked cues, two hit timings, volume isolation, mute, persistence and clean exit).")
	quit(0 if failures == 0 else 1)
