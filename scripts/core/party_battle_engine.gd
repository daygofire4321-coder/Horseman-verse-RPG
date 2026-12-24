extends RefCounted
## Independent, non-canon three-member team-battle rules.
## The original scripted duel, bear rescue and Cliffside waves remain untouched.
const ContentStore = preload("res://scripts/core/content_store.gd")
const EncounterBalance = preload("res://scripts/core/encounter_balance.gd")
const LoveAbilities = preload("res://scripts/core/love_abilities.gd")
const BOSS_RULES := ["wyvern_dive", "azrael_gravity", "demon_feast", "tavia_duel", "false_vanguard"]
const BOSS_GUARD := {
	"id": "boss_guard", "name": "Guard", "kind": "guard", "power": 0,
	"description": "Brace for the next enemy phase. Blocks gravity slow and softens a wyvern dive."
}

var allies: Array = []
var enemies: Array = []
var reserves: Array = []
var order: Array[String] = []
var cursor := 0
var round_number := 1
var finished := false
var secret_rule := ""
var secret_round_goal := 0
var victory := false
var last_log := "The party faces a pair of wild creatures."
# Presentation-only attacker/target slot pairs, never persisted.
var last_enemy_strikes: Array[Vector2i] = []
var enemy_damage_scale := 1.0
var level_scaling_enabled := false
var track_participation := false
var household_damage_bonus := 0
var household_defense_bonus := 0
var household_speed_bonus := 0
var household_slow_resistance := 0
var trained_tactics := false
const TacticalIntel = preload("res://scripts/core/tactical_intel.gd")
var participated: Dictionary = {}

# Opt-in to the data-driven rules at battle setup. These fields, except the
# presentation receipt, form part of the optional encounter's snapshot.
var bond_enabled := false
var bond_definitions: Array = []
var bond_gauges: Dictionary = {}
var bond_used: Dictionary = {}
var bond_spent: Dictionary = {}
var ally_guards: Dictionary = {}
var bond_gain_percent := 100
var last_bond_resolution: Dictionary = {}



func setup(active_ids: Array, reserve_ids: Array, sheets: Dictionary, enemy_ids: Array, difficulty: Dictionary = {}) -> void:
	allies.clear()
	enemies.clear()
	last_enemy_strikes.clear()
	reserves.clear()
	order.clear()
	cursor = 0
	round_number = 1
	secret_rule = str(difficulty.get("secret_rule", ""))
	secret_round_goal = int(difficulty.get("secret_round_goal", 0))
	finished = false
	victory = false
	enemy_damage_scale = maxf(0.0, float(difficulty.get("enemy_damage_multiplier", 1.0)))
	level_scaling_enabled = difficulty.has("story_part")
	track_participation = bool(difficulty.get("track_participation", false))
	participated.clear()
	household_damage_bonus = int(difficulty.get("household_damage_bonus", 0))
	household_defense_bonus = clampi(int(difficulty.get("household_defense_bonus",0)),0,2)
	household_speed_bonus = clampi(int(difficulty.get("household_speed_bonus",0)),0,2)
	household_slow_resistance = clampi(int(difficulty.get("household_slow_resistance",0)),0,25)
	trained_tactics = bool(difficulty.get("trained_tactics", false))
	bond_enabled = bool(difficulty.get("bond_enabled", false))
	bond_definitions = []
	bond_gauges.clear()
	bond_used.clear()
	bond_spent.clear()
	ally_guards.clear()
	last_bond_resolution.clear()
	bond_gain_percent = clampi(int(difficulty.get("bond_gain_percent", 100)), 0, 300)
	if bond_enabled:
		var initial := clampi(int(difficulty.get("bond_starting_gauge", 100 if difficulty.get("bond_practice", false) else 0)), 0, 100)
		for raw in difficulty.get("bond_definitions", []):
			if not raw is Dictionary:
				continue
			var id := str(raw.get("id", ""))
			var pair: Array = raw.get("partners", [])
			if id.is_empty() or pair.size() != 2 or pair[0] == pair[1] or bond_gauges.has(id):
				continue
			bond_definitions.append(raw.duplicate(true))
			bond_gauges[id] = initial
	last_log = "The party faces a pair of wild creatures."
	for raw_id in active_ids:
		var id := str(raw_id)
		if id == "" or _has_id(allies, id) or allies.size() >= 3:
			continue
		var sheet: Dictionary = sheets.get(id, {})
		if not sheet.is_empty():
			allies.append(_member_from_sheet(sheet))
	for raw_id in reserve_ids:
		var id := str(raw_id)
		if id == "" or _has_id(allies, id) or _has_id(reserves, id):
			continue
		var sheet: Dictionary = sheets.get(id, {})
		if not sheet.is_empty():
			reserves.append(_member_from_sheet(sheet))
	var budget_spec: Dictionary = difficulty.get("party_budgets", {})
	var living_at_start := 0
	for member in allies:
		if int(member["hp"]) > 0:
			living_at_start += 1
	var budget: Dictionary = budget_spec.get(str(clampi(living_at_start, 1, 3)), {})
	enemy_damage_scale *= float(budget.get("damage", 1.0))
	var hp_scale := maxf(0.1, float(difficulty.get("enemy_hp_multiplier", 1.0)))
	for raw_id in enemy_ids:
		var creature: Dictionary = raw_id if raw_id is Dictionary else ContentStore.load_character(str(raw_id))
		if creature.is_empty():
			continue
		var hp := maxi(1, int(roundf(float(creature.get("max_hp", 50)) * hp_scale)))
		var foe := {
			"id":str(creature.get("id", "")), "name":str(creature.get("name", "Enemy")),
			"hp":hp, "max_hp":hp, "ai_damage":maxi(0, int(creature.get("ai", {}).get("damage", 10))),
			"level":1, "defense":0, "full_power":bool(creature.get("full_power",false)),
			"passive_spent":{}
		}
		# Earlier test battles and scripted story encounters preserve their
		# original stats unless a progression-aware story part is passed in.
		if difficulty.has("story_part"):
			foe.merge(EncounterBalance.enemy_stats(creature,
				maxi(0, int(difficulty.get("story_part", 0))), difficulty), true)
		if not budget.is_empty():
			foe["passive_damage_scale"] = float(budget.get("damage",1.0))
			foe["passive_defense_scale"] = float(budget.get("hp",1.0))
			foe["max_hp"] = maxi(1, roundi(float(foe["max_hp"]) * float(budget.get("hp", 1.0))))
			foe["hp"] = foe["max_hp"]
		if secret_rule == "forest_intruders":
			foe["passive_damage_scale"] = .35
			foe["passive_defense_scale"] = .5
		var rule := str(creature.get("boss_rule", ""))
		if rule in BOSS_RULES:
			foe["boss_rule"] = rule
		if bool(difficulty.get("tactical_matchups", false)) and secret_rule.is_empty():
			var tactics := TacticalIntel.profile(str(foe["id"]))
			if not tactics.is_empty():
				foe["tactical_profile"] = tactics
		enemies.append(foe)
	# Companion gauge is local to the encounter. Small solo fights cannot
	# be used to grind it; only practice is intentionally pre-charged.
	var threat := 0
	var boss := false
	for foe in enemies:
		threat += int(foe.get("max_hp", 0))
		boss = boss or not str(foe.get("boss_rule","")).is_empty()
	for bond: Dictionary in bond_definitions:
		if bond.get("companion", false) or str(bond.get("id","")) == "guardian_of_the_heavens":
			bond["charge_allowed"] = threat >= 150 or boss or bool(difficulty.get("bond_practice",false))
			if not bond["charge_allowed"]:
				bond_gauges[bond["id"]] = 0
	_guardian_field_mode()
	if allies.is_empty() or enemies.is_empty():
		finished = true
		victory = enemies.is_empty() and not allies.is_empty()
	else:
		_begin_round()
		var cues: Array[String] = []
		for i in range(enemies.size()):
			if str(enemies[i].get("boss_rule", "")) in BOSS_RULES:
				_boss_mark(enemies[i], _living_ally_slots(), i)
				cues.append(_boss_cue(enemies[i]))
		if not cues.is_empty():
			last_log = "\n".join(cues)


