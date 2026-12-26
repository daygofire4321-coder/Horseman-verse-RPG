extends Control
## Read-only replay of a Bond turn already resolved by the combat engine.
signal closed

const SpriteFacing := preload("res://scripts/core/sprite_facing.gd")
const Choreography := preload("res://scripts/core/bond_choreography.gd")
const Spectacle := preload("res://scripts/core/bond_spectacle.gd")
const Audio := preload("res://scripts/core/combat_audio.gd")
const VnArchive := preload("res://scripts/core/vn_archive.gd")
var _vn_shown_art := {}
const CUTINS := "res://assets/love_beyond/bond_cutins/"
const NEW_ART := "res://assets/love_beyond/bond_cinematics/"
const POSES := "res://assets/love_beyond/pixel_battles/actions/"
const LENGTH := 5.28
const ACCESSIBLE_LENGTH := 2.12
const CLEAVER_HITS := [1.22, 1.66, 2.08, 2.50, 2.86, 3.22]
const TIMING := {
	"eclipse_heaven_hell": [0.23, 0.59, 0.86, 2.22, 2.76],
	"infernal_conspiracy": [0.51, 0.19, 2.18, 0.98, 2.78],
	"judgment_and_mercy": [0.71, 0.22, 2.24, 0.89, 2.73],
	"like_father_like_son": [0.18, 0.75, 0.84, 2.09, 2.60],
	"twin_cleavers_hell": [0.20, 0.37, 1.22, 1.66, 3.22],
	"guardian_of_the_heavens": [0.36, 0.21, 2.28, 2.45, 3.02],
}
const ORIGINAL_TIMING := {
	"eclipse_heaven_hell": [0.16, 0.43, 0.44, 1.36, 1.66],
	"infernal_conspiracy": [0.31, 0.15, 1.29, 0.46, 1.75],
	"judgment_and_mercy": [0.34, 0.16, 1.44, 0.47, 1.83],
	"like_father_like_son": [0.18, 0.56, 0.47, 1.39, 1.67],
	"twin_cleavers_hell": [0.20, 0.37, 1.22, 1.66, 3.22],
	"guardian_of_the_heavens": [0.36, 0.21, 2.28, 2.45, 3.02],
}
const STYLES := {
	"eclipse_heaven_hell": ["eclipse", Color("#6bbdff"), Color("#fff1b4"), "ice", "arrow"],
	"infernal_conspiracy": ["infernal", Color("#e43868"), Color("#ffad63"), "smoke", "ember"],
	"judgment_and_mercy": ["judgment", Color("#ac83ff"), Color("#c9ffe5"), "gravity", "scythe"],
	"like_father_like_son": ["father", Color("#be9072"), Color("#ffcd96"), "sling", "hammer"],
	"twin_cleavers_hell": ["twin", Color("#85b8ff"), Color("#ff7047"), "ice", "scythe"],
	"guardian_of_the_heavens": ["guardian", Color("#8ac9ff"), Color("#ffe5a0"), "arrow", "ward"],
}
const PACK_BOND_CUES := {
	"eclipse": ["ice_ward", "magic_launch", "ice_impact", "magic_light"],
	"infernal": ["magic_burst", "fire", "bond_boom", "fire_short"],
	"judgment": ["gravity", "sword_slash", "deep_hit", "heal"],
	"father": ["windup", "impact", "heavy_hit", "wood"],
	"twin": ["ice", "sword_slash", "bond_boom", "ice_impact"],
	"guardian": ["dragon_wing", "dragon_breath", "magic_light", "heal"],
}
const BEAT_CAPTIONS := {
	"eclipse": ["BLACK ICE", "ANGELIC ARROW", "ECLIPSE"],
	"infernal": ["THE SEAL", "HELLFIRE", "CONSPIRACY"],
	"judgment": ["GRAVITY", "ARROW & SCYTHE", "MERCY"],
	"father": ["JOREN’S SETUP", "ALRIC’S SWING", "THE FOLLOW-THROUGH"],
	"twin": ["FORGE BLACK ICE", "DUAL CLEAVER BARRAGE", "INFERNAL CROSSCUT"],
	"guardian": ["CALL THE WYVERN", "RADIANT ARROW & DIVE", "GUARDIAN’S LIGHT"],
}
var artwork: Texture2D
var art_beats: Array[Texture2D] = []
var fx: Array[Texture2D] = []
var lead: Texture2D
var partner: Texture2D
var backdrop: Texture2D
var foes: Array = []
var foe_falls: Array = []
var name_plate: Label
var eyebrow: Label
var summary: Label
var skip: Button
var timer: Tween
var elapsed := 0.0
var technique := ""
var key := ""
var palette: Array
var closing := false
var reduced_motion := false
var timing: Array
var voices := {}
var pose_frames: Array[Dictionary] = [{}, {}]


