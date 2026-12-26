extends RefCounted
## Small original non-musical contact sounds for the homestead. Rendered once
## per cue and cached; no files, editor import, or private pack needed.

const RATE := 22050
const LENGTHS := {
	"water_splash": .30, "soil": .24, "garden_harvest": .18,
	"chisel": .17, "rasp": .20, "cloth": .17,
	"fishing_reel": .19, "ui_tick": .075
}
static var cache: Dictionary = {}

static func stream_for(key: String) -> AudioStreamWAV:
	if not LENGTHS.has(key): return null
	if cache.has(key): return cache[key]
	var duration := float(LENGTHS[key])
	var count := int(RATE * duration)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var slow := 0.0
	var fast := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / RATE
		var x := t / duration
		var raw := rng.randf_range(-1.0, 1.0)
		fast = lerpf(fast, raw, .32)
		slow = lerpf(slow, fast, .06)
		var textured := fast - slow
		var signal_value := 0.0
		match key:
			"water_splash":
				phase += TAU * lerpf(850.0, 240.0, x) / RATE
				signal_value = (textured * .7 + sin(phase) * .09) * exp(-x * 4.0)
				for drop in [0.29, .52, .73]:
					var age := x - float(drop)
					if age > 0.0: signal_value += sin(age * 130.0) * exp(-age * 22.0) * .12
			"soil", "garden_harvest":
				signal_value = (slow * .58 + textured * .30) * exp(-x * 5.0)
				if key == "garden_harvest": signal_value += raw * .15 * exp(-x * 14.0)
			"chisel":
				signal_value = (textured * .8 + sin(t * TAU * 390.0) * .18) * exp(-x * 13.0)
			"rasp":
				signal_value = textured * (.55 + .35 * sin(t * TAU * 43.0)) * sin(x * PI) * .75
			"cloth":
				signal_value = (fast * .35 + slow * .5) * sin(x * PI) * .48
			"fishing_reel":
				var tooth := fposmod(t * 28.0, 1.0)
				signal_value = (textured * .68 + sin(t * TAU * 720.0) * .06) * exp(-tooth * 13.0)
			"ui_tick":
				signal_value = (textured * .60 + sin(t * TAU * 850.0) * .08) * exp(-x * 9.0)
		# Both ends are click-free. Low overall amplitude leaves room for music.
		var fade := clampf(minf(t * 400.0, (duration - t) * 150.0), 0.0, 1.0)
		samples.encode_s16(i * 2, roundi(clampf(signal_value * fade * .42, -.99, .99) * 32767.0))
	var sample := AudioStreamWAV.new()
	sample.mix_rate = RATE
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.data = samples
	cache[key] = sample
	return sample