func _member_from_sheet(sheet: Dictionary) -> Dictionary:
	var maximum := maxi(1, int(sheet.get("max_hp", 100)))
	return {
		"id":str(sheet.get("id", "")), "name":str(sheet.get("name", "Ally")),
		"hp":clampi(int(sheet.get("hp", maximum)), 0, maximum), "max_hp":maximum,
		"attack":int(sheet.get("attack", 20)), "defense":int(sheet.get("defense", 20)),
		"speed":int(sheet.get("speed", 20)), "level":int(sheet.get("level", 1)),
		"moves":(sheet.get("battle_moves", sheet.get("moves", [])) if trained_tactics else sheet.get("moves", [])).duplicate(true),
		"cooldowns": {}, "ward": 0,
		"items":sheet.get("item_slot_details", [{}, {}, {}]).duplicate(true),
		"damage_reduction":maxi(0, int(sheet.get("damage_reduction", 0))),
		"guard":false, "ability":sheet.get("ability", {}).duplicate(true),
		"inherited_power":str(sheet.get("inherited_power","")),
		"full_power":bool(sheet.get("full_power",false)), "passive_spent":{}
	}


func _has_id(members: Array, id: String) -> bool:
	for member in members:
		if str(member.get("id", "")) == id:
			return true
	return false


func _speed_sort(a: Dictionary, b: Dictionary) -> bool:
	if int(a["speed"]) == int(b["speed"]):
		return str(a["id"]) < str(b["id"])
	return int(a["speed"]) > int(b["speed"])


func _begin_round() -> void:
	if finished:
		return
	bond_spent.clear()
	var ready: Array = []
	for member in allies:
		if int(member.get("hp", 0)) > 0:
			ready.append({"id":str(member["id"]), "speed": effective_speed(member)})
	ready.sort_custom(Callable(self, "_speed_sort"))
	order.clear()
	for entry in ready:
		order.append(str(entry["id"]))
	cursor = 0
	if order.is_empty():
		finished = true
		victory = false


func effective_speed(member: Dictionary) -> int:
	var value := int(member.get("speed", 0))
	if _household_member(member):value+=household_speed_bonus
	if int(member.get("boss_slow_round", 0)) == round_number:
		value = maxi(0, value - int(member.get("boss_slow_penalty", 0)))
	return value


func _household_member(member:Dictionary)->bool:
	return str(member.get("id","")) in ["asmodeus","haniel"]

func _apply_slow(member:Dictionary,penalty:int)->bool:
	var resisted:=_household_member(member) and household_slow_resistance>0
	member["boss_slow_round"]=round_number+1
	member["boss_slow_penalty"]=maxi(1,ceili(float(penalty)*(100-household_slow_resistance)/100.0)) if resisted else penalty
	return resisted

func current_actor() -> Dictionary:
	if finished or cursor < 0 or cursor >= order.size():
		return {}
	var id: String = order[cursor]
	if bond_spent.has(id):
		return {}
	for member in allies:
		if str(member.get("id", "")) == id and int(member.get("hp", 0)) > 0:
			return member
	return {}


func next_ally_name() -> String:
	# Only advertise a guaranteed ally from the current round. When none
	# remain, enemies act before the next round's order is recomputed.
	if current_actor().is_empty():
		return ""
	for slot in range(cursor + 1, order.size()):
		if bond_spent.has(order[slot]):
			continue
		for member in allies:
			if str(member.get("id", "")) == order[slot] and int(member.get("hp", 0)) > 0:
				return str(member.get("name", ""))
	return ""


func current_moves() -> Array:
	var actor: Dictionary = current_actor()
	var available: Array = []
	for move in actor.get("moves", []):
		if not move.is_empty():
			available.append(move)
	# Every fighter can respond to a telegraph, even if their normal kit
	# includes no Guard. Do not change non-boss kits or older balance curves.
	if not actor.is_empty() and _has_living_boss():
		var can_guard := false
		for move in available:
			if str(move.get("kind", "")) == "guard" and move_cooldown_left(str(move.get("id", ""))) == 0:
				can_guard = true
				break
		if not can_guard:
			available.append(BOSS_GUARD.duplicate(true))
	return available


func _find_move(move_id: String) -> Dictionary:
	for move in current_moves():
		if str(move.get("id", "")) == move_id:
			return move
	return {}


