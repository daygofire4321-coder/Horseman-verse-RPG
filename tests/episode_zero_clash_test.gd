extends SceneTree

const Clash := preload("res://scripts/core/episode_zero_clash.gd")
const MOTION := "paleverse/accessibility/reduced_motion"
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var prior: Variant = ProjectSettings.get_setting(MOTION, false)
	var view := SubViewport.new()
	view.size = Vector2i(818, 320)
	root.add_child(view)

	var clash := Clash.new()
	view.add_child(clash)
	var closed: Array[int] = [0]
	clash.closed.connect(func(): closed[0] += 1)
	clash.show_clash()
	clash.show_clash()
	await _frames(4)
	_check(clash.key_art != null, "The shipped cut-in artwork is imported and loaded")
	var skip := clash.get_node_or_null("SkipClash") as Button
	_check(is_instance_valid(skip) and clash.find_children("SkipClash", "Button", true, false).size() == 1,
		"Showing twice cannot create duplicate skip controls")
	if skip != null:
		_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(skip.get_global_rect()), "Skip fits shallow landscape")
		view.size = Vector2i(320, 560)
		await _frames(4)
		_check(Rect2(Vector2.ZERO, Vector2(view.size)).encloses(skip.get_global_rect()), "Skip fits phone portrait")
		_check(clash.title.get_global_rect().end.y <= clash._scene_area().position.y, "Portrait keeps the title clear of the cut-in")
		var where := skip.get_global_rect().get_center()
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = where
			event.global_position = where
			event.pressed = down
			view.push_input(event, true)
	_check(closed[0] == 1, "Real pointer skips exactly once after rotation")
	clash._finish()
	_check(closed[0] == 1, "Repeat skip cannot duplicate the callback")
	await _frames(2)
	_check(not is_instance_valid(clash), "Skip frees the overlay")

	ProjectSettings.set_setting(MOTION, true)
	var quiet := Clash.new()
	view.add_child(quiet)
	quiet.closed.connect(func(): closed[0] += 1)
	quiet.show_clash()
	_check(quiet.reduced_motion, "Clash respects Reduced Motion")
	quiet._advance(2.81)
	_check(quiet.subtitle.text == "Neither yields", "Reduced Motion preserves the visible aftermath")
	quiet.timer.custom_step(2.46)
	_check(closed[0] == 2, "Reduced Motion naturally closes with one callback")
	await _frames(2)
	_check(not is_instance_valid(quiet), "Natural completion frees the overlay")
	ProjectSettings.set_setting(MOTION, prior)
	view.free()
	# Let the audio mixer release the just-stopped storm and impact samples.
	await create_timer(0.65).timeout
	if failures == 0:
		print("EPISODE ZERO CLASH PASS: pointer after rotation, skip idempotence, reduced-motion aftermath, natural cleanup.")
	quit(int(failures != 0))