func show_bond(definition: Dictionary, visuals: Dictionary, effects: Dictionary) -> void:
	reduced_motion = bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion", false))
	technique = str(definition.get("animation", definition.get("id", "")))
	if not STYLES.has(technique):
		technique = "eclipse_heaven_hell"
	palette = STYLES[technique]
	key = palette[0]
	timing = TIMING[technique]
	var roles: Array = definition.get("partners", [])
	for slot in range(mini(2, roles.size())):
		var actor := str(roles[slot])
		for pose in ["idle_base", "windup", "attack", "idle_alt", "guard", "hellfire_attack", "hellfire_windup", "healing_attack", "healing_windup", "cleaver_ready", "cleaver_slash", "cleaver_reverse", "cleaver_finish"]:
			pose_frames[slot][pose] = _texture(POSES + actor + "_" + pose)
	if key == "guardian":
		var dragon := "res://assets/love_beyond/pixel_battles/bosses/"
		pose_frames[1]["idle_base"] = _texture(dragon+"wyvern_idle")
		pose_frames[1]["windup"] = _texture(dragon+"wyvern_windup")
		pose_frames[1]["attack"] = _texture(dragon+"wyvern_windup")
		pose_frames[1]["idle_alt"] = _texture(dragon+"wyvern_grounded")
		pose_frames[1]["recover"] = _texture("res://assets/love_beyond/pixel_battles/motion/enemy_cliffside_wyvern_recover")
		for pose in ["idle_base","idle_alt","windup","attack","recover","guard"]:
			var texture := _texture(POSES+"household_wyvern_"+pose)
			if texture != null: pose_frames[1][pose]=texture
	artwork = _texture(CUTINS + technique)
	_load_stage_art()
	for cue in ["windup", "launch", "impact", "tail"]:
		var path: String = NEW_ART + "audio/" + key + "_" + str(cue) + ".ogg"
		if ResourceLoader.exists(path, "AudioStream"):
			voices[cue] = load(path)
	lead = visuals.get("lead")
	partner = visuals.get("partner")
	foes = visuals.get("foes", [])
	foe_falls = visuals.get("foe_falls", [])
	backdrop = visuals.get("backdrop")
	name = "BondCinematic"
	z_index = 80
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eyebrow = _title("BondCinematicBeat", "BOND ULTIMATE", Color("#f8d391"))
	name_plate = _title("BondCinematicTitle", str(definition.get("name", "Bond Ultimate")), Color("#fff4e3"))
	summary = _title("BondActualResults", _summary(effects), Color("#fff4e3"))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.hide()
	skip = Button.new()
	skip.name = "SkipBondAnimation"
	skip.text = "Skip animation"
	skip.pressed.connect(_finish)
	add_child(skip)
	skip.grab_focus()
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	timer = create_tween()
	timer.tween_method(_advance, 0.0, LENGTH, ACCESSIBLE_LENGTH if reduced_motion else LENGTH)
	timer.tween_callback(_finish)
	if not reduced_motion:
		_sound("windup", str(palette[3]), 0.9)


func _texture(stem: String) -> Texture2D:
	for ext in [".webp", ".png"]:
		var path: String = stem + str(ext)
		if ResourceLoader.exists(path, "Texture2D"):
			return load(path) as Texture2D
	return null


func _load_stage_art() -> void:
	var stage_dir := NEW_ART + key + "_"
	for beat in ["windup", "converge" if key in ["eclipse", "judgment"] else "strike", "impact"]:
		var texture := _texture(stage_dir + beat)
		art_beats.append(texture if texture != null else artwork)
	var recovery := _texture(stage_dir + "recovery")
	if recovery != null:
		art_beats.append(recovery)
	for i in range(1, 13):
		var effect := _texture(stage_dir + "fx_%02d" % i)
		if effect == null:
			break
		fx.append(effect)
	if fx.is_empty():
		var shape := "collision" if key == "eclipse" else ("vortex" if key == "judgment" else "overlay")
		var effect := _texture(stage_dir + shape)
		if effect != null:
			fx.append(effect)


