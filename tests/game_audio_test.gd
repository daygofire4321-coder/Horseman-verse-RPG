extends SceneTree
## Creator-provided pack is optional in the public source tree. With it
## installed, exercise the real tracks and action sounds; without it, check
## the same UI and navigation preserve the silent/fallback path.
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Audio := preload("res://scripts/core/game_audio.gd")
const Cues := preload("res://scripts/core/combat_audio.gd")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
const Stage := preload("res://scripts/blades/practice_stage.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func _settle(seconds := .16) -> void:
	await create_timer(seconds, true).timeout

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(740,360)
	root.add_child(view)
	var game := Game.instantiate()
	view.add_child(game)
	await _settle()
	var director = game.get_node_or_null("BattleMusic")
	_check(director != null and director.music_players.size() == 2, "One music director owns two crossfade players")
	var sfx := AudioServer.get_bus_index(Cues.BUS)
	var music := Audio.music_bus()
	var pack := ResourceLoader.exists(Audio.PACK + "music/tournament.ogg", "AudioStream")
	_check(music != sfx and music != 0 and sfx != 0, "Music and effects are independent")
	game.find_child("TitleSettings",true,false).pressed.emit()
	await _settle()
	var slider := game.find_child("MusicVolumeSlider",true,false) as HSlider
	var fx_slider := game.find_child("EffectsVolumeSlider",true,false) as HSlider
	_check(slider != null and fx_slider != null and Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(slider.get_global_rect()), "Compact music settings fit")
	for shape in [Vector2i(650,320),Vector2i(360,640),Vector2i(1280,720)]:
		view.size = shape
		await _settle()
		var control := game.find_child("MusicVolumeSlider",true,false) as HSlider
		var back := game.find_child("EffectsVolumeBack",true,false) as Button
		_check(control != null and back != null and Rect2(Vector2.ZERO,Vector2(shape)).grow(2).encloses(control.get_global_rect()) and Rect2(Vector2.ZERO,Vector2(shape)).grow(2).encloses(back.get_global_rect()), "Music options fit "+str(shape))
	slider = game.find_child("MusicVolumeSlider",true,false) as HSlider
	var fx_db := AudioServer.get_bus_volume_db(sfx)
	slider.value = 0
	_check(AudioServer.is_bus_mute(music) and is_equal_approx(fx_db,AudioServer.get_bus_volume_db(sfx)), "Music mute does not affect SFX")
	slider.value = 31
	game.find_child("EffectsVolumeBack",true,false).pressed.emit()
	await _settle()
	_check(Audio.saved_percent() == 31 and not AudioServer.is_bus_mute(music), "Music slider persists")
	var progress := BladesSave.initial()
	progress.checkpoint = "chapter12_complete"
	progress.flags = {"grocery_store_resolved":true,"chapter12_complete":true}
	_check(BladesSave.write(progress), "Blades practice fixture")
	game.call("_open_campaign","blades")
	await _settle()
	var blades = game.find_child("BladesOpening",true,false)
	blades.call("_begin_practice","calysta")
	await _settle(.70)
	_check(director.music_key == "arena", "Practice selects separate arena track")
	var active: AudioStreamPlayer = director.music_players[director._music_slot]
	if pack:
		_check(active.stream is AudioStreamOggVorbis and active.playing and (active.stream as AudioStreamOggVorbis).loop, "Supplied Arena plays and loops")
	else:
		_check(active.stream == null and not active.playing, "Missing optional audio pack is silent")
	var same_slot: int = director._music_slot
	view.size = Vector2i(360,640)
	await _settle()
	_check(director._music_slot == same_slot, "Resize cannot restart music")
	blades.call("_practice_act","strike")
	await _settle(.48)
	var stage = blades.find_child("BladesPracticeStage",true,false)
	_check(stage != null and stage.move=="strike", "Real practice attack was accepted")
	# The actual impact cue is timed to the visual and owned by this stage.
	_check(stage.find_child("CombatSfx_impact",true,false) != null if pack else true, "Imported punch plays at visual contact")
	blades.call("leave_scene_for_menu")
	await _settle(.70)
	_check(director.music_key == "" and not director.music_players[0].playing and not director.music_players[1].playing, "Leaving battle fades and stops music")
	if pack:
		for key in Audio.MUSIC:
			var track := Audio.stream_for("music",str(key))
			_check(track != null and track.get_length()>10.0, "Supplied track resolves: "+str(key))
		for key in Audio.AMBIENCE:
			var ambient := Audio.stream_for("ambience",str(key))
			_check(ambient != null and ambient.get_length()>5.0, "Supplied ambience resolves: "+str(key))
	view.free()
	await _settle(.1)
	print("GAME AUDIO ", "PASS" if failures == 0 else "FAIL", " (pack installed: ",pack,")")
	quit(0 if failures==0 else 1)
