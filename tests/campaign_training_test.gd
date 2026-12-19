extends SceneTree
## Run against isolated user:// storage.
const Start = preload("res://scenes/prototype_story_v24.tscn")
const Saves = preload("res://scripts/core/save_store.gd")

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)


func _button(game: Node, button_name: String) -> Button:
	return game.get("frontend_body").find_child(button_name, true, false) as Button


func _training(game: Node) -> Dictionary:
	return game.get("save_data").get("campaigns", {}).get("love_beyond", {}).get("training", {})


func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST") != "1":
		printerr("Isolate XDG_DATA_HOME and set PALEVERSE_ISOLATED_TEST=1 before running.")
		quit(2)
		return
	var save := Saves.new_save()
	save["campaigns"]["love_beyond"] = {"opening_parts_completed": 4, "party": {"active": ["asmodeus", "", ""]}}
	var game := Start.instantiate()
	root.add_child(game)
	game.set("save_data", save)
	game.call("_enter_interlude", "after_part_four")
	var train_card := _button(game, "Daily_action_train")
	_check(train_card != null and not train_card.disabled, "The daily Train card opens the campaign picker.")
	if train_card == null:
		quit(1)
		return
	train_card.pressed.emit()
	_check(_button(game, "TrainSelect_asmodeus") != null and _button(game, "TrainSelect_haniel") != null,
		"Unlocked leads appear regardless of lineup.")
	_check(_button(game, "TrainSelect_alric") == null, "Alric is not offered before Part Six.")
	var young_haniel := _button(game, "TrainSelect_haniel")
	if young_haniel == null:
		quit(1)
		return
	young_haniel.pressed.emit()
	_check(_button(game, "TrainConfirm") != null and _button(game, "TrainConfirm").disabled,
		"An unlocked character can preview a technique whose story prerequisite is unmet.")
	game.call("_train_character", "haniel")
	game.call("_train_character", "joren")
	_check(game.get("interlude_engine").state["actions_left"] == 3 and _training(game).is_empty(),
		"Locked or foreign IDs consume no action and write no progress.")

	game.call("_record_part", 6)
	game.call("_enter_interlude", "cliffside_asmodeus")
	for attempt in range(3):
		game.call("_take_interlude_action", "train")
		var alric := _button(game, "TrainSelect_alric")
		_check(alric != null, "Unlocked Alric appears while benched.")
		if alric == null:
			quit(1)
			return
		alric.pressed.emit()
		var confirm := _button(game, "TrainConfirm")
		_check(confirm != null and not confirm.disabled, "Alric can train from Asmodeus’s day.")
		if confirm == null:
			quit(1)
			return
		var token := int(game.get("training_menu_version"))
		confirm.pressed.emit()
		game.call("_train_character", "alric", token)
		_check(game.get("interlude_engine").state["actions_left"] == 2 - attempt,
			"One confirmation spends exactly one action; stale confirmations are ignored.")

	var training := _training(game)
	_check(training.get("alric", {}).get("learned", []).has("hammer_guard"), "Repeated sessions learn Alric’s move.")
	_check(int(training.get("haniel", {}).get("points", 0)) == 0
		and int(training.get("asmodeus", {}).get("points", 0)) == 0, "Training credit belongs to the selected fighter.")
	_check(game.get("current_profile")["pov"] == "asmodeus" and game.get("current_interlude_id") == "cliffside_asmodeus",
		"Training never switches the current routine.")
	var state: Dictionary = game.get("save_data")["campaigns"]["love_beyond"]
	_check(state["opening_parts_completed"] == 6 and state["party"]["active"] == ["asmodeus", "", ""],
		"Training does not advance the story or change party slots.")

	game.call("_open_training_menu")
	_button(game, "TrainSelect_asmodeus").pressed.emit()
	_check(_button(game, "TrainConfirm").disabled, "Out of actions blocks another trainee as well.")
	_button(game, "TrainCancel").pressed.emit()
	_check(_button(game, "TrainSelect_alric") != null, "Back from detail returns to the picker without spending an action.")

	game.call("_enter_interlude", "cliffside_haniel")
	game.call("_take_interlude_action", "train")
	_button(game, "TrainSelect_asmodeus").pressed.emit()
	_button(game, "TrainConfirm").pressed.emit()
	_check(int(_training(game)["asmodeus"]["points"]) == 10, "Haniel’s day can also train Asmodeus.")
	var loaded: Dictionary = Saves.load_save()["campaigns"]["love_beyond"]["training"]
	_check(loaded["alric"]["learned"].has("hammer_guard") and int(loaded["asmodeus"]["points"]) == 10,
		"Per-character unlocks and points survive reload.")
	game.free()
	print("Campaign roster training tests: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)