func _title(node_name: String, value: String, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#13101d"))
	label.add_theme_constant_override("outline_size", 5)
	add_child(label)
	return label


func _ui_scale() -> float:
	var window := get_viewport() as Window
	if window == null or window.content_scale_size.x <= 0 or window.content_scale_size.y <= 0:
		return 1.0
	var window_scale := Vector2(window.size) / Vector2(window.content_scale_size)
	return 1.0 / clampf(minf(window_scale.x, window_scale.y), 0.25, 1.0)


func _fit() -> void:
	if not is_instance_valid(skip):
		return
	var ui := _ui_scale()
	var extent := size / ui
	var compact := extent.y <= 440.0 or extent.x <= 620.0
	var pad := 8.0 if compact else 16.0
	var touch := Vector2(125, 44) * ui
	skip.custom_minimum_size = touch
	skip.add_theme_font_size_override("font_size", roundi(14.0 * ui))
	skip.position = Vector2(maxf(0.0, size.x - touch.x - (pad + 56.0) * ui), pad * ui)
	skip.size = touch
	eyebrow.position = Vector2(8.0, 52.0 if compact else 14.0) * ui
	eyebrow.size = Vector2(size.x - 16.0 * ui, 19.0 * ui)
	eyebrow.add_theme_font_size_override("font_size", roundi((11.0 if compact else 14.0) * ui))
	name_plate.position = Vector2(10.0, 70.0 if compact else 35.0) * ui
	name_plate.size = Vector2(size.x - 20.0 * ui, (32.0 if compact else 55.0) * ui)
	name_plate.add_theme_font_size_override("font_size", roundi((18.0 if compact else 31.0) * ui))
	summary.position = Vector2(12.0 * ui, size.y - (54.0 if compact else 65.0) * ui)
	summary.size = Vector2(size.x - 24.0 * ui, (50.0 if compact else 60.0) * ui)
	summary.add_theme_font_size_override("font_size", roundi((13.0 if compact else 18.0) * ui))
	queue_redraw()


func _summary(effects: Dictionary) -> String:
	var entries: Array[String] = []
	for group in ["enemy", "ally"]:
		var changes: Variant = effects.get(group + "_deltas", {})
		var labels: Array = effects.get(group + "_labels", [])
		if changes is Dictionary:
			for key_idx in changes:
				var change := int(changes[key_idx])
				var idx := int(key_idx)
				if change != 0 and idx >= 0 and idx < labels.size():
					entries.append("%s %+d HP" % [labels[idx], change])
		elif changes is Array:
			for idx in range(mini(changes.size(), labels.size())):
				var change := int(changes[idx])
				if change != 0:
					entries.append("%s %+d HP" % [labels[idx], change])
	return "  •  ".join(entries)


func _sound(cue: String, fallback: String, pitch: float) -> void:
	var beat := ["windup", "launch", "impact", "tail"].find(cue)
	var choices: Array = PACK_BOND_CUES.get(key, [])
	if beat >= 0 and beat < choices.size():
		var clip := str(choices[beat])
		if ResourceLoader.exists(Audio.PACK + clip + ".ogg", "AudioStream"):
			Audio.play_named(self, clip, "", pitch, -2.5 if cue == "impact" else -5.0)
			if cue == "impact" and key in ["eclipse", "guardian"]:
				Audio.play_named(self, "bond_boom", "", .92, -9.0)
			return
	if not voices.has(cue):
		Audio.play(self, fallback, false, pitch)
		return
	Audio.ensure_effects_bus()
	if AudioServer.is_bus_mute(AudioServer.get_bus_index(Audio.BUS)):
		return
	var player := AudioStreamPlayer.new()
	player.stream = voices[cue]
	player.bus = Audio.BUS
	# The original Guardian and Twin recordings are roughly 8–12 dB
	# quieter than the other four sets. A modest trim brings their
	# impact forward without touching recorded assets or the user's slider.
	player.volume_db = (-2.5 if cue == "impact" else -4.5) + (6.0 if key in ["guardian","twin"] else 0.0)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _advance(value: float) -> void:
	var hit := float(timing[4])
	if key == "twin" and not reduced_motion:
		for stamp in CLEAVER_HITS.slice(0, 5):
			if elapsed < stamp and value >= stamp:
				_sound("launch", "scythe", 1.0)
	elif elapsed < hit - 0.55 and value >= hit - 0.55 and not reduced_motion:
		_sound("launch", str(palette[3]), 1.12)
	if elapsed < hit and value >= hit:
		_sound("impact", str(palette[4]), 0.93)
	if elapsed < hit + 0.49 and value >= hit + 0.49 and not reduced_motion and voices.has("tail"):
		_sound("tail", str(palette[4]), 0.85)
	elapsed = value
	var phase: Array = BEAT_CAPTIONS[key]
	var beat := str(phase[0] if elapsed < (1.08 if key == "twin" else 1.54) else (phase[1] if elapsed < hit else phase[2]))
	eyebrow.text = "BOND ULTIMATE  /  " + beat if not reduced_motion else "BOND ULTIMATE"
	summary.visible = elapsed >= hit and not summary.text.is_empty()
	queue_redraw()


func _fit_image(tex: Texture2D, target: Rect2, tone: Color, flip := false) -> void:
	if tex == null or tone.a <= 0.001:
		return
	var src := tex.get_size()
	var ratio := minf(target.size.x / src.x, target.size.y / src.y)
	var span := src * ratio
	if flip:
		draw_set_transform(target.get_center(), 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, Rect2(-span * 0.5, span), false, tone)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, Rect2(target.get_center() - span * 0.5, span), false, tone)


func _cover(tex: Texture2D, area: Rect2, zoom: float, focus: Vector2, tone: Color) -> void:
	if tex == null or tone.a <= 0.001:
		return
	var dimensions := tex.get_size()
	var ratio := maxf(area.size.x / dimensions.x, area.size.y / dimensions.y) * zoom
	var sample := area.size / ratio
	var lead_pos := Vector2(
		clampf(dimensions.x * focus.x - sample.x * 0.5, 0.0, dimensions.x - sample.x),
		clampf(dimensions.y * focus.y - sample.y * 0.5, 0.0, dimensions.y - sample.y)
	)
	draw_texture_rect_region(tex, area, Rect2(lead_pos, sample), tone)


