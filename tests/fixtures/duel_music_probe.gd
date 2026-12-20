extends AudioStreamPlayer
## Allows the public build to verify the optional music stop without bundling the soundtrack.
var stopped := false

func request(cue: String) -> void:
	stopped = cue.is_empty()