func move_cooldown_left(move_id: String) -> int:
	if not trained_tactics:
		return 0
	var actor := current_actor()
	return maxi(0, int(actor.get("cooldowns", {}).get(move_id, 0)) - round_number)


func _move_effect(move: Dictionary, key: String, maximum: int) -> int:
	return clampi(int(move.get(key, 0)), 0, maximum) if trained_tactics else 0


func targets(move_id: String) -> Array[int]:
	var move: Dictionary = _find_move(move_id)
	var valid: Array[int] = []
	if move.is_empty() or move_cooldown_left(move_id) > 0:
		return valid
	var kind := str(move.get("kind", "damage"))
	var pool: Array = allies if kind == "heal" else enemies
	for i in range(pool.size()):
		if int(pool[i].get("hp", 0)) > 0:
			valid.append(i)
	return valid


func use_move(move_id: String, target_index: int = -1) -> Dictionary:
	var actor: Dictionary = current_actor()
	var move: Dictionary = _find_move(move_id)
	if actor.is_empty() or move.is_empty():
		return {"ok":false, "message":"That move is unavailable."}
	if move_cooldown_left(move_id) > 0:
		return {"ok":false, "message":"That technique is still recovering."}
	var kind := str(move.get("kind", "damage"))
	if not ["damage", "heal", "guard"].has(kind):
		return {"ok":false, "message":"Unsupported move type."}
	if kind != "guard" and not targets(move_id).has(target_index):
		return {"ok":false, "message":"Choose a living target first."}

	var power := maxi(0, int(move.get("power", 0)))
	var log_line := ""
	var passive_notes:Array[String]=[]
	if kind == "damage":
		var foe: Dictionary = enemies[target_index]
		# Prototype ATK stat gives a modest boost on top of the move's power.
		var attack_bonus := maxi(0, int((int(actor.get("attack", 20)) - 20) / 5))
		# Higher-level opponents withstand a little more damage, while
		# grinding player levels and stronger learned moves remain useful.
		var level_bonus := maxi(0, int(actor.get("level", 1)) - 1) if level_scaling_enabled else 0
		var enemy_armor := maxi(0, int(foe.get("defense", 0)) - _move_effect(move, "pierce", 20))
		var food_bonus := household_damage_bonus if str(actor["id"]) in ["asmodeus", "haniel"] else 0
		var expose := int(foe.get("exposed", 0))
		var direct_power := LoveAbilities.attack(actor,power+attack_bonus+level_bonus,round_number,move_id,false,passive_notes) if power>0 else 0
		var damage := maxi(1,direct_power+food_bonus+expose-enemy_armor) if direct_power>0 else 0
		if secret_rule == "militia_gate" and foe["id"] == "militia_guard" and int(enemies[0]["hp"]) > 0:
			damage = maxi(1, ceili(damage * 0.65))
		if damage > 0 and foe.get("boss_rule") == "tavia_duel" and foe.get("boss_phase") == "marked" and _move_effect(move, "pierce", 20) == 0:
			damage = maxi(1, ceili(damage * 0.82))
		if damage > 0 and foe.get("boss_rule") == "false_vanguard" and _vanguard_formation():
			damage = maxi(1, ceili(damage * 0.72)) if _move_effect(move, "pierce", 20) == 0 else damage
		if damage > 0 and foe.get("boss_rule") == "wyvern_dive" and foe.get("boss_phase") == "grounded":
			damage += maxi(1, floori(float(damage) * 0.35))
		var response := ""
		if foe.get("boss_rule") == "false_vanguard" and _vanguard_formation():
			response = " The formation covers its commander."
		elif foe.get("boss_rule") == "tavia_duel" and foe.get("boss_phase") == "marked":
			response = " Tavia meets the strike in a defensive stance."
		var tactical: Dictionary = foe.get("tactical_profile", {})
		if damage > 0:
			var pierces := _move_effect(move, "pierce", 20) > 0
			if move_id in tactical.get("counter_moves", []) or (pierces and int(tactical.get("bonus_percent", 0)) > 0 and str(foe["id"]) in ["bandit_shield", "bandit_heavy"]):
				var bonus := maxi(1, floori(float(damage) * float(tactical.get("bonus_percent", 0)) / 100.0))
				damage += bonus
				response += " Counter hit (+%d)." % bonus
			if not pierces:
				for defender: Dictionary in enemies:
					var cover := int(defender.get("tactical_profile", {}).get("protect_percent", 0))
					if defender != foe and int(defender["hp"]) > 0 and cover > 0 and int(defender.get("cover_round", -1)) != round_number:
						defender["cover_round"] = round_number
						damage = maxi(1, ceili(float(damage) * (100 - cover) / 100.0))
						response += " %s covers an ally." % defender["name"]
						break
			if foe.get("boss_phase") == "marked" and move_id in tactical.get("interrupt_moves", []) and not bool(foe.get("dive_chilled", false)):
				foe["dive_chilled"] = true
				response += " The ice chills the coming dive."
		damage=LoveAbilities.defend(foe,damage,round_number,bool(foe.get("guard",false)),true,passive_notes)
		var dealt := mini(damage, int(foe["hp"]))
		if damage > 0:
			foe["exposed"] = 0
			foe["hp"] = maxi(0, int(foe["hp"]) - damage)
			LoveAbilities.recover(foe,true,passive_notes)
		log_line = "%s used %s on %s%s." % [actor["name"], move.get("name", move_id), foe["name"],
			(": %d damage" % dealt) if power > 0 else ""]
		log_line += response
		var siphon := _move_effect(move, "life_steal_percent", 60)
		if siphon > 0 and dealt > 0:
			var restored := mini(int(actor["max_hp"]) - int(actor["hp"]), ceili(float(dealt * siphon) / 100.0))
			actor["hp"] = int(actor["hp"]) + restored
			log_line += " %s restores %d HP through the siphon." % [actor["name"], restored]
		if secret_rule == "militia_gate" and foe["id"] == "militia_guard" and int(enemies[0]["hp"]) > 0:
			log_line += " The captain covers his guard."
		if dealt > 0 and bond_enabled:
			_charge_bond_attack(str(actor["id"]), foe)
			_charge_companion(str(actor["id"]), dealt)
		if int(foe["hp"]) > 0:
			for effect in ["scorch", "expose", "weaken_percent"]:
				var amount := _move_effect(move, effect, 60)
				if amount > 0:
					var field := "exposed" if effect == "expose" else str(effect)
					foe[field] = maxi(int(foe.get(field, 0)), amount)
					var labels := {"scorch": "scorched", "expose": "opened up", "weaken_percent": "off balance"}
					log_line += " %s is %s." % [foe["name"], labels[effect]]
		var splash := _move_effect(move, "splash", 20)
		if splash > 0:
			for i in range(enemies.size()):
				var next: Dictionary = enemies[i]
				if i != target_index and int(next["hp"]) > 0:
					var grazed := mini(LoveAbilities.defend(next,splash,round_number,bool(next.get("guard",false)),true,passive_notes),int(next["hp"]))
					next["hp"] = int(next["hp"]) - grazed
					LoveAbilities.recover(next,true,passive_notes)
					log_line += " %s takes %d splash damage." % [next["name"], grazed]
					break
	elif kind == "heal":
		var friend: Dictionary = allies[target_index]
		var ward := _move_effect(move, "ward_percent", 80)
		if ward > 0:
			friend["ward"] = maxi(int(friend.get("ward", 0)), ward)
			log_line = "%s wards %s for the next enemy phase." % [actor["name"], friend["name"]]
		else:
			if int(friend["hp"])<int(friend["max_hp"]):
				power=LoveAbilities.heal_power(actor,power,false,passive_notes)
			var restored: int = mini(power, int(friend["max_hp"]) - int(friend["hp"]))
			friend["hp"] = int(friend["hp"]) + restored
			log_line = "%s healed %s for %d HP." % [actor["name"], friend["name"], restored]
			if restored > 0:
				_charge_bond_pair(str(actor["id"]), str(friend["id"]), _scaled_bond_gain(12))
				_charge_companion(str(actor["id"]), restored)
	else:
		actor["guard"] = true
		var extra_ward := _move_effect(move, "ward_percent", 80)
		actor["ward"] = maxi(int(actor.get("ward", 0)), extra_ward)
		log_line = "%s takes a guarded stance." % actor["name"]
	var recovers := _move_effect(move, "cooldown", 5)
	if recovers > 0:
		actor["cooldowns"][move_id] = round_number + recovers + 1
	last_log = log_line
	if not passive_notes.is_empty():last_log+="\n"+" • ".join(passive_notes)
	_advance_after_action()
	return {"ok":true, "message":last_log, "finished":finished, "victory":victory}



