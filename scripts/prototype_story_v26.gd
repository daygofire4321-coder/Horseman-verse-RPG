extends "res://scripts/prototype_story_v25.gd"
## Show and use the whole learned repertoire in optional party combat.


func _ready() -> void:
	super._ready()
	var reason := SaveStore.save_block_reason()
	if reason == "":
		return
	var notice := AcceptDialog.new()
	notice.name = "SaveProtectionNotice"
	notice.title = "Saving unavailable"
	notice.dialog_text = reason + "\nThe original is unchanged. Progress in this session will not be saved."
	notice.confirmed.connect(notice.queue_free)
	notice.canceled.connect(notice.queue_free)
	add_child(notice)
	notice.call_deferred("popup_centered")


func _uses_full_training_kit() -> bool:
	return true


func _battle_difficulty_with_progress(player_level: int = 1) -> Dictionary:
	var profile := super._battle_difficulty_with_progress(player_level)
	profile["trained_tactics"] = balance_region in ["cliffside", "practice"]
	return profile


func _move_action(parent: Node, move: Dictionary, prefix: String) -> void:
	super._move_action(parent, move, prefix)
	var button := parent.get_child(parent.get_child_count() - 1) as Button
	if button == null:
		return
	var tooltip := str(move.get("description", ""))
	var remaining: int = party_battle.move_cooldown_left(str(move.get("id", "")))
	if remaining > 0:
		button.disabled = true
		button.text += "  •  %d round%s" % [remaining, "" if remaining == 1 else "s"]
		tooltip += " Available again in %d round%s." % [remaining, "" if remaining == 1 else "s"]
	button.tooltip_text = tooltip.strip_edges()


func _open_training_for(trainee: String) -> void:
	if not _training_available_here() or not _training_target_allowed(trainee):
		return
	super._open_training_for(trainee)
	var back := frontend_body.find_child("TrainCancel", true, false) as Button
	if back == null:
		return
	var content := back.get_parent() as VBoxContainer
	var path: Array = training_config.get("paths", {}).get(trainee, [])
	if path.is_empty():
		return
	var learned: Array = training_engine.learned(trainee)
	var next: Dictionary = training_engine.next_move(trainee, _completed_story_part())
	var caption := _front_label(content, "TRAINING PATH", 16, UI_GOLD)
	content.move_child(caption, back.get_index())
	for entry in path:
		var move: Dictionary = entry
		var id := str(move.get("id", ""))
		var status := "LATER IN PATH"
		if learned.has(id):
			status = "LEARNED"
		elif int(move.get("unlock_after_part", 0)) > _completed_story_part():
			status = "AFTER PART %d" % int(move["unlock_after_part"])
		elif str(next.get("id", "")) == id:
			status = "NEXT"
		var row := _front_label(content, "%s  •  %s" % [str(move.get("name", id)), status], 14, UI_ICE)
		row.tooltip_text = str(move.get("description", ""))
		content.move_child(row, back.get_index())


func _party_load() -> void:
	_recover_part_sixteen_roster()
	super._party_load()


func _recover_part_sixteen_roster() -> void:
	if _completed_story_part() != 15 or not _arc_checkpoint().begins_with("16/"):
		return
	# Older builds may have saved after the line that now unlocks an ally.
	# Recover only the story events actually passed by that bookmark.
	_load_story_if_needed()
	var at := int(arc_key_index.get(_arc_checkpoint(), -1))
	if at < 0:
		return
	var love := _arc_save_root()
	for i in range(int(arc_entries.get(16, at)), at + 1):
		var flag := str(story_events[i].get("arc_flag", ""))
		if flag in ["azazel_roster_unlocked", "azrael_roster_unlocked"]:
			_arc_apply_flag(love, flag)


func _show_event() -> void:
	super._show_event()
	if not story_mode or event_index < 0 or event_index >= story_events.size():
		return
	var flag := str(story_events[event_index].get("arc_flag", ""))
	if flag == "azazel_roster_unlocked":
		subheading.text += "  •  AZAZEL UNLOCKED"
	elif flag == "azrael_roster_unlocked":
		subheading.text += "  •  AZRAEL UNLOCKED"