func pose_name_at(slot: int, at: float) -> String:
	if reduced_motion or timing.is_empty() or slot < 0 or slot >= 2:
		return "idle_base"
	var prepare := float(timing[slot])
	var release := float(timing[slot + 2])
	var hit := float(timing[4])
	if at < prepare or at >= 4.61:
		return "idle_base"
	if key == "guardian":
		if slot == 0:
			if at < release: return "windup"
			if at < release + 0.35: return "attack"
			if at >= hit + 0.38 and at < hit + 1.12: return "healing_attack"
			return "idle_alt"
		if at < release: return "windup"
		if at < hit + 0.26: return "attack"
		if at < hit + 0.65: return "recover"
		return "idle_alt"
	if key == "twin":
		if at >= hit - 0.17 and at < hit:
			return "cleaver_finish"
		if at >= hit and at < hit + 0.30:
			return "cleaver_reverse" if slot == 0 else "cleaver_slash"
		if at >= hit + 0.30:
			return "cleaver_ready" if at < 4.15 else "idle_alt"
		for i in 5:
			var stamp: float = CLEAVER_HITS[i]
			if i % 2 == slot and at >= stamp - 0.12 and at <= stamp + 0.16:
				return "cleaver_slash" if i < 2 or i == 4 else "cleaver_reverse"
		return "cleaver_ready"
	if technique == "judgment_and_mercy" and slot == 1 and at >= hit - 0.16 and at <= hit + 0.20:
		return "attack"
	if technique == "judgment_and_mercy" and slot == 0 and at > hit + 0.53 and at < hit + 1.07:
		return "healing_attack"
	if at < release:
		return "hellfire_windup" if technique == "infernal_conspiracy" and slot == 0 and at > 1.60 else "windup"
	if at < release + 0.29 or (at >= hit and at < hit + 0.11):
		return "hellfire_attack" if technique == "infernal_conspiracy" and slot == 0 else "attack"
	return "idle_alt"


func pose_texture_at(slot: int, at: float) -> Texture2D:
	var fallback := lead if slot == 0 else partner
	if slot < 0 or slot >= 2:
		return fallback
	var pose := pose_name_at(slot, at)
	var value := pose_frames[slot].get(pose) as Texture2D
	if value != null:
		return value
	var standard := pose_frames[slot].get("windup" if "windup" in pose else "attack") as Texture2D
	return standard if standard != null else fallback


func _ease(a: float, b: float) -> float:
	return smoothstep(a, b, elapsed)


func _actor_shift(slot: int, span: float) -> Vector2:
	if reduced_motion:
		return Vector2.ZERO
	var release := float(timing[slot + 2])
	var hit := float(timing[4])
	var prep := _ease(float(timing[slot]), release) * (1.0 - _ease(release, release + 0.18))
	var step := _ease(release - 0.055, release + 0.22) * (1.0 - _ease(hit + 0.41, 4.38))
	var recoil := _ease(hit - 0.02, hit + 0.08) * (1.0 - _ease(hit + 0.08, hit + 0.56))
	match key:
		"guardian":
			if slot == 0:
				return Vector2(span * (-0.07 * prep + 0.16 * step), -span * 0.05 * step)
			var rise := _ease(0.31, 1.43) * (1.0 - _ease(2.36, hit + 0.08))
			var travel := _ease(1.30, 2.35) * 0.36 + _ease(2.36, hit + 0.10) * 1.04
			travel *= 1.0 - _ease(hit + 0.27, 4.58)
			return Vector2(span * travel, -span * (0.67 * rise + 0.12 * step))
		"twin":
			# Advance in separate lanes. Each actor repeatedly surges toward the
			# same target, then both converge for the last crosscut.
			var charge := _ease(0.96 + 0.15 * slot, 1.45 + 0.15 * slot) * (1.0 - _ease(3.48, 4.43))
			var pulse := 0.0
			for i in 5:
				if i % 2 == slot:
					var stamp: float = CLEAVER_HITS[i]
					pulse = maxf(pulse, _ease(stamp - 0.16, stamp + 0.025) * (1.0 - _ease(stamp + 0.04, stamp + 0.24)))
			var final_cut := _ease(hit - 0.22, hit + 0.03) * (1.0 - _ease(hit + 0.10, hit + 0.40))
			return Vector2(span * (charge * (1.04 if slot == 0 else 0.56) + pulse * 0.36 + final_cut * 0.34 - prep * 0.09),
				span * (charge * (-0.22 if slot == 0 else 0.17) - 0.09 * pulse - final_cut * (0.24 if slot == 0 else -0.10)))
		"eclipse":
			return Vector2(span * (step * (0.48 if slot == 0 else 0.13) - prep * 0.12 - recoil * 0.05),
				span * (0.066 * prep - 0.22 * step * slot))
		"infernal":
			return Vector2(span * (step * (0.54 if slot == 0 else 0.17) - prep * 0.13 - recoil * 0.06),
				span * (0.065 * prep - 0.07 * step * slot))
		"judgment":
			var dash := _ease(hit - 0.24, hit + 0.06) * (1.0 - _ease(hit + 0.15, 4.11)) if slot == 1 else 0.0
			return Vector2(span * (step * 0.19 - prep * 0.08 + dash * 0.49),
				span * (0.042 * prep - step * (0.14 if slot == 0 else 0.34) + 0.25 * dash))
		_:
			return Vector2(span * (step * (0.14 if slot == 0 else 0.49) - prep * 0.13 - recoil * 0.068),
				span * (0.075 * prep - step * (0.076 if slot == 0 else 0.19) + recoil * 0.14 * slot))