func _living_member(id: String) -> Dictionary:
	if not id.is_empty():
		for member in allies:
			if str(member.get("id", "")) == id and int(member.get("hp", 0)) > 0:
				return member
	return {}


func _bond_partner(definition: Dictionary, actor_id: String) -> String:
	var pair: Array = definition.get("partners", [])
	if pair.size() != 2 or not pair.has(actor_id):
		return ""
	return str(pair[1] if pair[0] == actor_id else pair[0])


func _scaled_bond_gain(base: int) -> int:
	return roundi(float(base * bond_gain_percent) / 100.0)


func _charge_bond_pair(actor_id: String, partner_id: String, amount: int, guard_charge := false) -> int:
	if not bond_enabled or actor_id == partner_id or amount <= 0:
		return 0
	var awarded := 0
	for definition in bond_definitions:
		if definition.get("id","") == "guardian_of_the_heavens" and (not guard_charge or not definition.get("guardian_fielded",false)):
			continue
		if _bond_partner(definition, actor_id) == partner_id:
			awarded += _add_bond_gauge(str(definition["id"]), amount)
	return awarded


func _add_bond_gauge(id: String, amount: int) -> int:
	if bond_used.has(id) or amount <= 0:
		return 0
	if id == "guardian_of_the_heavens":
		for definition: Dictionary in bond_definitions:
			if definition.get("id","") == id and not definition.get("charge_allowed",false):
				return 0
	var before := clampi(int(bond_gauges.get(id, 0)), 0, 100)
	var after := mini(100, before + amount)
	bond_gauges[id] = after
	return after - before


func _charge_bond_attack(actor_id: String, foe: Dictionary) -> void:
	# A direct hit is one action. If it finishes a foe the partner personally
	# hit earlier in this fight, use the shared-defeat award instead (+10).
	# Splash and end-of-phase damage do not enter this path.
	var hit_by: Dictionary = foe.get("bond_hit_by", {})
	var chosen := ""
	var chosen_defeat := false
	var chosen_gauge := -1
	for definition in bond_definitions:
		var id := str(definition["id"])
		if id == "guardian_of_the_heavens": continue # dedicated meaningful-action gauge below
		var gauge := int(bond_gauges.get(id, 0))
		var partner_id := _bond_partner(definition, actor_id)
		if _living_member(partner_id).is_empty() or bond_used.has(id) or gauge >= 100:
			continue
		var shared_defeat := int(foe["hp"]) == 0 and hit_by.has(partner_id)
		# One gauge award per action even when the acting fighter has two
		# bonds. Prefer the pair who earned a shared defeat, then the pair
		# closest to ready; configuration order breaks ties.
		if chosen.is_empty() or (shared_defeat and not chosen_defeat) or (shared_defeat == chosen_defeat and gauge > chosen_gauge):
			chosen = id
			chosen_defeat = shared_defeat
			chosen_gauge = gauge
	if not chosen.is_empty():
		var amount := _scaled_bond_gain(8)
		_add_bond_gauge(chosen, maxi(amount, 10) if chosen_defeat else amount)
	hit_by[actor_id] = true
	foe["bond_hit_by"] = hit_by


# Only meaningful Haniel actions charge this separate gauge (25% for
# direct damage/healing of at least 8 HP). No guard-spam, items, splash,
# overheal or other character's actions. Each battle starts empty.
func _charge_companion(actor_id: String, actual: int) -> void:
	if not bond_enabled or actual < 8: return
	for definition: Dictionary in bond_definitions:
		if definition.get("id","") != "guardian_of_the_heavens" or not definition.get("charge_allowed",false): continue
		if definition.get("guardian_fielded",false):
			if actor_id in ["haniel","household_wyvern"] and not _living_member(_bond_partner(definition,actor_id)).is_empty():
				_add_bond_gauge(str(definition["id"]),20)
		elif actor_id == "haniel":
			_add_bond_gauge(str(definition["id"]),25)

