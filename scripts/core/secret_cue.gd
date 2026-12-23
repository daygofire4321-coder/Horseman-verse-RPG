extends RefCounted
## An original short entrance motif. No external music assets.
const Audio := preload("res://scripts/core/combat_audio.gd")
const RATE := 16000

static func play(parent: Node, cue: String) -> void:
	if Audio.saved_percent() <= 0 or DisplayServer.get_name() == "headless":
		return
	var tune: Array = {
		"uriel_michael": [50, 57, 58, 65],
		"azrael_michael": [45, 52, 57, 56],
		"trial_resolve": [53, 56, 60, 63],
	}.get(cue, [45, 52, 55, 57])
	var samples := PackedByteArray()
	samples.resize(RATE * 4)
	for i in range(RATE * 2):
		var t := float(i) / RATE
		var signal_value := 0.0
		for j in tune.size():
			var elapsed := t - j * 0.24
			if elapsed < 0.0:
				continue
			var envelope := minf(1.0, elapsed * 42.0) * exp(-3.4 * elapsed)
			var frequency := 440.0 * pow(2.0, (float(tune[j]) - 69.0) / 12.0)
			var phase := TAU * frequency * elapsed
			signal_value += (sin(phase) + 0.22 * sin(phase * 2.01) + 0.08 * sin(phase * 3.98)) * envelope
		var tail := clampf((2.0 - t) * 7.0, 0.0, 1.0)
		samples.encode_s16(i * 2, roundi(signal_value * tail * 3800.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = samples
	var player := AudioStreamPlayer.new()
	player.stream = wave
	player.volume_db = -15.0
	player.bus = Audio.BUS
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
