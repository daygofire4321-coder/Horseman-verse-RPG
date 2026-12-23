extends RefCounted
## Standalone rules/state for a one-versus-one duel.
## Content, presentation, saves and difficulty menus live elsewhere.
const EncounterBalance = preload("res://scripts/core/encounter_balance.gd")

var player: Dictionary = {}
var enemy: Dictionary = {}
var player_hp: int = 0
var enemy_hp: int = 0
var player_max_hp: int = 100
var enemy_max_hp: int = 100
var enemy_damage_multiplier: float = 1.0
var enemy_used_heal: bool = false
var last_enemy_action := ""  # Transient presentation cue, not combat state.
var last_player_delta := 0  # For damage, the opponent's actual HP change.
var last_enemy_delta := 0
var player_level_bonus := 0
var enemy_level := 1
var optional_hunt_armor := 0
var optional_hunt_defense := 0
var household_damage_bonus := 0


func setup(player_data: Dictionary, enemy_data: Dictionary, difficulty: Dictionary = {}) -> void:
	player = player_data.duplicate(true)
	enemy = enemy_data.duplicate(true)
	player_max_hp = max(1, int(player.get("max_hp", 100)))
	var hp_scale := maxf(0.1, float(difficulty.get("enemy_hp_multiplier", 1.0)))
	enemy_max_hp = max(1, int(round(float(enemy.get("max_hp", 100)) * hp_scale)))
	enemy_damage_multiplier = maxf(0.0, float(difficulty.get("enemy_damage_multiplier", 1.0)))
	player_level_bonus = 0
	enemy_level = 1
	optional_hunt_armor = 0
	optional_hunt_defense = 0
	household_damage_bonus = 0
	if difficulty.has("story_part"):
		var balanced: Dictionary = EncounterBalance.enemy_stats(enemy,
			int(difficulty.get("story_part", 0)), difficulty)
		enemy_max_hp = int(balanced["max_hp"])
		enemy_level = int(balanced["level"])
		var enemy_ai: Dictionary = enemy.get("ai", {}).duplicate(true)
		enemy_ai["damage"] = int(balanced["ai_damage"])
		enemy["ai"] = enemy_ai
		player_level_bonus = maxi(0, int(difficulty.get("player_level", 1)) - 1)
		if bool(difficulty.get("balanced_hunt", false)):
			optional_hunt_armor = int(balanced["defense"])
			household_damage_bonus = int(difficulty.get("household_damage_bonus", 0))
			optional_hunt_defense = floori(float(player_level_bonus) / 2.0) + clampi(int(difficulty.get("household_defense_bonus",0)),0,2)
			player_level_bonus *= 2
			enemy_ai["damage_vs_guard"] = ceili(float(enemy_ai["damage"]) * 0.45)
			enemy["ai"] = enemy_ai
	player_hp = player_max_hp
	enemy_hp = enemy_max_hp
	enemy_used_heal = false
	last_enemy_action = ""
	last_player_delta = 0
	last_enemy_delta = 0


func player_moves() -> Array:
	return player.get("moves", [])


func _find_move(move_id: String) -> Dictionary:
	for move in player_moves():
		if str(move.get("id", "")) == move_id:
			return move
	return {}


func _enemy_can_heal() -> bool:
	for move in enemy.get("moves", []):
		if str(move.get("kind", "")) == "heal":
			return true
	return false


func _outcome(description: String, finished: bool = false, victory: bool = false) -> Dictionary:
	return {
		"message": description,
		"finished": finished,
		"victory": victory,
		"player_hp": player_hp,
		"enemy_hp": enemy_hp,
		"player_max_hp": player_max_hp,
		"enemy_max_hp": enemy_max_hp
	}


func take_turn(move_id: String) -> Dictionary:
	last_enemy_action = ""
	last_player_delta = 0
	last_enemy_delta = 0
	var move := _find_move(move_id)
	if move.is_empty():
		return _outcome("Unknown move: " + move_id)

	var power: int = maxi(0, int(move.get("power", 0)))
	var kind := str(move.get("kind", "damage"))
	var guard_active := false
	var log_text := ""
	var actor := str(player.get("name", "Player"))

	match kind:
		"damage":
			var balanced_power := maxi(1, power + player_level_bonus - optional_hunt_armor + household_damage_bonus)
			var old_enemy_hp := enemy_hp
			enemy_hp = max(0, enemy_hp - balanced_power)
			last_player_delta = enemy_hp - old_enemy_hp
			log_text = "%s uses %s for %d damage." % [actor, str(move.get("name", "Attack")), balanced_power]
		"heal":
			var old_hp := player_hp
			player_hp = min(player_max_hp, player_hp + power)
			last_player_delta = player_hp - old_hp
			log_text = "%s restores %d HP." % [actor, player_hp - old_hp]
		"guard":
			guard_active = true
			log_text = "%s raises a protective barrier." % actor
		_:
			return _outcome("Unsupported move kind: " + kind)

	if enemy_hp <= 0:
		return _outcome(log_text, true, true)

	var enemy_ai: Dictionary = enemy.get("ai", {})
	var heal_threshold_percent := float(enemy_ai.get("heal_threshold", 35.0))
	var heal_trigger_hp := int(round(float(enemy_max_hp) * heal_threshold_percent / 100.0))
	if not enemy_used_heal and _enemy_can_heal() and enemy_hp <= heal_trigger_hp:
		enemy_used_heal = true
		last_enemy_action = "heal"
		var old_enemy_hp := enemy_hp
		enemy_hp = min(enemy_max_hp, enemy_hp + max(0, int(enemy_ai.get("heal_amount", 14))))
		last_enemy_delta = enemy_hp - old_enemy_hp
		log_text += "\n%s restores %d HP." % [str(enemy.get("name", "Opponent")), enemy_hp - old_enemy_hp]
	else:
		last_enemy_action = "strike"
		var base_damage := int(enemy_ai.get("damage", 17))
		if guard_active:
			base_damage = int(enemy_ai.get("damage_vs_guard", 6))
		var damage: int = maxi(0, int(round(float(base_damage) * enemy_damage_multiplier)) - optional_hunt_defense)
		var old_player_hp := player_hp
		player_hp = max(0, player_hp - damage)
		last_enemy_delta = player_hp - old_player_hp
		log_text += "\n%s deals %d damage." % [str(enemy.get("name", "Opponent")), damage]

	if player_hp <= 0:
		return _outcome(log_text, true, false)
	return _outcome(log_text)
