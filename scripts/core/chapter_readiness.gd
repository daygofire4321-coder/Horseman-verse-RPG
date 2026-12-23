extends RefCounted
## Advisory preparation only. Chapter fights and temporary secret parties are
## scripted, not scaled to the saved optional party's level. Never gates entry.
const Balance := preload("res://scripts/core/arc_one_balance.gd")
const Store := preload("res://scripts/core/content_store.gd")
const Roster := preload("res://scripts/core/party_engine.gd")
const PARTY := "res://data/party/love_beyond.json"

static func recommended(part: int, mode: String) -> int:
	# Progression floors apply after completed chapters. Ordinary side fights
	# keep the authored mode offsets. Treat Hard/Nightmare as one level of
	# preparation headroom, not a demand to grind (rested floor parties can win).
	var floor_level := Balance.minimum_level(maxi(0, part - 1))
	var modes: Dictionary = Balance.config().get("modes", {})
	var profile: Dictionary = modes.get(mode, modes.get("normal", {}))
	var offset := int(profile.get("level_offset", -1)) - int(modes.get("normal", {}).get("level_offset", -1))
	return maxi(1, floor_level + clampi(offset, -1, 1))

static func party_levels(save_data: Dictionary) -> Array[int]:
	var roster := Roster.new()
	roster.begin(save_data, Store.read_dictionary(PARTY))
	var levels: Array[int] = []
	var love: Dictionary = save_data.get("campaigns", {}).get("love_beyond", {})
	var progress: Dictionary = love.get("progression", {})
	var snapshots: Dictionary = love.get("interludes", {})
	var stages: Array = Store.read_dictionary("res://data/interludes/love_beyond.json").get("stages", [])
	for id in roster.active:
		if id.is_empty():
			continue
		var level := maxi(1, int(progress.get(id, {}).get("level", 1)))
		# Old saves may predate centralized progression. Consult their saved
		# routine snapshot only when there is no modern progression record.
		if not progress.has(id):
			for stage: Dictionary in stages:
				if stage.get("pov") == id:
					level = maxi(level, int(snapshots.get(stage.get("id", ""), {}).get("level", 1)))
		levels.append(level)
	return levels

static func guidance(part: int, mode: String, save_data: Dictionary, replay := false) -> String:
	if replay:
		return "Replay • Scripted cast and battle strength. No level requirement."
	if part <= 4:
		return "Story encounter strength is fixed. No leveling needed."
	var suggested := recommended(part, mode)
	var levels := party_levels(save_data)
	var party := "Party level unavailable"
	if not levels.is_empty():
		var low := int(levels.min())
		var high := int(levels.max())
		party = "Party Lv %d" % low if low == high else "Party Lv %d–%d" % [low, high]
		party += " · On track" if low >= suggested else " · Optional training"
	var difficulty := mode.capitalize() if mode in ["story", "normal", "hard", "nightmare"] else "Normal"
	return "%s preparation: suggested Lv %d\n%s\nStory uses fixed strength. Continue anytime." % [difficulty, suggested, party]
