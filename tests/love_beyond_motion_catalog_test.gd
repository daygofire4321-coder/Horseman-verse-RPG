extends SceneTree
const Profiles := preload("res://scripts/core/love_technique_profiles.gd")
const Store := preload("res://scripts/core/content_store.gd")
const Forms := preload("res://scripts/core/episode_zero_forms.gd")
const Arc := preload("res://scripts/core/arc_one_balance.gd")
const FX := preload("res://scripts/core/combat_pose_fx.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failed := 0
	var checked := 0
	var trained: Dictionary = Store.read_dictionary("res://data/training/love_beyond.json")["paths"]
	for actor in FX.FIGHTERS + ["asmodeus_full_power", "haniel_full_power"]:
		var original := Forms.base_form(actor)
		var sheet := Store.load_character(actor)
		var inventory: Array = sheet["moves"].duplicate()
		if actor == original:
			inventory.append_array(trained.get(actor, []))
		for move: Dictionary in inventory:
			var id := str(move["id"])
			var profile := Profiles.get_move(original, id)
			checked += 1
			if profile.size() != 5 or float(profile[1]) <= 0.0 or float(profile[4]) <= 0.0:
				push_error("Missing/invalid animation profile: " + actor + "/" + id)
				failed += 1
	if Profiles.get_move("haniel", "focused_arrow") == Profiles.get_move("haniel", "divine_arrow"):
		push_error("Focused Arrow needs a different release beat.")
		failed += 1
	if Profiles.get_move("joren", "ricochet") == Profiles.get_move("joren", "sling_quick_shot"):
		push_error("The fast and bouncing sling shots must be distinguishable.")
		failed += 1
	for difficulty in ["story", "normal", "hard", "nightmare"]:
		var base := Arc.profile_for({"id": difficulty}, 9, "cliffside")
		var levels := int(base["level_offset"])
		var snapshot := var_to_bytes(base)
		var first := Arc.adventure_wave_profile(base, "bandit_encampment", 0, 3)
		var middle := Arc.adventure_wave_profile(base, "bandit_encampment", 1, 3)
		var last := Arc.adventure_wave_profile(base, "bandit_encampment", 2, 3)
		var boss := Arc.adventure_wave_profile(base, "cliffside_wyvern", 0, 1)
		if int(first["level_offset"]) != levels - 1 or int(middle["level_offset"]) != levels or int(last["level_offset"]) != levels + (1 if difficulty in ["story", "normal"] else 0):
			push_error("The camp's three stages should have a gentle first wave: " + difficulty)
			failed += 1
		if int(boss["level_offset"]) != levels + 2 or snapshot != var_to_bytes(base) or Arc.adventure_wave_profile(base, "false_toll", 0, 1) != base:
			push_error("Wyvern boost must not accumulate or affect ordinary outings.")
			failed += 1
	for pair in [["azrael", "angelic_mend", "heal"], ["joren", "precision_stone", "sling"],
			["asmodeus", "secret_guard", "ward"], ["joren", "secret_guard", ""]]:
		if Profiles.get_move(pair[0], pair[1])[0] != pair[2]:
			push_error("Wrong dedicated secret action art: " + pair[1])
			failed += 1
	for id in FX.FIGHTERS:
		var authored := {}
		for candidates in [["ready", "windup"], ["release", "attack"], ["guard"], ["recover", "recovery"]]:
			var pose := FX._motion_frame(id, candidates)
			if pose == null:
				push_error("No authored pose for %s/%s" % [id, candidates])
				failed += 1
				continue
			var pixels := pose.get_image()
			if pixels.get_size() != Vector2i(204, 204) or pixels.get_used_rect().end.y not in [200, 201, 202]:
				push_error("Actor scale or foot anchor drifted: " + pose.resource_path)
				failed += 1
			authored[hash(pixels.get_data())] = true
		if authored.size() != 4:
			push_error("Anticipation, release, guard and recovery may not be duplicate frames: " + id)
			failed += 1
	var families := ["black_ice", "hellfire", "dread", "radiant_arrow", "ward", "heal",
		"hammer", "sling", "seal", "gravity", "scythe", "whitefire"]
	for family in families:
		for beat in ["charge", "travel", "impact"]:
			var texture := Profiles.texture(Profiles.EFFECTS + family + "/" + beat + ".png")
			if texture == null or texture.get_width() < 100 or not texture.get_image().detect_alpha():
				push_error("Missing usable transparent effect: " + family + "/" + beat)
				failed += 1
	if failed == 0:
		print("LOVE MOTION CATALOG PASS: %d starter, learned, secret and full-power move entries; 36 imported effects; reusable wave profile checks." % checked)
	quit(0 if failed == 0 else 1)