func _guardian_field_mode(force := false) -> void:
	# Once fielded, even if knocked out or swapped back to the reserves,
	# he cannot reappear as a free extra action until a fresh outing.
	if not force and not _has_id(allies,"household_wyvern"): return
	for definition: Dictionary in bond_definitions:
		if definition.get("id","") != "guardian_of_the_heavens": continue
		definition["guardian_fielded"] = true
		definition["companion"] = false
		definition["power"] = 38
		definition["ward"] = 24
		definition["preview"] = "38 base damage to all foes; 24% ward for living allies. Both Haniel and the wyvern spend their turns."

func bond_options() -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	var actor := current_actor()
	if not bond_enabled or actor.is_empty():
		return options
	var actor_id := str(actor["id"])
	for definition in bond_definitions:
		var partner_id := _bond_partner(definition, actor_id)
		if partner_id.is_empty():
			continue
		var id := str(definition["id"])
		var gauge := clampi(int(bond_gauges.get(id, 0)), 0, 100)
		var reason := ""
		var companion: bool = bool(definition.get("companion",false))
		var remaining := companion or (order.find(partner_id) > cursor and not bond_spent.has(partner_id))
		var partner := _living_member(partner_id)
		if id == "guardian_of_the_heavens" and not definition.get("charge_allowed",false):
			reason = "Needs a challenging encounter."
		elif partner.is_empty() and not companion:
			var active := _has_id(allies, partner_id)
			reason = "Partner is down." if active else "Partner is not in the active party."
		elif bond_used.has(id):
			reason = "Already used this battle."
		elif not remaining:
			reason = "Both turns must be unused this round."
		elif gauge < 100:
			reason = "Bond Gauge is not full."
		var option: Dictionary = definition.duplicate(true)
		if id == "guardian_of_the_heavens" and not companion:
			option["partner_name"] = str(partner.get("name","Haniel" if partner_id=="haniel" else definition.get("partner_name","Wyvern")))
		option.merge({"partner_id": partner_id, "gauge": gauge, "ready": reason.is_empty(),
			"reason": reason, "turns_ready": (companion or not partner.is_empty()) and remaining}, true)
		options.append(option)
	return options


func _bond_option(id: String) -> Dictionary:
	for option in bond_options():
		if str(option.get("id", "")) == id:
			return option
	return {}


func bond_targets(id: String) -> Array[int]:
	var valid: Array[int] = []
	var option := _bond_option(id)
	if not bool(option.get("ready", false)):
		return valid
	for i in range(enemies.size()):
		if int(enemies[i].get("hp", 0)) > 0:
			valid.append(i)
	return valid


func _bond_damage(option: Dictionary, actor: Dictionary, partner: Dictionary, foe: Dictionary) -> int:
	var power := clampi(int(option.get("power", 0)), 0, 150)
	if power == 0:
		return 0
	var bonus := 0
	for member in [actor, partner]:
		bonus += maxi(0, int((int(member.get("attack", 20)) - 20) / 5))
		if level_scaling_enabled:
			bonus += maxi(0, int(member.get("level", 1)) - 1)
		if str(member.get("id", "")) in ["asmodeus", "haniel"]:
			bonus += household_damage_bonus
	var armor := maxi(0, int(foe.get("defense", 0)) - clampi(int(option.get("pierce", 0)), 0, 20))
	var damage := maxi(1, power + bonus - armor + int(foe.get("exposed", 0)))
	if foe.get("boss_rule") == "wyvern_dive" and foe.get("boss_phase") == "grounded":
		damage += maxi(1, floori(float(damage) * 0.35))
	return damage


func use_bond(id: String, target_index: int = -1) -> Dictionary:
	var option := _bond_option(id)
	if not bool(option.get("ready", false)):
		return {"ok": false, "message": str(option.get("reason", "That Bond Ultimate is unavailable."))}
	var targets_now := bond_targets(id)
	var targeting := str(option.get("target", "single"))
	if targeting == "single":
		if not targets_now.has(target_index):
			return {"ok": false, "message": "Choose a living enemy first."}
		targets_now.assign([target_index])
	elif targeting != "all" or targets_now.is_empty():
		return {"ok": false, "message": "No valid targets remain."}

	var actor := current_actor()
	var actor_id := str(actor["id"])
	var partner_id := str(option["partner_id"])
	var companion: bool = bool(option.get("companion",false))
	var partner := _living_member(partner_id)
	if companion:
		partner = {"id":partner_id,"name":str(option.get("partner_name","Wyvern")),"attack":20,"level":1}
	# All validation precedes mutation. _advance_after_action skips the
	# partner in place, preserving all intervening turns and cooldowns.
	bond_gauges[id] = 0
	bond_used[id] = true
	bond_spent[actor_id] = true
	if not companion:
		bond_spent[partner_id] = true
		if track_participation:
			participated[partner_id] = true
	var messages: Array[String] = ["%s and %s used %s." % [actor["name"], partner["name"], option.get("name", id)]]
	var enemy_deltas := {}
	var ally_deltas := {}
	var passive_notes:Array[String]=[]
	for index in targets_now:
		var foe: Dictionary = enemies[index]
		var hp := int(foe["hp"])
		var damage := mini(hp, LoveAbilities.defend(foe,_bond_damage(option,actor,partner,foe),round_number,bool(foe.get("guard",false)),true,passive_notes))
		if damage > 0:
			foe["exposed"] = 0
			foe["hp"] = hp - damage
			LoveAbilities.recover(foe,true,passive_notes)
			enemy_deltas[index] = -damage
			messages.append("%s takes %d damage." % [foe["name"], damage])
		if int(foe["hp"]) > 0:
			var expose := clampi(int(option.get("expose", 0)), 0, 60)
			var weaken := clampi(int(option.get("weaken_percent", 0)), 0, 60)
			if expose > 0:
				foe["exposed"] = maxi(int(foe.get("exposed", 0)), expose)
			if weaken > 0:
				foe["weaken_percent"] = maxi(int(foe.get("weaken_percent", 0)), weaken)
	var ward := clampi(int(option.get("ward", 0)), 0, 80)
	var heal := clampi(int(option.get("heal", 0)), 0, 100)
	for index in _living_ally_slots():
		var member: Dictionary = allies[index]
		var healed := mini(heal, maxi(0, int(member["max_hp"]) - int(member["hp"])))
		if healed > 0:
			member["hp"] = int(member["hp"]) + healed
			ally_deltas[index] = healed
			messages.append("%s recovers %d HP." % [member["name"], healed])
		if ward > 0:
			member["ward"] = maxi(int(member.get("ward", 0)), ward)
	last_bond_resolution = {"id": id, "actor_id": actor_id, "partner_id": partner_id,
		"target_index": target_index, "enemy_deltas": enemy_deltas, "ally_deltas": ally_deltas}
	last_log = " ".join(messages)
	if not passive_notes.is_empty():last_log+="\n"+" • ".join(passive_notes)
	_advance_after_action()
	return {"ok": true, "message": last_log, "finished": finished, "victory": victory}


