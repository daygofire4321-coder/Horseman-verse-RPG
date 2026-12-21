extends RefCounted
## No-scroll team setup using the existing Pause card and game save boundary.
## Roster data is refreshed from the host on every edit; never owns a fight.

var slot := 0
var fighter := ""
var move_page := 0
var note := ""


func reset() -> void:
	slot = 0
	fighter = ""
	move_page = 0
	note = ""


func previous(page: String) -> String:
	match page:
		"team_pick", "team_members": return "team"
		"team_moves": return "team_members"
		_: return "menu"


func draw(menu: Control, page: String) -> void:
	var model: Dictionary = menu.host.call("_pause_team_data", fighter)
	if not model.get("allowed", false):
		menu._label("Team Edit", 22, menu.GOLD)
		menu._label(str(model.get("reason", "Team Edit is unavailable here.")), 14, menu.MUTED)
		_back(menu, page)
		return
	match page:
		"team_pick": _pick(menu, model)
		"team_members": _members(menu, model)
		"team_moves": _moves(menu, model)
		_: _overview(menu, model)


func _header(menu: Control, title: String, explanation: String) -> void:
	menu._label(title, 22, menu.GOLD)
	menu._label(note if note != "" else explanation, 14, Color("#ffd2aa") if note != "" else menu.MUTED)


func _overview(menu: Control, model: Dictionary) -> void:
	_header(menu, "Team Edit", "Pick a slot to swap allies, or choose Edit Moves.")
	var row: HBoxContainer = menu._buttons_row()
	for i in model.active.size():
		var id: String = model.active[i]
		var name_text := "Empty" if id == "" else str(model.names.get(id, id.capitalize()))
		var button: Button = menu._button("TeamSlot_%d" % i, "%d\n%s" % [i + 1, name_text], _pick_slot.bind(menu, i), row)
		button.custom_minimum_size.y = (52.0 if menu.compact else 60.0) * menu.metric
		button.clip_text = true
		button.accessibility_name = "Slot %d, %s" % [i + 1, name_text]
	menu._button("TeamEditMoves", "Edit Moves", _go.bind(menu, "team_members"))
	_back(menu, "team")


func _pick(menu: Control, model: Dictionary) -> void:
	_header(menu, "Choose ally for slot %d" % [slot + 1], "Picking an active ally swaps their slots.")
	var row: HBoxContainer
	for i in model.roster.size():
		var id: String = model.roster[i]
		if i % 2 == 0:
			row = menu._buttons_row()
		var name_text := str(model.names.get(id, id.capitalize()))
		var b: Button = menu._button("TeamPick_" + id, "%s%s" % [name_text, "  ✓" if model.active.has(id) else ""],
			_assign.bind(menu, id), row)
		b.disabled = model.active[slot] == id
	var footer: HBoxContainer = menu._buttons_row()
	_back(menu, "team_pick", footer)
	var clear: Button = menu._button("TeamClearSlot", "Empty Slot", _assign.bind(menu, ""), footer)
	clear.disabled = model.active[slot] == "" or model.active.count("") >= model.active.size() - 1


func _members(menu: Control, model: Dictionary) -> void:
	_header(menu, "Edit Moves", "Choose an unlocked ally, including reserves.")
	var row: HBoxContainer
	for i in model.roster.size():
		var id: String = model.roster[i]
		if i % 2 == 0:
			row = menu._buttons_row()
		var label := str(model.names.get(id, id.capitalize()))
		var b: Button = menu._button("TeamMoves_" + id, label + ("\nActive" if model.active.has(id) else "\nReserve"),
			_select_fighter.bind(menu, id), row)
		b.custom_minimum_size.y = 46 * menu.metric
		b.clip_text = true
	_back(menu, "team_members")


