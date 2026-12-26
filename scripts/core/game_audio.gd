extends Node
## One shared music director per running game. Imported tracks remain optional:
## no soundtrack is fabricated when the creator's private sound pack is absent.
const Prefs := preload("res://scripts/core/combat_audio.gd")
const MUSIC_BUS := &"Music"
const DEFAULT_PERCENT := 40
const PACK := "res://assets/audio_pack/"
const MUSIC := {
	"calysta_theme": false, "clover_theme": false, "tournament": true,
	"tempest": true, "somber": false, "ordinary_magic": true, "arena": true
}
const AMBIENCE := {"cave": true, "wind": true, "rain": true, "fire_crackle": true}
var host: Node
var music_key := ""
var ambience_key := ""
var music_players: Array[AudioStreamPlayer] = []
var ambience_players: Array[AudioStreamPlayer] = []
var _music_slot := 0
var _ambience_slot := 0
var _music_fade: Tween
var _ambience_fade: Tween
var _poll := 0.0
var _last_story_cue := ""

static func saved_percent() -> int:
	var config := ConfigFile.new()
	if config.load(Prefs.PREFS) != OK:
		return DEFAULT_PERCENT
	var value: Variant = config.get_value("audio", "music_percent", DEFAULT_PERCENT)
	return clampi(int(value), 0, 100) if value is int or value is float else DEFAULT_PERCENT

static func music_bus() -> int:
	var index := AudioServer.get_bus_index(MUSIC_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, MUSIC_BUS)
		AudioServer.set_bus_send(index, &"Master")
	return index

static func apply_percent(percent: int) -> void:
	var value := clampi(percent, 0, 100)
	var index := music_bus()
	AudioServer.set_bus_mute(index, value == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(.001, value / 100.0)))

func setup(owner: Node) -> void:
	host = owner
	name = "BattleMusic"
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	Prefs.ensure_effects_bus()
	apply_percent(saved_percent())
	for i in 2:
		var track := AudioStreamPlayer.new()
		track.name = "MusicTrack%d" % i
		track.bus = MUSIC_BUS
		add_child(track)
		music_players.append(track)
		var ambient := AudioStreamPlayer.new()
		ambient.name = "AmbienceTrack%d" % i
		ambient.bus = Prefs.BUS
		add_child(ambient)
		ambience_players.append(ambient)

func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0 or not is_instance_valid(host):
		return
	_poll = .12
	var context: Dictionary = host.call("_audio_context")
	request(str(context.get("music", "")))
	request_ambience(str(context.get("ambience", "")))
	# Key is the authored page, not the render generation. Resizing,
	# inspecting or scrolling text cannot play the same story sound twice.
	var key := str(context.get("story_key", ""))
	if key != _last_story_cue and not get_tree().paused:
		_last_story_cue = key
		if not key.is_empty():
			Prefs.play_named(self, str(context.get("cue", "")), "", 1.0, -7.0)

static func stream_for(folder: String, key: String) -> AudioStream:
	var allowed := MUSIC if folder == "music" else AMBIENCE
	if not allowed.has(key):
		return null
	var path := PACK + folder + "/" + key + ".ogg"
	if not ResourceLoader.exists(path, "AudioStream"):
		return null
	var resource := load(path) as AudioStream
	if resource is AudioStreamOggVorbis:
		var copy := resource.duplicate() as AudioStreamOggVorbis
		copy.loop = bool(allowed[key])
		return copy
	return resource

func request(key: String) -> void:
	if key == music_key or music_players.size() != 2:
		return
	music_key = key
	if is_instance_valid(_music_fade):
		_music_fade.kill()
	var old := music_players[_music_slot]
	_music_slot = 1 - _music_slot
	var next := music_players[_music_slot]
	next.stop()
	next.stream = stream_for("music", key)
	next.volume_db = -70.0
	if next.stream != null:
		next.play()
	_music_fade = create_tween().set_parallel(true)
	_music_fade.tween_property(old, "volume_db", -70.0, .42)
	if next.stream != null:
		_music_fade.tween_property(next, "volume_db", -2.0, .55)
	_music_fade.chain().tween_callback(old.stop)

func request_ambience(key: String) -> void:
	if key == ambience_key or ambience_players.size() != 2:
		return
	ambience_key = key
	if is_instance_valid(_ambience_fade):
		_ambience_fade.kill()
	var old := ambience_players[_ambience_slot]
	_ambience_slot = 1 - _ambience_slot
	var next := ambience_players[_ambience_slot]
	next.stop()
	next.stream = stream_for("ambience", key)
	next.volume_db = -70.0
	if next.stream != null:
		next.play()
	_ambience_fade = create_tween().set_parallel(true)
	_ambience_fade.tween_property(old, "volume_db", -70.0, .45)
	if next.stream != null:
		_ambience_fade.tween_property(next, "volume_db", -9.0, .55)
	_ambience_fade.chain().tween_callback(old.stop)


func stop_immediate() -> void:
	music_key = ""
	if is_instance_valid(_music_fade):
		_music_fade.kill()
	for player in music_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null

func _exit_tree() -> void:
	stop_immediate()
	if is_instance_valid(_ambience_fade):
		_ambience_fade.kill()
	for player in ambience_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
