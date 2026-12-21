extends Node
## Presentation only. These cues are rebuilt from the authored event key,
## so replay, resume and skip all land on the same visual/audio beat.
const CombatAudio := preload("res://scripts/core/combat_audio.gd")
const TOWER_REACTION := "16/tower_standoff/25"
const TOWER_SIGN := "16/tower_standoff/26"
const FATHER_ENOUGH := "17/father_speaks/10"
const FATHER_STANDS := "17/father_speaks/13"
const SILENT_DB := -64.0

var tone: AudioStreamPlayer
var wash: TextureRect
var volume_tween: Tween
var wash_tween: Tween
var current_key := ""
var target_db := SILENT_DB


func setup(scene_plate: Control) -> void:
	name = "ArcFinalePresentation"
	tone = AudioStreamPlayer.new()
	tone.name = "HeavenRoomTone"
	# The existing Effects control also covers environmental cues. No
	# project-wide audio setting or bus volume is changed by the finale.
	CombatAudio.ensure_effects_bus()
	tone.bus = CombatAudio.BUS
	tone.volume_db = SILENT_DB
	add_child(tone)
	wash = TextureRect.new()
	wash.name = "ArcFinaleVignette"
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.show_behind_parent = false
	var holder := scene_plate.get_parent()
	holder.add_child(wash)
	holder.move_child(wash, scene_plate.get_index() + 1)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.hide()


static func _loop() -> AudioStreamWAV:
	# Two seamless seconds of restrained air/room resonance, not a music
	# track. Half-integral frequencies land at the same phase at both ends.
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 16000
	var frames := sample.mix_rate * 2
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in frames:
		var t := float(i) / float(sample.mix_rate)
		var air := sin(t * TAU * 54.5) * 0.105 + sin(t * TAU * 83.0) * 0.050
		air += sin(t * TAU * 133.5 + 0.6) * (0.025 + 0.015 * cos(t * TAU * 1.5))
		air += sin(t * TAU * 201.5 - 0.9) * 0.023 + sin(t * TAU * 232.0) * 0.015
		bytes.encode_s16(i * 2, roundi(air * 32767.0))
	sample.data = bytes
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_begin = 0
	sample.loop_end = frames
	return sample


static func room_level(key: String) -> float:
	if key.begins_with("17/heaven_bridge_duel/") or key.begins_with("17/heaven_banquet_duel/"):
		return -13.0
	var cut := key.get_slice("/", 2)
	if not cut.is_valid_int():
		return SILENT_DB
	var line := int(cut)
	if key.begins_with("17/heaven_office_confrontation/") and line >= 16:
		return -13.0
	if key.begins_with("17/heaven_father_rises/"):
		return -23.0
	if key.begins_with("17/father_speaks/") and line < 10:
		return -25.0
	return SILENT_DB


func show_beat(key: String, reduced_motion: bool) -> void:
	if current_key == key:
		return
	var carry_tower_wash := current_key == TOWER_REACTION and key == TOWER_SIGN
	current_key = key
	var db := room_level(key)
	if db > SILENT_DB:
		if not tone.playing:
			if tone.stream == null:
				tone.stream = _loop()
			tone.volume_db = SILENT_DB
			tone.play()
		if target_db != db:
			_fade_tone(db, 0.45)
	elif key == FATHER_ENOUGH and tone.playing:
		_fade_tone(SILENT_DB, 0.26)
	else:
		_stop_audio()
	if carry_tower_wash:
		return
	if is_instance_valid(wash_tween):
		wash_tween.kill()
	wash.hide()
	match key:
		TOWER_REACTION, TOWER_SIGN:
			_shade(Color("#36253d"), 0.54, 0.86 if not reduced_motion else 0.0, true)
		FATHER_STANDS:
			if not reduced_motion:
				_shade(Color("#11182d"), 0.69, 0.82, false)


func _fade_tone(db: float, seconds: float) -> void:
	if is_instance_valid(volume_tween):
		volume_tween.kill()
	target_db = db
	volume_tween = create_tween()
	volume_tween.tween_property(tone, "volume_db", db, seconds).set_trans(Tween.TRANS_SINE)
	if db == SILENT_DB:
		volume_tween.tween_callback(tone.stop)


func _stop_audio() -> void:
	if is_instance_valid(volume_tween):
		volume_tween.kill()
	target_db = SILENT_DB
	tone.stop()
	tone.volume_db = SILENT_DB


func _shade(tint: Color, strength: float, seconds: float, held: bool) -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.49, 1.0])
	grad.colors = PackedColorArray([Color(tint, 0.0), Color(tint, 0.06), Color(tint, strength)])
	var image := GradientTexture2D.new()
	image.gradient = grad
	image.width = 96
	image.height = 96
	image.fill = GradientTexture2D.FILL_RADIAL
	image.fill_from = Vector2(0.5, 0.5)
	image.fill_to = Vector2(1.0, 1.0)
	wash.texture = image
	wash.modulate.a = 0.15 if held and seconds > 0.0 else 1.0
	wash.show()
	if seconds > 0.0:
		wash_tween = create_tween()
		wash_tween.tween_property(wash, "modulate:a", 1.0 if held else 0.0, seconds).set_trans(Tween.TRANS_SINE)
		if not held:
			wash_tween.tween_callback(wash.hide)


func clear() -> void:
	if current_key == "":
		return
	current_key = ""
	_stop_audio()
	if is_instance_valid(wash_tween):
		wash_tween.kill()
	wash.hide()
