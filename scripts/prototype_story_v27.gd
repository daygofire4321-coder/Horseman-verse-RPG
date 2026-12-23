extends "res://scripts/prototype_story_v26.gd"
## Small optional encounters, separate from authored chapter progress.
const FIELD_STORIES := "res://data/exploration/love_beyond.json"

var field_stories: Dictionary = {}
var field_action := ""
var field_visit := 0


func _ready() -> void:
	if get_viewport() is Window:
		_fit_small_window()
		if OS.has_feature("web") or OS.has_feature("mobile"):
			get_window().size_changed.connect(_fit_small_window)
	super._ready()


func _fit_small_window() -> void:
	var window := get_window()
	var narrow := OS.has_feature("mobile") or (OS.has_feature("web") and window.size.x < 920)
	var base := Vector2i(420, 380) if narrow else Vector2i(1280, 720)
	if window.content_scale_size != base:
		window.content_scale_size = base


func _daily_action_detail(id: String) -> Dictionary:
	var detail := super._daily_action_detail(id)
	if id == "explore" or id == "explore_safely":
		detail["description"] = "Look for small encounters and choose what to do. You can back out before spending an action."
		if _is_cliffside_day() and id == "explore":
			detail["description"] += " The existing outlaw route is still available here."
	return detail


func _take_interlude_action(id: String) -> void:
	if id in ["explore", "explore_safely"]:
		if _field_available(id):
			_open_field_routes(id)
		return
	super._take_interlude_action(id)


func _field_available(id: String) -> bool:
	if not interlude_mode or interlude_engine == null or not interlude_engine.can_spend_action() 			or hunt_mode or party_battle_active:
		return false
	for raw in current_profile.get("actions", []):
		if str(raw.get("id", "")) == id:
			return id in ["explore", "explore_safely"]
	return false


func _field_area() -> String:
	if _is_cliffside_day():
		return "cliffside"
	if _is_homestead_day():
		return "homestead"
	return "forest"


func _field_outcomes() -> Dictionary:
	return save_data.get("campaigns", {}).get("love_beyond", {}).get("field_outcomes", {})


func _field_note(panel: VBoxContainer, words: String) -> void:
	var paragraph := _front_label(panel, words, 16, UI_TEXT)
	paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _draw_interlude() -> void:
	# Any previously drawn choice becomes stale on returning to the routine.
	field_visit += 1
	field_action = ""
	super._draw_interlude()


func _open_field_routes(id: String) -> void:
	if not _field_available(id):
		return
	if field_stories.is_empty():
		field_stories = ContentStore.read_dictionary(FIELD_STORIES)
	field_action = id
	field_visit += 1
	var place := str(current_profile.get("location", "The Woods"))
	var panel := _party_panel("EXPLORE " + place.to_upper(), "Look around for free  •  Commit to an outing for one action")
	var area := _field_area()
	for story in field_stories.get(area, []):
		# Rarity entries belong to the newer discovery route, where their
		# party requirements, battles and rewards are actually handled.
		if story.has("rarity"):
			continue
		var key := str(story.get("id", ""))
		var entry := _front_button(panel, str(story.get("name", "")),
			Callable(self, "_open_field_story").bind(field_visit, key), 52.0)
		entry.name = "FieldStory_" + key
		entry.disabled = _field_outcomes().has(key)
		if entry.disabled:
			entry.text += "  •  Already resolved"
	if area == "cliffside" and id == "explore":
		var patrol := _front_button(panel, "SEEK OUT THE OUTLAWS  •  1 ACTION",
			Callable(self, "_follow_field_patrol").bind(field_visit), 50.0)
		patrol.name = "FieldOutlawRoute"
		patrol.disabled = int(interlude_engine.state.get("hp", 0)) <= 0
	else:
		var quiet := _front_button(panel, "TAKE A QUIET WALK  •  1 ACTION",
			Callable(self, "_finish_field_story").bind(field_visit, "", "walk"), 50.0)
		quiet.name = "FieldQuietWalk"
	_front_button(panel, "BACK TO DAILY ROUTINE", _draw_interlude, 48.0).name = "FieldCancel"