func _actor_image(slot: int, at: Vector2, span: float, opacity: float) -> void:
	var tex := pose_texture_at(slot, elapsed)
	var bounds := Rect2(at - Vector2.ONE * span * 0.50, Vector2.ONE * span)
	var release := float(timing[slot + 2])
	var active := _ease(release - 0.02, release + 0.10) * (1.0 - _ease(release + 0.18, release + 0.43))
	if key == "twin" and not reduced_motion:
		for i in CLEAVER_HITS.size():
			if i == 5 or i % 2 == slot:
				var stamp: float = CLEAVER_HITS[i]
				active = maxf(active, _ease(stamp - 0.12, stamp + 0.025) * (1.0 - _ease(stamp + 0.06, stamp + 0.23)))
	if not reduced_motion and active > 0.025:
		for ghost in [3, 2, 1]:
			var trail := Vector2(-0.087, 0.035) * float(ghost) * span
			_fit_image(pose_texture_at(slot, maxf(0.0, elapsed - ghost * 0.033)),
				Rect2(bounds.position + trail, bounds.size), Color(palette[slot + 1], opacity * active * (0.34 / ghost)), SpriteFacing.flipped(tex, 1.0))
	_fit_image(tex, bounds, Color(1.0, 1.0, 1.0, opacity), SpriteFacing.flipped(tex, 1.0))


func _panel_art(area: Rect2, fade: float, edge: Color, hit: float) -> void:
	var stamps: Array = [[0.42, 0.57, 0.96, 1.17], [1.49, 1.57, 1.86, 2.02],
		[hit + 0.19, hit + 0.32, hit + 0.59, hit + 0.82]]
	if art_beats.size() > 3:
		stamps.append([3.86, 3.98, 4.30, 4.51])
	if key == "guardian":
		stamps = [[0.38,0.52,0.93,1.14],[1.49,1.61,2.04,2.19],[hit-0.05,hit+0.11,hit+0.40,hit+0.60],[3.91,4.04,4.37,4.54]]
		if art_beats.size() < 4: stamps.resize(3)
	if key == "twin":
		stamps = [[0.30, 0.44, 0.88, 1.07], [1.34, 1.44, 1.73, 1.92],
			[hit + 0.04, hit + 0.14, hit + 0.42, hit + 0.60], [3.97, 4.03, 4.30, 4.53]]
		if art_beats.size() < 4:
			stamps.resize(3)
	if reduced_motion:
		stamps = [[0.40, 0.61, 2.10, 2.36]]
	for i in stamps.size():
		var t: Array = stamps[i]
		var alpha := fade * _ease(t[0], t[1]) * (1.0 - _ease(t[2], t[3]))
		if alpha <= 0.001 or art_beats[i] == null:
			continue
		if alpha > 0.2 and not _vn_shown_art.has(i):
			_vn_shown_art[i] = true
			VnArchive.note_art("love_beyond", art_beats[i].resource_path, name_plate.text + " · Frame %d" % (i+1))
		var width := area.size.x * (0.77 if i == 0 else (0.68 if i == 1 else 0.88))
		var angelic := key in ["eclipse", "judgment", "twin", "guardian"]
		var ratio := float(art_beats[i].get_height()) / float(art_beats[i].get_width())
		var height := minf(area.size.y * 0.69, width * (ratio if angelic else 0.45))
		var slide := (1.0 - _ease(t[0], t[1])) * area.size.x * 0.06 if not reduced_motion else 0.0
		var delta := -0.05 if i == 0 else (0.055 if i == 1 else 0.0)
		var rect := Rect2(area.get_center() - Vector2(width, height) * 0.5 + Vector2(area.size.x * delta + slide, -area.size.y * 0.12),
			Vector2(width, height))
		draw_rect(rect.grow(5.0), Color("#140f19", alpha * 0.78))
		if angelic:
			_fit_image(art_beats[i], rect, Color(1, 1, 1, alpha * 0.93))
		else:
			_cover(art_beats[i], rect, (1.02 + _ease(t[0], t[3]) * 0.09) if not reduced_motion else 1.0,
				Vector2(0.50 if i != 1 else 0.56, 0.46), Color(1, 1, 1, alpha * 0.90))
		draw_rect(rect.grow(2.0), Color(edge, alpha * 0.70), false, 2.0)


