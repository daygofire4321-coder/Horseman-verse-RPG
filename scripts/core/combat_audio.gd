extends RefCounted
## Short, original baked sounds. Keeps combat effects separate from music,
## dialogue and campaign saves.

const BUS := &"Combat SFX"
const PREFS := "user://paleverse_audio.cfg"
const ROOT := "res://assets/love_beyond/combat_audio/"
const DEFAULT_PERCENT := 65
const FILES := {
	"ice": "ice", "ice_lance": "ice", "ice_ward": "ward",
	"arrow": "arrow", "piercing_arrow": "arrow",
	"ember": "fire", "crimson": "fire",
	"hammer": "hammer", "heavy": "hammer", "expose": "hammer",
	"sling": "stone", "quick_sling": "stone", "ricochet": "stone",
	"knife": "blade", "scythe": "blade", "judgment": "blade", "restraint": "blade",
	"gravity": "gravity", "dread": "gravity", "feint": "smoke",
	"heal": "heal", "mercy": "heal", "grace": "heal",
	"ward": "ward", "brace": "ward", "smoke": "smoke", "grit": "grit",
	"claw": "claw", "charge": "charge", "impact": "impact"
}
static var _samples: Dictionary = {}


static func saved_percent() -> int:
	var config := ConfigFile.new()
	if config.load(PREFS) != OK:
		return DEFAULT_PERCENT
	var value: Variant = config.get_value("audio", "effects_percent", DEFAULT_PERCENT)
	return clampi(int(value), 0, 100) if value is int or value is float else DEFAULT_PERCENT


static func _bus() -> int:
	var index := AudioServer.get_bus_index(BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, &"Master")
	return index


static func ensure_effects_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		apply_percent(saved_percent())


static func apply_percent(percent: int) -> void:
	var volume := clampi(percent, 0, 100)
	var index := _bus()
	AudioServer.set_bus_mute(index, volume == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.001, volume / 100.0)))


static func save_percent(percent: int) -> Error:
	var config := ConfigFile.new()
	config.load(PREFS)
	config.set_value("audio", "effects_percent", clampi(percent, 0, 100))
	return config.save(PREFS)


static func cue_file(style: String, bounce: bool = false) -> String:
	if style == "duel_storm":
		return style
	return "bounce" if bounce and style == "ricochet" else str(FILES.get(style, "impact"))


static func play(parent: Node, style: String, bounce: bool = false, pitch: float = 1.0) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var index := AudioServer.get_bus_index(BUS)
	if index < 0:
		apply_percent(saved_percent())
		index = _bus()
	if AudioServer.is_bus_mute(index):
		return
	var id := cue_file(style, bounce)
	if not _samples.has(id):
		var resource := ROOT + id + ".wav"
		if not ResourceLoader.exists(resource, "AudioStream"):
			return
		_samples[id] = load(resource) as AudioStream
	var sample: AudioStream = _samples[id]
	if sample == null:
		return
	var player := AudioStreamPlayer.new()
	player.name = "CombatSfx_" + id
	player.stream = sample
	player.bus = BUS
	player.pitch_scale = pitch
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