func _moves(menu: Control, model: Dictionary) -> void:
	if not model.roster.has(fighter):
		_members(menu, model)
		return
	var rows: Array = model.moves.filter(func(move: Dictionary) -> bool: return not move.get("locked", false))
	var has_trained := not rows.is_empty()
	rows.append_array(model.moves.filter(func(move: Dictionary) -> bool: return bool(move.get("locked", false))))
	_header(menu, "%s’s Moves" % str(model.names.get(fighter, fighter.capitalize())),
		"Tap a trained move to toggle it. Starter moves stay on." if has_trained else "Train in your daily routine to learn editable moves.")
	var physical_height: float = menu.size.y / menu.metric
	var count := 2 if physical_height < 355.0 else (3 if physical_height < 500.0 else 4)
	var pages := maxi(1, ceili(float(rows.size()) / float(count)))
	move_page = clampi(move_page, 0, pages - 1)
	for index in range(move_page * count, mini((move_page + 1) * count, rows.size())):
		var move: Dictionary = rows[index]
		var id := str(move.get("id", ""))
		var enabled: bool = move.get("enabled", false)
		var locked: bool = move.get("locked", false)
		var status := "Starter" if locked else ("On" if enabled else "Off")
		var info := _summary(move)
		var b: Button = menu._button("TeamMove_" + id, "%s (%s)  ·  %s" % [str(move.get("name", id)), info, status],
			_toggle.bind(menu, id, not enabled))
		b.disabled = locked
		b.clip_text = true
		if enabled and not locked:
			b.add_theme_color_override("font_color", Color("#d1efde"))
		b.accessibility_name = "%s. %s. %s" % [str(move.get("name", id)), info, status]
	var pager: HBoxContainer = menu._buttons_row()
	var prev: Button = menu._button("TeamMovePrev", "‹ Prev", _page.bind(menu, -1), pager)
	prev.disabled = move_page == 0
	var badge := Label.new()
	badge.text = "%d / %d" % [move_page + 1, pages]
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", menu.GOLD)
	badge.add_theme_font_size_override("font_size", roundi(14 * menu.metric))
	pager.add_child(badge)
	var next: Button = menu._button("TeamMoveNext", "Next ›", _page.bind(menu, 1), pager)
	next.disabled = move_page == pages - 1
	var footer: HBoxContainer = menu._buttons_row()
	_back(menu, "team_moves", footer)
	var show_all: Button = menu._button("TeamShowAllMoves", "Show All", _show_all.bind(menu), footer)
	show_all.disabled = not model.moves.any(func(row: Dictionary) -> bool: return not row.get("enabled", false))


func _summary(move: Dictionary) -> String:
	match str(move.get("kind", "")):
		"damage": return "%d dmg" % int(move.get("power", 0))
		"heal": return "%d heal" % int(move.get("power", 0))
		"guard": return "Guard"
		_: return "Support"


func _back(menu: Control, page: String, parent: Control = null) -> void:
	menu._button("TeamBack", "Back", _go.bind(menu, previous(page)), parent)


func _go(menu: Control, page: String) -> void:
	note = ""
	menu._render(page)


func _pick_slot(menu: Control, index: int) -> void:
	slot = index
	_go(menu, "team_pick")


func _select_fighter(menu: Control, id: String) -> void:
	fighter = id
	move_page = 0
	_go(menu, "team_moves")


func _page(menu: Control, direction: int) -> void:
	move_page += direction
	_go(menu, "team_moves")


func _assign(menu: Control, id: String) -> void:
	note = str(menu.host.call("_pause_team_assign", slot, id))
	menu._render("team" if note == "" else "team_pick")


func _toggle(menu: Control, move_id: String, enabled: bool) -> void:
	note = str(menu.host.call("_pause_team_toggle", fighter, move_id, enabled))
	menu._render("team_moves")
	var button := menu.card.find_child("TeamMove_" + move_id, true, false) as Button
	if button != null and not button.disabled:
		button.grab_focus()


func _show_all(menu: Control) -> void:
	note = str(menu.host.call("_pause_team_reset", fighter))
	menu._render("team_moves")