func _follow_field_patrol(ticket: int) -> void:
	if ticket != field_visit or field_action != "explore" or not _field_available(field_action) or not _is_cliffside_day():
		return
	field_visit += 1
	field_action = ""
	super._take_interlude_action("explore")


func _field_story(key: String) -> Dictionary:
	for entry in field_stories.get(_field_area(), []):
		if str(entry.get("id", "")) == key:
			return entry
	return {}


func _open_field_story(ticket: int, key: String) -> void:
	if ticket != field_visit or not _field_available(field_action) or _field_outcomes().has(key):
		return
	var story := _field_story(key)
	if story.is_empty() or story.has("rarity"):
		return
	field_visit += 1
	var panel := _party_panel(str(story["name"]).to_upper(), "Optional encounter  •  Choosing an outcome costs one action")
	_field_note(panel, str(story["intro"]))
	for choice in story.get("choices", []):
		var id := str(choice["id"])
		var action := _front_button(panel, str(choice["label"]), Callable(self, "_finish_field_story").bind(field_visit, key, id), 54.0)
		action.name = "FieldChoice_" + id
	_front_button(panel, "BACK WITHOUT SPENDING AN ACTION",
		Callable(self, "_open_field_routes").bind(field_action), 48.0).name = "FieldBack"


func _finish_field_story(ticket: int, key: String, id: String) -> void:
	if ticket != field_visit or not _field_available(field_action) or (key != "" and _field_outcomes().has(key)):
		return
	var choice: Dictionary = {}
	if key == "" and id == "walk" and not (_is_cliffside_day() and field_action == "explore"):
		if _is_cliffside_day():
			choice = {"result": "You spend a quiet hour watching ordinary life in the square."}
		else:
			choice = {"result": "You take the familiar path and bring back a useful bundle.", "supplies": 1}
	else:
		var story := _field_story(key)
		if story.has("rarity"):
			return
		for option in story.get("choices", []):
			if str(option["id"]) == id:
				choice = option
				break
	if choice.is_empty():
		return
	field_visit += 1
	var prior := save_data.duplicate(true)
	var before: Dictionary = interlude_engine.snapshot()
	interlude_engine.spend(field_action)
	var supplies := int(choice.get("supplies", 0))
	interlude_engine.state["supplies"] = int(before["supplies"]) + supplies
	interlude_engine.state["discovered"] = int(before["discovered"]) + 1
	var food := 0
	if int(choice.get("food", 0)) > 0:
		var pantry := HOUSEHOLD.read(save_data)
		food = HOUSEHOLD.add_food(pantry, int(choice["food"]))
		HOUSEHOLD.write(save_data, pantry)
	if key != "":
		var outcomes := _field_outcomes().duplicate()
		outcomes[key] = id
		_arc_save_root()["field_outcomes"] = outcomes
	last_activity_text = str(choice["result"])
	var resources: Array[String] = []
	if supplies > 0:
		resources.append("+%d Supplies" % supplies)
	if food > 0:
		resources.append("+%d Food" % food)
	elif int(choice.get("food", 0)) > 0:
		resources.append("Pantry full")
	if not _save_interlude():
		save_data = prior
		interlude_engine.state = before
		last_activity_text = "Could not save the outing. No action was spent."
	else:
		var title := str(_field_story(key).get("name", "Quiet walk")) if key != "" else "Quiet walk"
		_field_story_committed(title, resources)
	_draw_interlude()


func _field_story_committed(_title: String, resources: Array[String]) -> void:
	# The older prototype keeps its short result line without the new card.
	if not resources.is_empty():
		last_activity_text += " " + "  •  ".join(resources)
