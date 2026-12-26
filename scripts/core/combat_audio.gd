extends RefCounted
## Short, original baked sounds. Keeps combat effects separate from music,
## dialogue and campaign saves.

const BUS := &"Combat SFX"
const PREFS := "user://paleverse_audio.cfg"
const ROOT := "res://assets/love_beyond/combat_audio/"
const DEFAULT_PERCENT := 65
const PACK := "res://assets/audio_pack/sfx/"
const Foley := preload("res://scripts/core/foley_audio.gd")
# Named private cues used by the story, menus and results have quiet public
# defaults. Unknown keys stay silent; never substitute a generic hit blindly.
const NAMED_FALLBACK := {
	"ui_select":"ui_tick", "ui_page":"ui_tick", "ui_confirm":"ui_tick",
	"ui_unlock":"heal", "victory":"heal", "defeat":"gravity", "item":"ui_tick",
	"quake":"grit", "explosion":"fire", "rubble":"grit", "deep_hit":"hammer",
	"gunfire":"impact", "run_street":"grit", "door_open":"chisel", "door_close":"hammer",
	"sword_draw":"blade", "sword_clash":"bounce", "metal_hit":"hammer",
	"magic_burst":"ward", "magic_launch":"arrow", "magic_light":"ward",
	"fire_short":"fire", "dragon_wing":"smoke", "thunder":"gravity", "storm":"duel_storm"
}
const PACK_STYLE := {
	"ice":"ice", "arrow":"magic_launch", "fire":"fire", "hammer":"heavy_hit",
	"stone":"impact", "blade":"sword_slash", "gravity":"gravity", "smoke":"dust",
	"heal":"heal", "ward":"magic_light", "grit":"heavy_hit", "claw":"claw",
	"charge":"windup", "impact":"impact", "bounce":"metal_hit", "duel_storm":"storm"
}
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


static func play_ui(origin: Node, key := "ui_select") -> void:
	# UI buttons often rebuild their parent immediately. The game-wide audio
	# director survives navigation, unlike a child of the disappearing card.
	var node := origin
	while is_instance_valid(node):
		var director := node.get_node_or_null("BattleMusic")
		if director != null:
			play_named(director,key,"",1.0,-13.0)
			return
		node = node.get_parent()
	play_named(origin,key,"",1.0,-13.0)


static func play(parent: Node, style: String, bounce: bool = false, pitch: float = 1.0) -> void:
	var id := cue_file(style, bounce)
	play_named(parent, str(PACK_STYLE.get(id, "")), id, pitch)


static func play_named(parent: Node, key: String, fallback: String = "", pitch: float = 1.0, gain_db: float = 0.0) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or (key.is_empty() and fallback.is_empty()):
		return
	ensure_effects_bus()
	var index := _bus()
	if AudioServer.is_bus_mute(index):
		return
	var path := PACK + key + ".ogg"
	var sample: AudioStream
	var resolved := fallback
	if not key.is_empty() and key.is_valid_identifier() and ResourceLoader.exists(path, "AudioStream"):
		if not _samples.has(path):
			_samples[path] = load(path) as AudioStream
		sample = _samples[path]
	else:
		if resolved.is_empty():
			resolved = str(NAMED_FALLBACK.get(key, key if Foley.LENGTHS.has(key) else ""))
		if resolved.is_empty() or not resolved.is_valid_identifier():
			return
		sample = Foley.stream_for(resolved)
		if sample == null:
			path = ROOT + resolved + ".wav"
			if not ResourceLoader.exists(path, "AudioStream"):
				return
			if not _samples.has(path):
				_samples[path] = load(path) as AudioStream
			sample = _samples[path]
	if sample == null:
		return
	# Bound parallel voices from repeated taps. A stale screen owns its own
	# audio players and frees them along with its animation.
	var voices: Array[Node] = []
	for child in parent.get_children():
		if child is AudioStreamPlayer and str(child.name).begins_with("CombatSfx_"):
			voices.append(child)
	if voices.size() >= 7:
		var oldest := voices[0] as AudioStreamPlayer
		oldest.stop()
		parent.remove_child(oldest)
		oldest.queue_free()
	var player := AudioStreamPlayer.new()
	player.name = "CombatSfx_" + (fallback if not fallback.is_empty() else key)
	player.stream = sample
	player.bus = BUS
	player.pitch_scale = clampf(pitch, .5, 2.0)
	player.volume_db = clampf(gain_db, -40.0, 0.0)
	parent.add_child(player, true)
	player.finished.connect(player.queue_free)
	player.play()