func guard_ally_targets() -> Array[int]:
	var valid: Array[int] = []
	var actor := current_actor()
	if not bond_enabled or actor.is_empty():
		return valid
	for i in _living_ally_slots():
		var target_id := str(allies[i]["id"])
		if target_id != str(actor["id"]) and not ally_guards.has(target_id):
			valid.append(i)
	return valid


func guard_ally(target_index: int) -> Dictionary:
	if not guard_ally_targets().has(target_index):
		return {"ok": false, "message": "Choose another living ally who isn't already covered."}
	var actor := current_actor()
	var target: Dictionary = allies[target_index]
	ally_guards[str(target["id"])] = str(actor["id"])
	last_log = "%s guards %s against the next hit this round." % [actor["name"], target["name"]]
	_advance_after_action()
	return {"ok": true, "message": last_log, "finished": finished, "victory": victory}


func usable_food_slots() -> Array[int]:
	var valid: Array[int] = []
	var actor: Dictionary = current_actor()
	var items: Array = actor.get("items", [])
	for i in range(items.size()):
		var item: Dictionary = items[i]
		if str(item.get("category", "")) == "consumable" and int(item.get("heal", 0)) > 0:
			valid.append(i)
	return valid


func food_targets(slot_index: int) -> Array[int]:
	var valid: Array[int] = []
	if not usable_food_slots().has(slot_index):
		return valid
	for i in range(allies.size()):
		var member: Dictionary = allies[i]
		if int(member.get("hp", 0)) > 0 and int(member.get("hp", 0)) < int(member.get("max_hp", 0)):
			valid.append(i)
	return valid


func use_food(slot_index: int, target_index: int) -> Dictionary:
	var actor: Dictionary = current_actor()
	if actor.is_empty() or not usable_food_slots().has(slot_index):
		return {"ok":false, "message":"No healing supply is equipped in that slot."}
	if not food_targets(slot_index).has(target_index):
		return {"ok":false, "message":"Choose a living, wounded ally."}
	var items: Array = actor.get("items", [])
	var food: Dictionary = items[slot_index]
	var friend: Dictionary = allies[target_index]
	var amount := mini(maxi(0, int(food.get("heal", 0))), int(friend.get("max_hp", 0)) - int(friend.get("hp", 0)))
	friend["hp"] = int(friend["hp"]) + amount
	items[slot_index] = {}
	actor["items"] = items
	if amount > 0:
		_charge_bond_pair(str(actor["id"]), str(friend["id"]), _scaled_bond_gain(12))
	last_log = "%s used %s on %s, restoring %d HP." % [
		actor.get("name", ""), food.get("name", "food"), friend.get("name", ""), amount]
	_advance_after_action()
	return {"ok":true, "message":last_log, "finished":finished, "victory":victory}


func switch_with_reserve(reserve_id: String) -> Dictionary:
	var actor: Dictionary = current_actor()
	if actor.is_empty() or actor.get("id") == "tavia_guest":
		return {"ok":false, "message":"The guest stays with this formation."}
	var reserve_index := -1
	for i in range(reserves.size()):
		if str(reserves[i].get("id", "")) == reserve_id and int(reserves[i].get("hp", 0)) > 0:
			reserve_index = i
			break
	if reserve_index < 0:
		return {"ok":false, "message":"That reserve character is not available."}
	var position := -1
	for i in range(allies.size()):
		if str(allies[i].get("id", "")) == str(actor.get("id", "")):
			position = i
			break
	if position < 0:
		return {"ok":false, "message":"Active party member missing."}
	# Leaving the field cancels any coverage given to this character.
	# A substitute does not inherit it, even if occupying the same slot.
	ally_guards.erase(str(actor["id"]))
	var substitute: Dictionary = reserves[reserve_index]
	allies[position] = substitute
	reserves[reserve_index] = actor
	_guardian_field_mode()
	last_log = "%s switches out for %s. The switch uses this turn." % [actor["name"], substitute["name"]]
	_advance_after_action()
	return {"ok":true, "message":last_log, "finished":finished, "victory":victory}


func _advance_after_action() -> void:
	last_enemy_strikes.clear()
	if track_participation and cursor >= 0 and cursor < order.size():
		# The round order still holds the acting ID even after a reserve switch.
		participated[order[cursor]] = true
	if _enemies_defeated():
		finished = true
		victory = true
		return
	cursor += 1
	while cursor < order.size() and current_actor().is_empty():
		cursor += 1
	if cursor >= order.size():
		_enemy_phase()
		if not finished:
			round_number += 1
			_begin_round()


func _enemies_defeated() -> bool:
	for enemy in enemies:
		if int(enemy.get("hp", 0)) > 0:
			return false
	return true