func _flipbook(origin: Vector2, target: Vector2, span: float, hit: float, fade: float) -> void:
	if reduced_motion or fx.is_empty():
		return
	if fx.size() == 3 and key in ["eclipse", "judgment"]:
		var timings: Array = [[0.87, 1.00, 1.40, 1.74], [2.06, 2.22, hit + 0.02, hit + 0.20],
			[hit - 0.017, hit + 0.06, hit + 0.36, hit + 0.72]]
		for slot in timings.size():
			var t: Array = timings[slot]
			var strength := fade * _ease(t[0], t[1]) * (1.0 - _ease(t[2], t[3]))
			var travel := _ease(t[0], t[3])
			var reach := span * (0.79 + slot * 0.14 + travel * 0.41)
			var at := origin if slot == 0 else (origin.lerp(target, travel) if slot == 1 else target)
			_fit_image(fx[slot], Rect2(at - Vector2.ONE * reach * 0.5, Vector2.ONE * reach),
				Color(1.0, 1.0, 1.0, strength * (0.62 if slot < 2 else 0.86)))
		return
	if fx.size() == 4:
		var beats: Array = [[0.89, 1.04, 1.39, 1.63], [1.49, 1.64, 1.98, 2.14],
			[2.04, 2.19, hit + 0.04, hit + 0.23], [hit - 0.025, hit + 0.055, hit + 0.45, hit + 0.79]]
		for slot in beats.size():
			var t: Array = beats[slot]
			var strength := fade * _ease(t[0], t[1]) * (1.0 - _ease(t[2], t[3]))
			var progress := _ease(t[0], t[3])
			var reach := span * (0.69 + progress * 0.64 + slot * 0.075)
			var drift := Vector2(-0.36 * (1.0 - progress) if key == "father" else 0.0, 0.05 * slot) * span
			_fit_image(fx[slot], Rect2(target + drift - Vector2.ONE * reach * 0.5, Vector2.ONE * reach),
				Color(1.0, 1.0, 1.0, strength * (0.54 if slot < 3 else 0.87)))
		return
	var progress := (elapsed - hit + 0.09) / 0.61
	if progress < 0.0 or progress >= 1.0:
		return
	var index := mini(fx.size() - 1, floori(progress * fx.size()))
	var opacity := (1.0 - smoothstep(0.46, 1.0, progress)) * fade
	var reach := span * (1.14 + progress * 0.52)
	_fit_image(fx[index], Rect2(target - Vector2.ONE * reach * 0.5, Vector2.ONE * reach),
		Color(1.0, 1.0, 1.0, opacity * 0.83))


