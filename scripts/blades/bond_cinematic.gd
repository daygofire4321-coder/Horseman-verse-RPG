extends Control
## Art-only cinematic layer. Damage, turns, battle timers, sound and save state
## stay in the original engines. The illustration ends before the impact FX.
const ART := "res://assets/blades/story/"
const DIR := "res://assets/blades/story/bond_cinematics/"
const ORIGINALS := {
	"clover_calysta":"bond_clover_calysta",
	"clover_vyrden":"bond_clover_vyrden",
	"calysta_vyrden":"bond_calysta_vyrden",
	"trio":"bond_blades_trio",
	"clover_champ":"bond_clover_champ",
	"hydra":"ch14_clash",
	"arthur_mordred":"",
	"morgan_mordred":"",
	"morgan_berserker":"",
	"arthur_merlin":"",
	"merlin_vyrden":"",
}
const PANEL_COUNT := 4
var frames: Array[Texture2D] = []
var plate: TextureRect
var current_frame := 0
var presentation_time := 0.0
var reduced := false
var elapsed := 0.0

static func frame_paths(id: String) -> Array[String]:
	var paths: Array[String] = []
	if not ORIGINALS.has(id): return paths
	for n in range(1, PANEL_COUNT + 1):
		paths.append(DIR + id + "_%02d.webp" % n)
	return paths

static func show_on(parent: Control, id: String, duration: float, still: bool) -> Control:
	if not ORIGINALS.has(id): return null
	var overlay = Control.new()
	overlay.set_script(load("res://scripts/blades/bond_cinematic.gd"))
	overlay.name = "BladesHydraBondCutin" if id == "hydra" else "BladesTrioBondCutin"
	overlay.configure(id, duration, still)
	if overlay.frames.is_empty():
		overlay.free()
		return null
	parent.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return overlay

func configure(id: String, duration: float, still: bool) -> void:
	reduced = still
	presentation_time = minf(1.65, duration) if still else duration * .56
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 24
	var legacy_name := str(ORIGINALS.get(id, ""))
	var original := ART + legacy_name + ".webp"
	if not still:
		for path in frame_paths(id):
			if ResourceLoader.exists(path):
				var texture := ResourceLoader.load(path) as Texture2D
				if texture != null: frames.append(texture)
	# Reduced motion intentionally shows just one static picture.
	if still or frames.is_empty():
		if not legacy_name.is_empty() and ResourceLoader.exists(original):
			var texture := ResourceLoader.load(original) as Texture2D
			if texture != null: frames.append(texture)
		else:
			# New bonds have no separate legacy illustration. Use their first
			# available panel as the stationary reduced-motion presentation.
			for path in frame_paths(id):
				if not ResourceLoader.exists(path): continue
				var texture := ResourceLoader.load(path) as Texture2D
				if texture != null:
					frames.append(texture)
					break

func _ready() -> void:
	if frames.is_empty():
		queue_free()
		return
	plate = TextureRect.new()
	plate.name = "BondCinematicFrame"
	plate.texture = frames[0]
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skip := Button.new()
	skip.name = "BladesSkipBondArt"
	skip.text = "Skip illustrations"
	skip.custom_minimum_size = Vector2(140, 44)
	skip.add_theme_font_size_override("font_size", 14)
	skip.focus_mode = Control.FOCUS_NONE
	skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -160.0
	skip.offset_right = -12.0
	skip.offset_top = -56.0
	skip.offset_bottom = -12.0
	skip.pressed.connect(skip_art)

func skip_art() -> void:
	hide()
	set_process(false)
	queue_free()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= presentation_time:
		skip_art()
		return
	if frames.is_empty() or not is_instance_valid(plate): return
	var index := mini(frames.size()-1, int(elapsed / maxf(.01, presentation_time) * frames.size()))
	if index != current_frame:
		current_frame = index
		plate.texture = frames[index]
	# Brief end fade without any flash, zoom or rapid opacity cycling.
	if not reduced:
		plate.modulate.a = clampf((presentation_time - elapsed) / .10, 0.0, 1.0)