func _enemy_phase() -> void:
	var messages: Array[String] = [last_log]
	for foe_index in range(enemies.size()):
		var foe: Dictionary = enemies[foe_index]
		if int(foe.get("hp", 0)) <= 0:
			continue
		var scorch := mini(int(foe.get("scorch", 0)), int(foe["hp"]))
		if scorch > 0:
			foe["hp"] = int(foe["hp"]) - scorch
			foe["scorch"] = 0
			messages.append("%s takes %d ember damage." % [foe["name"], scorch])
			if int(foe["hp"]) <= 0:
				continue
		var survivors := _living_ally_slots()
		if survivors.is_empty():
			break
		var rule := str(foe.get("boss_rule", ""))
		var phase := str(foe.get("boss_phase", ""))
		var feast := rule == "demon_feast" and phase == "marked"
		var tavia_signature := rule == "tavia_duel" and phase == "marked"
		if rule in BOSS_RULES and phase != "marked" and rule not in ["demon_feast","tavia_duel"]:
			# The grounded round closes with a fresh tell instead of an
			# unannounced hit, giving wounded teams a clear recovery window.
			_boss_mark(foe, survivors, foe_index)
			messages.append(_boss_cue(foe))
			continue
		# Stable target rotation for ordinary foes. The telegraph stays on
		# the marked slot if its occupant switches, and misses a vacant slot.
		var target_index: int = survivors[(round_number - 1 + foe_index) % survivors.size()]
		if secret_rule == "alric_visitors" and survivors.size() == 2:
			# The leader pressures the unarmored archer while his crew occupies Alric.
			target_index = 0 if foe_index == 0 else 1
		if rule in BOSS_RULES and (rule not in ["demon_feast","tavia_duel"] or feast or tavia_signature):
			target_index = int(foe.get("boss_target_slot", -1))
			foe["boss_phase"] = "grounded" if rule == "wyvern_dive" else "reset"
			if not survivors.has(target_index):
				messages.append("%s's attack hits the empty mark." % foe["name"])
				continue
		if foe.get("id") == "false_vanguard_outlaw" and _vanguard_formation():
			# The commander directs the remaining impostors toward one front.
			var commander: Dictionary = enemies[0]
			var mark := int(commander.get("boss_target_slot", -1))
			if survivors.has(mark):
				target_index = mark
		var victim: Dictionary = allies[target_index]
		var victim_id := str(victim["id"])
		var protector_id := str(ally_guards.get(victim_id, ""))
		var protector: Dictionary = _living_member(protector_id)
		var self_guard := bool(victim.get("guard", false))
		var covered := not protector.is_empty()
		var is_guarding := self_guard or covered
		var weaken := float(foe.get("weaken_percent", 0)) / 100.0
		foe["weaken_percent"] = 0
		var secret_charge := (secret_rule in ["uriel_michael", "azrael_michael"] and round_number % 3 == 0) or (secret_rule == "joren_spar" and round_number % 3 == 0)
		var force := 1.45 if rule == "wyvern_dive" else (1.16 if rule == "azrael_gravity" else (1.35 if feast else 1.0))
		if rule == "tavia_duel": force = 1.55 if tavia_signature else 0.42
		if rule == "false_vanguard": force = 1.0 if _vanguard_formation() else 1.65
		if bool(foe.get("dive_chilled", false)) and rule == "wyvern_dive":
			force *= 1.0 - float(foe.get("tactical_profile", {}).get("interrupt_percent", 0)) / 100.0
			foe["dive_chilled"] = false
			messages.append("The chilled dive loses force.")
		if secret_charge:
			force = 2.0 if secret_rule == "azrael_michael" and int(foe["hp"]) * 2 <= int(foe["max_hp"]) else 1.65
		if secret_rule == "militia_gate" and foe["id"] == "militia_guard" and round_number % 2 == 0 and not is_guarding:
			force *= 0.66
			if _apply_slow(victim,8):messages.append("Herbal resistance softens the slowing strike.")
		var passive_notes:Array[String]=[]
		var base:=int(foe.get("ai_damage",10))
		var attack_bonus:=LoveAbilities.attack(foe,base,round_number,"",true,passive_notes)-base if enemy_damage_scale>0 else 0
		# Scaling already affects native damage; do not scale fixed passives twice.
		var raw := int(roundf((float(base)*enemy_damage_scale+attack_bonus)*(1.0-weaken)*force))
		var defense_reduction := maxi(0, int((int(victim.get("defense", 20)) - 20) / 6))
		if _household_member(victim):defense_reduction+=household_defense_bonus
		var ward_reduction := maxi(0, int(victim.get("damage_reduction", 0)))
		var taken := maxi(1, raw - defense_reduction - ward_reduction)
		var guard_power := 76 if secret_charge else (72 if rule in ["wyvern_dive","false_vanguard"] or feast or tavia_signature else 50)
		var prior_percent := maxi(guard_power if self_guard else 0, int(victim.get("ward", 0)))
		var unprotected := maxi(1, ceili(float(taken * (100 - prior_percent)) / 100.0))
		var guard_percent := maxi(guard_power if is_guarding else 0, int(victim.get("ward", 0)))
		if guard_percent > 0:
			taken = maxi(1, ceili(float(taken * (100 - guard_percent)) / 100.0))
		if not protector_id.is_empty():
			ally_guards.erase(victim_id)
		if covered and (taken < unprotected or (rule == "azrael_gravity" and not self_guard)):
			var earned := _charge_bond_pair(protector_id, victim_id, 10, true)
			messages.append("%s blocks for %s%s." % [protector["name"], victim["name"],
				" (+%d Bond)" % earned if earned > 0 else ""])
		# Guard/Bond/item eligibility is determined by actual cover before a
		# passive can change the receiving unit’s final damage.
		var intercepted:=covered and taken<unprotected
		taken=LoveAbilities.defend(victim,taken,round_number,self_guard,false,passive_notes)
		var actual_taken := mini(taken, int(victim["hp"]))
		victim["hp"] = maxi(0, int(victim["hp"]) - taken)
		LoveAbilities.recover(victim,false,passive_notes)
		# Only an actual intercepted attack qualifies; state is on the battle
		# member, so swapping and saving cannot reset the one-time trigger.
		if intercepted and int(victim["hp"]) > 0 and not protector.get("vanguard_protection_used", false):
			for item: Dictionary in protector.get("items", []):
				if item.get("id") == "vanguards_insignia":
					protector["vanguard_protection_used"] = true
					var restored := mini(int(victim["max_hp"]) - int(victim["hp"]), maxi(1, roundi(int(victim["max_hp"]) * 0.05)))
					victim["hp"] += restored
					messages.append("Vanguard’s Protection restores %d HP to %s." % [restored, victim["name"]])
					break
		last_enemy_strikes.append(Vector2i(foe_index, target_index))
		if secret_charge and secret_rule == "azrael_michael":
			messages.append("White flame breaks against %s for %d." % [victim["name"], taken])
			if self_guard:
				foe["exposed"] = 25
				messages.append("Michael overextended. Strike while he recovers!")
		elif rule == "wyvern_dive":
			messages.append("%s dives on %s for %d%s, then lands exposed." % [
				foe["name"], victim["name"], taken, " (guarded)" if is_guarding else ""])
		elif rule == "demon_feast":
			if feast:
				messages.append("Soul Feast hits %s for %d." % [victim["name"], taken])
				if is_guarding:
					foe["exposed"] = 12
					messages.append("The guard breaks the feast. The demon is exposed!")
				else:
					var restored := mini(int(foe["max_hp"]) - int(foe["hp"]), ceili(actual_taken * 0.60))
					foe["hp"] += restored
					messages.append("The demon drains strength and restores %d HP." % restored)
			else:
				messages.append("The demon cleaves %s for %d." % [victim["name"], taken])
				_boss_mark(foe, _living_ally_slots(), foe_index)
				messages.append(_boss_cue(foe))
		elif rule == "tavia_duel":
			foe["last_tavia_signature"] = tavia_signature
			if tavia_signature:
				messages.append("Crimson Dragon strikes %s for %d." % [victim["name"], taken])
				if is_guarding:
					foe["exposed"] = 12
					messages.append("Tavia's counter is answered. Her defense opens!")
			else:
				messages.append("Valoryn Blade cuts %s for %d." % [victim["name"], taken])
				_boss_mark(foe, _living_ally_slots(), foe_index)
				messages.append(_boss_cue(foe))
		elif rule == "false_vanguard":
			messages.append("The commander %s %s for %d." % ["pressures" if _vanguard_formation() else "makes a desperate charge at", victim["name"], taken])
			if is_guarding: foe["exposed"] = 9
		elif rule == "azrael_gravity":
			messages.append("%s crushes the mark on %s for %d." % [foe["name"], victim["name"], taken])
			if is_guarding:
				messages.append("%s braced against the gravity." % victim["name"])
			elif int(victim["hp"]) > 0:
				var resisted:=_apply_slow(victim,maxi(8,ceili(float(victim.get("speed",0))*0.5)))
				messages.append("%s is slowed next round." % victim["name"])
				if resisted:messages.append("Herbal resistance softens gravity's Slow.")
		else:
			messages.append("%s struck %s for %d." % [foe["name"], victim["name"], taken])
		if not passive_notes.is_empty():messages.append(" • ".join(passive_notes))
	if secret_rule in ["uriel_michael", "azrael_michael", "joren_spar"] and round_number % 3 == 2:
		messages.append("White flame gathers. Guard next round!" if secret_rule != "joren_spar" else "Alric squares up. Guard next round!")
	ally_guards.clear()
	for member in allies + reserves:
		member["guard"] = false
		member["ward"] = 0
	last_log = "\n".join(messages)
	if _enemies_defeated():
		finished = true
		victory = true
		return
	var any_alive := false
	for member in allies:
		if int(member.get("hp", 0)) > 0:
			any_alive = true
	if not any_alive:
		finished = true
		victory = false
	elif secret_round_goal > 0 and round_number >= secret_round_goal:
		finished = true
		victory = true
		last_log += "\nYour opponent lowers their weapon. You held your ground."