func _draw() -> void:
	if palette.is_empty() or size.x < 40.0:
		return
	var fade := minf(clampf(elapsed * 8.0, 0.0, 1.0), clampf((LENGTH - elapsed) * 5.0, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.024, 0.049, 0.96 * fade))
	var edge: Color = palette[1]
	var accent: Color = palette[2]
	var ui := _ui_scale()
	var compact := size.y / ui <= 440.0 or size.x / ui <= 620.0
	var top := (104.0 if compact else 96.0) * ui
	var bottom := maxf(top + 40.0, size.y - (58.0 if compact else 70.0) * ui)
	var area := Rect2(Vector2(12.0, top), Vector2(maxf(20.0, size.x - 24.0), bottom - top))
	var hit := float(timing[4])
	var impact := _ease(hit - 0.025, hit + 0.070) * (1.0 - _ease(hit + 0.07, hit + 0.46))
	var approach := _ease(0.24, hit - 0.05) * (1.0 - _ease(hit + 0.15, 4.26))
	var zoom := (1.0 + approach * 0.075 + impact * 0.11) if not reduced_motion else 1.0
	var span := minf(area.size.y * 0.71, area.size.x * 0.277) * zoom
	var sway := Vector2.ZERO if reduced_motion else Vector2(sin(elapsed * 37.0), cos(elapsed * 29.0) * 0.40) * minf(9.0, span * 0.026) * impact
	var mid := area.get_center() + sway - Vector2.RIGHT * span * (zoom - 1.0) * 0.32
	_cover(backdrop, area, zoom, Vector2(0.54 + (zoom - 1.0) * 0.23, 0.50), Color(edge.lerp(Color.WHITE, 0.67), fade * 0.44))
	draw_rect(area, Color(edge.darkened(0.88), fade * 0.25))
	draw_line(area.position, area.position + Vector2.RIGHT * area.size.x, Color(edge, fade * 0.58), 1.2)
	draw_line(Vector2(area.position.x, bottom), Vector2(area.end.x, bottom),
		Color(accent, fade * (0.26 + 0.45 * (0.0 if reduced_motion else impact))), 2.0)
	var a := mid + Vector2(-span * 1.11, -span * 0.06) + _actor_shift(0, span)
	var b := mid + Vector2(-span * 0.50, span * 0.14) + _actor_shift(1, span)
	var pivot := mid + Vector2(span * 0.95, 0)
	if not reduced_motion:
		Spectacle.atmosphere(self, area, elapsed, edge, fade, key == "father")
		if key == "twin":
			_cleaver_conjure(a, span, edge, fade)
		elif key == "guardian":
			var launch := _ease(0.42,1.25)*(1.0-_ease(2.15,2.40))
			Spectacle.sigil(self,a+Vector2.DOWN*span*0.25,span*(0.20+launch*0.25),elapsed*1.7,accent,fade*launch,8,0.32)
		else:
			Spectacle.lead_in(self, technique, elapsed, hit, a, b, pivot, span, edge, accent, fade * 0.74)
	for unit in [a, b, pivot]:
		Spectacle.shadow(self, unit + Vector2.DOWN * span * 0.39, span, fade)
	if key != "father" and not reduced_motion:
		Choreography.ground(self, pivot + Vector2.DOWN * span * 0.29, span, elapsed, edge, fade * 0.57)
	_actor_image(0, a, span, fade)
	_actor_image(1, b, span * (1.22 if key == "guardian" else 1.0), fade)
	var targets := maxi(1, foes.size())
	for idx in range(foes.size()):
		var lane := float(idx) - float(targets - 1) * 0.5
		var point := pivot + Vector2(absf(lane) * span * 0.11, lane * span * minf(0.41, 1.18 / targets))
		var jolt := _ease(hit + idx * 0.045, hit + idx * 0.045 + 0.11) * (1.0 - _ease(hit + 0.20, hit + 0.64))
		if key == "twin" and not reduced_motion:
			for stamp in CLEAVER_HITS:
				jolt = maxf(jolt, _ease(stamp - 0.02, stamp + 0.07) * (1.0 - _ease(stamp + 0.07, stamp + 0.19)))
		var lift := _ease(1.02, 1.63) * (1.0 - _ease(hit, hit + 0.31)) if key == "judgment" else 0.0
		if not reduced_motion:
			point += Vector2(span * jolt * 0.26, -span * (lift * 0.45 + jolt * 0.13))
		var remains := (1.0 - _ease(hit + 0.14, hit + 0.72)) if idx < foe_falls.size() and bool(foe_falls[idx]) else 1.0
		var tone := Color(1.0, 1.0 - jolt * 0.18, 1.0 - jolt * 0.14, fade * remains)
		var tex := foes[idx] as Texture2D
		_fit_image(tex, Rect2(point - Vector2.ONE * span * 0.37, Vector2.ONE * span * 0.74), tone, SpriteFacing.flipped(tex, -1.0))
	var old: Array = ORIGINAL_TIMING[technique]
	if key == "guardian" and not reduced_motion:
		_guardian_effect(a,b,pivot,span,hit,edge,accent,fade)
	elif key == "twin" and not reduced_motion:
		_cleaver_barrage(pivot, span, edge, accent, fade)
		Spectacle.aftermath(self, technique, pivot, a, b, span, elapsed - hit, edge, accent, fade)
	else:
		Choreography.render(self, technique, elapsed * float(old[4]) / hit, old, a, b, pivot, span, edge, accent, fade, reduced_motion)
		if not reduced_motion:
			_flipbook(b if key == "eclipse" else a, pivot, span, hit, fade)
			Spectacle.aftermath(self, technique, pivot, a, b, span, elapsed - hit, edge, accent, fade)
	_panel_art(area, fade, edge, hit)


# A constellation of obsidian shards coils into Asmodeus's weapon. The
# separate authored sprite carries the formed blade in every action pose.
func _cleaver_conjure(at: Vector2, span: float, ice: Color, fade: float) -> void:
	var live := _ease(0.12, 0.36) * (1.0 - _ease(0.84, 1.15)) * fade
	if live <= 0.001:
		return
	var gather := _ease(0.20, 0.86)
	var hand := at + Vector2(0.15, -0.10) * span
	for i in 19:
		var theta := float(i) * 2.39996 + elapsed * 5.3
		var dir := Vector2.from_angle(theta)
		var point := hand + Vector2(dir.x, dir.y * 0.68) * span * (0.50 - gather * 0.43)
		Spectacle.shard(self, point, dir, span * (0.035 + i % 4 * 0.012), span * 0.016, Color("#253754", live))
		Spectacle.shard(self, point, dir, span * 0.021, span * 0.004, Color(ice, live * 0.94))
	if fx.size() > 0:
		_fit_image(fx[0], Rect2(hand - Vector2.ONE * span * 0.39, Vector2.ONE * span * 0.78), Color(1, 1, 1, live * 0.75))

