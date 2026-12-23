extends SceneTree

const Battle := preload("res://scripts/core/party_battle_engine.gd")
const COMBO := {"id": "duo", "name": "Night and Dawn", "partners": ["asmo", "haniel"],
	"target": "all", "power": 38, "ward": 28, "heal": 12, "weaken_percent": 20}
const SECOND := {"id": "other", "name": "Day", "partners": ["asmo", "third"],
	"target": "single", "power": 64, "pierce": 8, "expose": 8}
const MOVES := [
	{"id": "strike", "name": "Strike", "kind": "damage", "power": 8, "splash": 5, "scorch": 3},
	{"id": "heal", "name": "Heal", "kind": "heal", "power": 12},
	{"id": "brace", "name": "Brace", "kind": "guard", "power": 0}
]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)

func _sheet(id: String, speed: int) -> Dictionary:
	return {"id": id, "name": id.capitalize(), "hp": 90, "max_hp": 100, "speed": speed, "moves": MOVES}

func _fight(initial: int, haniel_first := false, two_pairs := false, foes := ["wild_boar", "gray_wolf"], enabled := true) -> Battle:
	var engine := Battle.new()
	engine.setup(["asmo", "haniel", "third"], ["spare"],
		{"asmo": _sheet("asmo", 30), "haniel": _sheet("haniel", 35 if haniel_first else 20),
		"third": _sheet("third", 25), "spare": _sheet("spare", 5)}, foes,
		{"bond_enabled": enabled, "bond_definitions": [COMBO, SECOND] if two_pairs else [COMBO],
		"bond_starting_gauge": initial, "trained_tactics": true, "track_participation": true})
	return engine

func _run() -> void:
	for haniel_first in [false, true]:
		var fight := _fight(100, haniel_first)
		var dual_actor := str(fight.current_actor().get("id"))
		var partner := "asmo" if haniel_first else "haniel"
		var initial_hp: Array = fight.enemies.map(func(foe): return int(foe["hp"]))
		_check(bool(fight.bond_options()[0]["ready"]), "Either first-acting partner can initiate")
		_check(fight.use_bond("duo")["ok"], "Commit an all-target bond")
		_check(fight.participated.has(dual_actor) and fight.participated.has(partner), "Both participants recorded once")
		_check(str(fight.current_actor().get("id")) == "third", "Intervening outsider retains action")
		_check(fight.next_ally_name().is_empty(), "Consumed partner invisible in next turn")
		_check(fight.bond_gauges["duo"] == 0 and fight.bond_used.has("duo"), "Gauge and one-use flag consumed")
		_check(fight.last_bond_resolution["partner_id"] == partner, "Presentation has both actors")
		for i in range(fight.enemies.size()):
			_check(int(fight.enemies[i]["hp"]) < initial_hp[i], "AoE bond hits every living target")
		for ally in fight.allies:
			_check(ally["hp"] == 100 and ally["ward"] == 28, "Healing and ward use ordinary caps")
		_check(fight.use_move("brace")["ok"] and fight.round_number == 2, "Round ends after remaining outsider acts")
		_check(not fight.bond_options()[0]["ready"], "One-use limit survives next round")

	var prior := _fight(100)
	_check(prior.use_move("brace")["ok"] and prior.use_move("brace")["ok"], "Reach slower partner's natural turn")
	var current_cursor := prior.cursor
	_check(not prior.use_bond("duo")["ok"] and prior.cursor == current_cursor and prior.bond_gauges["duo"] == 100,
		"Already-acted partner rejects without spending either resource")
	var invalid := _fight(100, false, true)
	_check(not invalid.use_bond("other", 90)["ok"] and invalid.bond_gauges["other"] == 100, "Invalid target costs nothing")
	invalid.allies[1]["hp"] = 0
	_check(not invalid.use_bond("duo")["ok"], "Downed partner rejects")
	var bench := _fight(100)
	bench.use_move("brace")
	bench.use_move("brace")
	bench.switch_with_reserve("spare")
	_check(not bench.use_bond("duo")["ok"], "Benched partner rejects")
	var guard := _fight(0, false, false, ["wild_boar", "gray_wolf", "wild_boar"])
	_check(guard.guard_ally(1)["ok"] and guard.bond_gauges["duo"] == 0, "Setting guard is not a gauge reward")
	_check(guard.use_move("brace")["ok"] and guard.use_move("heal", 1)["ok"], "Visit enemy phase without redundant self-brace")
	_check(guard.bond_gauges["duo"] == 10 and guard.ally_guards.is_empty(), "One bona fide partner block gives exactly ten")
	var redundant := _fight(0, false, false, ["wild_boar", "wild_boar"])
	redundant.guard_ally(1)
	redundant.use_move("brace")
	redundant.use_move("brace")
	_check(redundant.bond_gauges["duo"] == 0, "Redundant coverage on an already-guarding ally does not farm Bond")
	var gravity := _fight(0, false, false, ["azrael_trial"])
	gravity.enemies[0]["boss_target_slot"] = 1
	gravity.guard_ally(1)
	gravity.use_move("brace")
	gravity.use_move("heal", 1)
	_check(gravity.bond_gauges["duo"] == 10 and not gravity.allies[1].has("boss_slow_round"),
		"Covering a gravity-marked partner counts as Guard without changing who was marked")
	var missed := _fight(0, false, false, ["wild_boar"])
	missed.guard_ally(1)
	missed.use_move("brace")
	missed.use_move("brace")
	_check(missed.bond_gauges["duo"] == 0 and missed.ally_guards.is_empty(), "Unhit coverage expires without payout")
	var gains := _fight(0, false, true)
	gains.use_move("strike", 0)
	_check(gains.bond_gauges["duo"] == 8 and gains.bond_gauges["other"] == 0, "One direct award with two potential pairs and splash")
	gains.use_move("brace")
	gains.use_move("heal", 0)
	_check(gains.bond_gauges["duo"] == 20 and gains.bond_gauges["other"] == 0, "Actual healing partner earns +12 once")
	var excluded := _fight(100, false, true, ["wild_boar"], false)
	_check(excluded.bond_options().is_empty() and excluded.guard_ally_targets().is_empty(), "Legacy battles are opt-out")
	if failures == 0:
		print("BOND ENGINE PASS: two actions, participation, targets, effects, one-use, charge, and Guard Ally.")
	quit(int(failures > 0))