func _living_ally_slots() -> Array[int]:
	var slots: Array[int] = []
	for i in range(allies.size()):
		if int(allies[i].get("hp", 0)) > 0:
			slots.append(i)
	return slots


func _has_living_boss() -> bool:
	for foe in enemies:
		if int(foe.get("hp", 0)) > 0 and str(foe.get("boss_rule", "")) in BOSS_RULES:
			return true
	return false


func _boss_mark(foe: Dictionary, living: Array[int], foe_index: int) -> void:
	var slot := -1
	if not living.is_empty():
		# Move the dive around the party across cycles. Azrael instead
		# targets the fastest ally, making the gravity effect legible.
		slot = living[(floori(round_number / 2.0) + foe_index) % living.size()]
		if foe["boss_rule"] == "azrael_gravity":
			slot = living[0]
			for other in living:
				if _speed_sort(allies[other], allies[slot]):
					slot = other
	if foe.has("tactical_profile"):
		foe["dive_chilled"] = false
	foe["boss_phase"] = "marked"
	foe["boss_target_slot"] = slot


func _boss_cue(foe: Dictionary) -> String:
	var name := str(foe.get("name", "Boss"))
	var phase := str(foe.get("boss_phase", ""))
	var slot := int(foe.get("boss_target_slot", -1))
	var target := str(allies[slot].get("name", "ally")) if slot in _living_ally_slots() else "an empty slot"
	match str(foe.get("boss_rule", "")):
		"tavia_duel":
			return "Tavia raises the Valoryn Blade: Crimson Dragon on %s. Guard to open her defense!" % target if phase == "marked" else "Tavia recovers; strike now."
		"false_vanguard":
			return ("Formation targets %s; defeat the supports first." % target if _vanguard_formation() else "Formation broken. Desperation charge on %s — Guard!" % target) if phase == "marked" else "The commander regroups."
		"demon_feast":
			if phase == "marked":
				return "%s marks %s for Soul Feast. Guard to stop the drain!" % [name, target]
			return "The demon recovers before its next cleave."
		"wyvern_dive":
			if phase == "marked":
				return "%s lines up a %sdive on %s. Guard!" % [name, "chilled " if foe.get("dive_chilled", false) else "", target]
			if phase == "grounded":
				return "%s is grounded. Hits deal extra damage this round." % name
		"azrael_gravity":
			if phase == "marked":
				return "%s marks %s with gravity. Guard to avoid Slow!" % [name, target]
			if phase == "reset":
				for ally in allies:
					if int(ally.get("hp", 0)) > 0 and int(ally.get("boss_slow_round", 0)) == round_number:
						return "%s is slowed this round. Check the turn order." % ally.get("name", "An ally")
	return ""


func boss_rule_hint() -> String:
	if finished:
		return ""
	var cues: Array[String] = []
	for foe in enemies:
		if int(foe.get("hp", 0)) > 0:
			var cue := _boss_cue(foe)
			if not cue.is_empty():
				cues.append(cue)
	return "  •  ".join(cues)

func _vanguard_formation() -> bool:
	for foe: Dictionary in enemies:
		if foe.get("id") == "false_vanguard_outlaw" and int(foe.hp) > 0:
			return true
	return false
