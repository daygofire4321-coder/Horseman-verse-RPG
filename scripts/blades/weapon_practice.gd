extends RefCounted
## One practice encounter. Charge belongs to the fighter, never to their team.
const LIMIT := 100
const MAX_HP := 100
const MAX_TARGET_HP := 122
const PARTNERS := {"calysta":"Excalibur", "clover":"Gram"}
var fighter := ""
var partner := ""
var gauge := 0
var turn := 0
var hp := MAX_HP
var target_hp := MAX_TARGET_HP
var active_turns := 0

func _init(chosen: String) -> void:
	fighter = chosen
	partner = PARTNERS.get(chosen, "")

func finished() -> bool:
	return hp == 0 or target_hp == 0

func can_activate() -> bool:
	return partner != "" and not finished() and gauge == LIMIT and active_turns == 0

func act(move: String) -> String:
	if finished() or partner == "" or move not in ["strike", "guard", "activate"]:
		return ""
	if move == "activate" and not can_activate():
		return ""
	turn += 1
	var guarding := move == "guard"
	var activated := move == "activate"
	var damage := 0
	var note := ""
	if activated:
		active_turns = 2
		gauge = 0
		note = "%s answers! %s for the next 2 turns." % [partner,
			"A protective ward holds" if fighter == "calysta" else "Your strikes burn stronger"]
	elif move == "strike":
		damage = 29 if fighter == "clover" and active_turns > 0 else 14
		target_hp = maxi(0, target_hp - damage)
		note = "Strike deals %d damage." % damage
		if active_turns == 0:
			gauge = mini(LIMIT, gauge + 25)
	else:
		note = "You brace for the counter."
	if target_hp > 0:
		var incoming := 3 if guarding or (fighter == "calysta" and active_turns > 0) else 8
		hp = maxi(0, hp - incoming)
		note += " Counter: %d HP." % incoming
		if guarding and active_turns == 0:
			gauge = mini(LIMIT, gauge + 35)
	if not activated and active_turns > 0:
		active_turns -= 1
	return note
