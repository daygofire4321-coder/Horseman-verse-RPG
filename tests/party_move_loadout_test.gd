extends SceneTree

const Party = preload("res://scripts/core/party_engine.gd")
const Battle = preload("res://scripts/core/party_battle_engine.gd")
const Adventure = preload("res://scripts/core/field_adventure.gd")
const Store = preload("res://scripts/core/content_store.gd")

var failure_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, description: String) -> void:
	if not value:
		failure_count += 1
		push_error(description)


func _ids(rows: Array) -> Array:
	return rows.map(func(row: Dictionary): return str(row.get("id", "")))


func _run() -> void:
	var party := Party.new()
	var config: Dictionary = Store.read_dictionary("res://data/party/love_beyond.json")
	var lb := {
		"opening_parts_completed": 15,
		"party": {"active": ["asmodeus", "haniel", ""]},
		"training": {
			"asmodeus": {"learned": ["black_ice_lance", "ice_aegis"]},
			"haniel": {"learned": ["focused_arrow"]},
			"azazel": {"learned": ["crimson_seal"]}
		}
	}
	var save := {"campaigns": {"love_beyond": lb, "blades": {"sentinel": ["blades-save"]}}}
	party.begin(save, config)
	var all: Array = ["attack", "black_ice", "ice_guard", "black_ice_lance", "ice_aegis"]
	var sheet: Dictionary = party.sheet("asmodeus", save)
	_check(_ids(sheet["battle_moves"]) == all and _ids(sheet["moves"]) == all.slice(0, 4),
		"Legacy saves must retain the complete kit and four-slot presentation.")
	var rows := party.loadout_moves("asmodeus", save)
	_check(_ids(rows) == all and rows[0]["locked"] and rows[0]["enabled"]
		and not rows[3]["locked"] and rows[3]["enabled"], "Starter protection and learned availability should be explicit.")
	var old := Battle.new()
	old.setup(["asmodeus"], [], {"asmodeus": sheet}, ["bandit_thug"], {"trained_tactics": true})
	var snapshot := Adventure.capture(old)
	var original := save.duplicate(true)
	_check(not party.set_loadout_move("asmodeus", "attack", false, save), "Starter attack must stay enabled.")
	_check(not party.set_loadout_move("asmodeus", "ice_guard", false, save), "Starter guard must stay enabled.")
	_check(not party.set_loadout_move("asmodeus", "focused_arrow", false, save), "Foreign move must not be editable.")
	_check(not party.set_loadout_move("asmodeus", "hellfire_ember", false, save), "Unlearned move must not be editable.")
	_check(party.loadout_moves("azazel", save).is_empty() and not party.set_loadout_move("azazel", "crimson_seal", false, save),
		"Locked roster character cannot have loadout edited.")
	_check(save == original, "Invalid operations must not alter the save.")
	lb["arc1_story_flags"] = {"azazel_roster_unlocked": true}
	_check(not party.loadout_moves("azazel", save).is_empty(), "Part 16 recruitment flag still opens that character.")
	_check(party.set_loadout_move("asmodeus", "black_ice_lance", false, save), "Disable learned technique.")
	_check(lb["move_loadouts"]["asmodeus"] == ["black_ice_lance"], "Only the disabled ID is stored.")
	var reloaded: Dictionary = JSON.parse_string(JSON.stringify(save))
	party.begin(reloaded, config)
	var filtered := ["attack", "black_ice", "ice_guard", "ice_aegis"]
	sheet = party.sheet("asmodeus", reloaded)
	_check(_ids(sheet["battle_moves"]) == filtered and _ids(sheet["moves"]) == filtered, "Reload applies the saved exclusion.")
	var next := Battle.new()
	next.setup(["asmodeus"], [], {"asmodeus": sheet}, ["bandit_thug"], {"trained_tactics": true})
	_check(_ids(next.current_moves()) == filtered, "New party battles use the filtered moves.")
	var restored := Battle.new()
	Adventure.restore(restored, snapshot)
	_check(_ids(restored.current_moves()) == all and _ids(old.current_moves()) == all, "Saved and existing battle snapshots keep their initial kit.")
	var reloaded_lb: Dictionary = reloaded["campaigns"]["love_beyond"]
	reloaded_lb["training"]["asmodeus"]["learned"].append("hellfire_ember")
	_check(_ids(party.sheet("asmodeus", reloaded)["battle_moves"]).has("hellfire_ember"), "New moves are shown automatically.")
	_check(party.set_loadout_move("asmodeus", "black_ice_lance", true, reloaded)
		and not reloaded_lb.has("move_loadouts"), "Enable restores the move and erases an empty exclusion.")
	reloaded_lb["move_loadouts"] = {"asmodeus": ["attack", "ice_guard", "unknown", "focused_arrow", 17, "ice_aegis", "ice_aegis"],
		"haniel": ["focused_arrow"]}
	_check(party.loadout_moves("asmodeus", reloaded)[0]["enabled"], "Invalid stored preferences cannot disable starters.")
	_check(party.set_loadout_move("asmodeus", "black_ice_lance", false, reloaded)
		and reloaded_lb["move_loadouts"]["asmodeus"] == ["black_ice_lance", "ice_aegis"], "A write normalizes only valid exclusions.")
	_check(party.reset_loadout("asmodeus", reloaded) and reloaded_lb["move_loadouts"] == {"haniel": ["focused_arrow"]},
		"Reset affects one character only.")
	reloaded_lb["move_loadouts"] = "malformed"
	_check(party.loadout_moves("asmodeus", reloaded)[3]["enabled"], "Bad preference type is treated as default.")
	_check(party.set_loadout_move("asmodeus", "black_ice_lance", false, reloaded)
		and reloaded_lb["move_loadouts"]["asmodeus"] == ["black_ice_lance"], "A valid edit replaces a malformed preference container.")
	_check(reloaded["campaigns"]["blades"] == {"sentinel": ["blades-save"]}, "Love Beyond customization leaves Blades untouched.")
	if failure_count == 0:
		print("PARTY MOVE LOADOUT PASS: legacy kits, opt-out, recruitment, invalid preferences, new techniques, snapshots, and campaign isolation.")
	quit(0 if failure_count == 0 else 1)