func _cleaver_barrage(target: Vector2, span: float, ice: Color, fire: Color, fade: float) -> void:
	for i in CLEAVER_HITS.size():
		var stamp: float = CLEAVER_HITS[i]
		var local := (elapsed - stamp + 0.13) / 0.39
		if local <= 0.0 or local >= 1.0:
			continue
		var alpha := sin(local * PI) * fade
		var tint := ice if i % 2 == 0 else fire
		var finish := i == CLEAVER_HITS.size() - 1
		var angles: Array = [-0.88, 0.88] if finish else [(-0.75 if i % 2 == 0 else 0.70) + (0.14 if i in [2,3] else 0.0)]
		for angle: float in angles:
			var size_mult := 1.32 if finish else 1.0
			var hue := ice if finish and angle < 0.0 else (fire if finish else tint)
			var arc_center := target + Vector2(-0.07, 0.03) * span
			var radius := span * (0.39 + local * 0.16) * size_mult
			for layer in 3:
				Spectacle.ellipse(self, arc_center, radius + layer * span * 0.012, 0.52, angle + 1.57 - local * 1.05, PI * 1.18,
					Color(hue if layer < 2 else Color("#fff5de"), alpha * [0.23,0.66,0.94][layer]), maxf(1.7,span * [0.085,0.039,0.016][layer]))
			# Directional streak of the blade through the target.
			var dir := Vector2.from_angle(angle)
			var extent := span * (0.56 if finish else 0.36)
			draw_line(target - dir * extent, target + dir * extent, Color(hue, alpha * 0.70), maxf(2.0, span * 0.043), true)
			draw_line(target - dir * extent * 0.84, target + dir * extent * 0.86, Color(1, 0.96, 0.86, alpha), maxf(1.2, span * 0.010), true)
		if fx.size() >= 4:
			var texture := fx[3] if finish else fx[1 if i % 2 == 0 else 2]
			var extent := span * (1.32 if finish else 0.86)
			_fit_image(texture, Rect2(target - Vector2.ONE * extent * 0.5, Vector2.ONE * extent), Color(1, 1, 1, alpha * 0.48))
		Spectacle.flare(self, target, span * (1.4 if finish else 0.48), alpha * (0.84 if finish else 0.55), tint, Color.WHITE)
		for j in range(18 if finish else 7):
			var dir := Vector2.from_angle(j * 2.39996 + i * 0.8)
			Spectacle.shard(self, target + dir * span * (0.09 + local * 0.40), dir, span * (0.030 + j % 4 * 0.009), span * 0.006, Color(tint, alpha * (1.0-local)))

# Arrow and dive converge in one authoritative area hit; the ward appears
# after the damage number, matching the party's committed protection.
func _guardian_effect(a: Vector2,b: Vector2,target: Vector2,span: float,hit: float,edge: Color,accent: Color,fade: float) -> void:
	var charge := _ease(1.14,2.21)*(1.0-_ease(2.25,2.49))*fade
	var hand := a+Vector2(0.18,-0.10)*span
	if charge>0.0:
		Spectacle.sigil(self,hand,span*0.13,elapsed*2.8,accent,charge,7,0.78)
		if fx.size()>0: _fit_image(fx[0],Rect2(hand-Vector2.ONE*span*0.20,Vector2.ONE*span*0.40),Color(1,1,1,charge))
	var fly := _ease(2.28,hit)
	var live := fly*(1.0-_ease(hit,hit+0.23))*fade
	if live>0.0:
		var point := hand.lerp(target,fly)
		Spectacle.beam(self,hand.lerp(point,0.13),point,span*0.07,edge,accent,live,elapsed*17.0)
		Spectacle.beam(self,b,point,span*0.05,accent,Color.WHITE,live*0.66,elapsed*23.0)
		if fx.size()>1: _fit_image(fx[1],Rect2(point-Vector2.ONE*span*0.37,Vector2.ONE*span*0.74),Color(1,1,1,live))
	var pulse := _ease(hit-0.04,hit+0.05)*(1.0-_ease(hit+0.15,hit+0.58))*fade
	if pulse>0.0:
		Spectacle.flare(self,target,span*1.75,pulse,edge,accent)
		if fx.size()>2: _fit_image(fx[2],Rect2(target-Vector2.ONE*span*0.72,Vector2.ONE*span*1.44),Color(1,1,1,pulse))
	Spectacle.aftermath(self,technique,target,a,b,span,elapsed-hit,edge,accent,fade)
	var shield := _ease(hit+0.32,hit+0.57)*(1.0-_ease(4.38,4.78))*fade
	if shield>0.0:
		var center := a+Vector2(0.22,-0.05)*span
		draw_circle(center,span*0.48,Color(accent,shield*0.07),true,-1,true)
		Spectacle.ellipse(self,center,span*0.48,0.97,0,TAU,Color(accent,shield*0.76),3.2)
		Spectacle.ellipse(self,center,span*0.55,0.97,0,TAU,Color(edge,shield*0.35),1.8)
		if fx.size()>3: _fit_image(fx[3],Rect2(center-Vector2.ONE*span*0.58,Vector2.ONE*span*1.16),Color(1,1,1,shield*0.65))

func _input(event: InputEvent) -> void:
	if not closing and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if closing:
		return
	closing = true
	if timer != null and timer.is_valid():
		timer.kill()
	hide()
	closed.emit()
	queue_free()
