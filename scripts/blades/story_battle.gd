extends RefCounted
## Self-contained Blades encounter. The story controller owns checkpoint writes;
## this engine never touches any save, including practice and Love Beyond.
const Techniques := preload("res://scripts/blades/techniques.gd")
const Adventures := preload("res://scripts/blades/adventures.gd")
const LIMIT := 100
const PARTNERS := {"clover": "Gram", "calysta": "Excalibur"}
const MODES := {
	"story": Vector2(0.75, 0.65),
	"normal": Vector2(1.0, 1.0),
	"hard": Vector2(1.12, 1.20),
	"nightmare": Vector2(1.23, 1.40),
}

var spec: Dictionary = {}
var difficulty := "normal"
var fighter := ""
var partner := ""
var enemy := ""
var outcome := "win"
var narrative := ""
var max_hp := 100
var level := 1
var damage_bonus := 0
var hp := 100
var max_target_hp := 1
var target_hp := 1
var enemy_attack := 1
var gauge := 0
var active_turns := 0
var turn := 0
var turn_limit := 0
var last_damage := 0
var last_counter := 0
var message := ""
var result := ""
var configured := false
var allow_blade := true
var known_moves: Array = []
var cooldowns: Dictionary = {}

## The initial blade state is intentional for a canon scene where its wielder
## already drew the weapon. Like practice, summons last two subsequent turns.
func configure(data: Dictionary, mode: String = "normal") -> bool:
	configured = false
	result = ""
	message = ""
	fighter = str(data.get("fighter", ""))
	partner = str(PARTNERS.get(fighter, ""))
	enemy = str(data.get("enemy", "")).strip_edges()
	outcome = str(data.get("outcome", "win"))
	narrative = str(data.get("narrative", ""))
	if partner.is_empty() or enemy.is_empty() or outcome not in ["win", "survive", "scripted_loss"]:
		return false
	var raw_hp: int = _bounded_int(data.get("enemy_hp", 0), 0, 2000)
	var raw_attack: int = _bounded_int(data.get("enemy_attack", 0), 0, 200)
	if raw_hp <= 0 or raw_attack <= 0:
		return false
	spec = data.duplicate(true)
	difficulty = mode.to_lower() if MODES.has(mode.to_lower()) else "normal"
	var scale: Vector2 = MODES[difficulty]
	level = _bounded_int(data.get("player_level", 1), 1, Adventures.MAX_LEVEL) if outcome == "win" else 1
	damage_bonus = level - 1
	max_hp = maxi(1, _bounded_int(data.get("player_hp", 100), 1, 300)) + 4 * damage_bonus
	hp = max_hp
	# Keep optional enemies relevant as the player grows; never scale a
	# scripted story encounter to new daily stats.
	if bool(data.get("daily_adventure", false)):
		raw_hp += 4 * damage_bonus
		raw_attack += int(float(damage_bonus) / 2.0)
	max_target_hp = maxi(1, roundi(raw_hp * scale.x))
	target_hp = max_target_hp
	enemy_attack = maxi(1, roundi(raw_attack * scale.y))
	turn_limit = 0 if outcome == "win" else maxi(1, _bounded_int(data.get("turns", 3), 1, 20))
	gauge = 0
	allow_blade = data.get("allow_blade", true) != false
	active_turns = 2 if allow_blade and data.get("initial_blade", false) == true else 0
	known_moves = Techniques.sanitize_known(fighter, data.get("known_moves", [])) if allow_blade and outcome != "scripted_loss" else []
	cooldowns.clear()
	turn = 0
	last_damage = 0
	last_counter = 0
	configured = true
	return true


static func _bounded_int(value: Variant, lower: int, upper: int) -> int:
	if not (value is int or value is float):
		return lower
	if value is float and not is_finite(value):
		return lower
	return int(clampf(float(value), float(lower), float(upper)))


func finished() -> bool:
	return not configured or not result.is_empty()


## Canon loss and survival are authored continuations rather than failed
## challenges. A must-win encounter that actually KOs the lead can be retried.
func success() -> bool:
	return configured and result in ["victory", "survived", "story_defeat"]


func can_activate() -> bool:
	return configured and allow_blade and not finished() and gauge == LIMIT and active_turns == 0


func unavailable(move: String) -> String:
	var entry := Techniques.definition(move)
	if bool(spec.get("always_blade", false)) and entry.get("form", "") == "normal":
		return "Unarmed only"
	return Techniques.unavailable(fighter, move, known_moves, cooldowns, active_turns > 0)

func can_use(move: String) -> bool:
	return not finished() and unavailable(move).is_empty()

func act(move: String) -> String:
	var technique := Techniques.definition(move)
	if finished() or (move not in ["strike", "guard", "activate"] and not can_use(move)):
		return ""
	if move == "activate" and not can_activate():
		return ""
	turn += 1
	last_damage = 0
	last_counter = 0
	var active_before := active_turns > 0
	var guarding := move == "guard"
	var activated := move == "activate"
	var note := ""
	if activated:
		active_turns = 2
		gauge = 0
		note = "%s answers. Blade mode: 2 turns." % partner
	elif not technique.is_empty():
		last_damage = mini(int(technique.damage) + damage_bonus, target_hp)
		target_hp -= last_damage
		note = "%s deals %d damage." % [technique.name, last_damage]
		if allow_blade and not active_before:
			gauge = mini(LIMIT, gauge + int(technique.charge))
	elif move == "strike":
		var power := (29 if fighter == "clover" and active_before else 14) + damage_bonus
		# The canon interrupt isn't an enemy the player can kill. Preserve
		# the attack and its damage without allowing a contradictory victory.
		last_damage = mini(power, target_hp - (1 if outcome == "scripted_loss" else 0))
		last_damage = maxi(0, last_damage)
		target_hp -= last_damage
		note = "Strike deals %d damage." % last_damage
		if allow_blade and not active_before:
			gauge = mini(LIMIT, gauge + 25)
	else:
		note = "You brace against the next attack."
	if target_hp > 0:
		var ward := fighter == "calysta" and active_turns > 0
		var ratio := 0.375 if guarding or ward else 1.0
		if not technique.is_empty():
			ratio = minf(ratio, float(technique.counter))
		last_counter = mini(hp, maxi(1, ceili(float(enemy_attack) * ratio)))
		hp -= last_counter
		note += " %s counters: %d HP." % [enemy, last_counter]
		if allow_blade and guarding and not active_before:
			gauge = mini(LIMIT, gauge + 35)
	if not activated and active_before:
		active_turns -= 1
	# Authored fixed-outcome encounters end promptly and unambiguously.
	if outcome == "scripted_loss" and (turn >= turn_limit or hp <= 0):
		result = "story_defeat"
		hp = 0
		note += " The story interruption ends the fight."
	elif outcome == "survive" and (turn >= turn_limit or target_hp <= 0 or hp <= 0):
		result = "survived"
		note += " The encounter moves into its story resolution."
	elif outcome == "win":
		if target_hp <= 0:
			result = "victory"
			note += " Victory!"
		elif hp <= 0:
			result = "retry"
			note += " Retry this encounter to continue."
	Techniques.tick(cooldowns, move)
	message = note
	return message
