extends RefCounted
## Timing and art only: launch + contact are kept separate for arrows and sling stones.
const ROOT := "res://assets/love_beyond/pixel_battles/"
const POSES := ROOT + "motion/"
const EFFECTS := ROOT + "techniques/"
# family, anticipation seconds, release pose, weight, follow-through seconds
const MOVES := {
	"tavia_guest":{"valoryn_cut":["scythe",.16,"attack",1.0,.18],"crimson_dragon":["hellfire",.26,"fire",1.45,.27],"vanguard_stance":["ward",.15,"guard",1.05,.17]},
	"household_wyvern": {
		"wyvern_bite":["",.16,"melee",1.1,.20],
		"wyvern_buffet":["scythe",.19,"scythe",.92,.19],
		"wyvern_guard":["ward",.13,"guard",.92,.15],
		"wyvern_dive":["scythe",.26,"scythe",1.35,.24],
		"wyvern_protect":["ward",.20,"guard",1.16,.20],
		"wyvern_gale":["scythe",.23,"scythe",1.15,.22]
	},
	"asmodeus": {
		"attack": ["", .105, "melee", .78, .12],
		"black_ice": ["black_ice", .17, "ice", .96, .14],
		"ice_guard": ["ward", .09, "guard", .74, .14],
		"black_ice_lance": ["black_ice", .205, "ice", 1.12, .17],
		"ice_aegis": ["ward", .18, "guard", 1.16, .21],
		"hellfire_ember": ["hellfire", .175, "fire", 1.07, .16],
		"dread_grasp": ["dread", .22, "cast", 1.14, .20],
		"obsidian_cataclysm": ["black_ice", .25, "ice", 1.43, .22],
		"hellfire_crown": ["hellfire", .255, "fire", 1.44, .23]
	},
	"haniel": {
		"attack": ["radiant_arrow", .105, "bow", .57, .12],
		"divine_arrow": ["radiant_arrow", .18, "bow", .91, .135],
		"heal": ["heal", .135, "heal", .81, .16],
		"focused_arrow": ["radiant_arrow", .245, "bow", 1.08, .16],
		"angelic_ward": ["ward", .155, "guard", .95, .18],
		"mercy_light": ["heal", .22, "heal", 1.21, .20],
		"heavenpiercer": ["radiant_arrow", .255, "bow", 1.43, .20],
		"seraphic_volley": ["radiant_arrow", .19, "bow", 1.32, .22]
	},
	"alric": {
		"hammer": ["hammer", .145, "hammer", .83, .15],
		"hammer_guard": ["", .115, "guard", .91, .16],
		"heavy_swing": ["hammer", .22, "hammer", 1.19, .23],
		"brace_breaker": ["hammer", .165, "breaker", 1.08, .18]
	},
	"joren": {
		"knife": ["", .095, "knife", .76, .12],
		"sling_attack": ["sling", .15, "sling", .78, .15],
		"sling_quick_shot": ["sling", .085, "sling", .74, .115],
		"pocket_sand": ["", .105, "sand", .85, .15],
		"ricochet": ["sling", .195, "sling", 1.05, .20],
		"precision_stone": ["sling", .225, "sling", 1.16, .17]
	},
	"azazel": {
		"attack": ["", .105, "melee", .74, .13],
		"crimson_flame": ["hellfire", .16, "cast", .85, .16],
		"crimson_seal": ["seal", .235, "cast", 1.16, .20],
		"open_the_line": ["", .13, "feint", .94, .17],
		"scapegoats_cover": ["dread", .175, "guard", 1.02, .20]
	},
	"azrael": {
		"attack": ["scythe", .12, "scythe", .76, .14],
		"measured_cut": ["scythe", .165, "scythe", .94, .17],
		"gravity_well": ["gravity", .255, "gravity", 1.19, .22],
		"judgment_arc": ["scythe", .22, "scythe", 1.24, .21],
		"merciful_restraint": ["scythe", .175, "restraint", 1.03, .18],
		"grace_for_the_wounded": ["heal", .215, "heal", 1.14, .23],
		"angelic_mend": ["heal", .195, "heal", 1.05, .24]
	},
	"uriel": {
		"lantern_ray": ["ward", .19, "cast", 1.00, .18],
		"lantern_disruption": ["ward", .24, "cast", 1.13, .21],
		"lantern_ward": ["ward", .15, "guard", .98, .19]
	},
	"infernal_devotee_ally": {
		"devotee_cleave": ["hammer", .16, "scythe", .96, .17],
		"devotee_siphon": ["dread", .19, "cast", 1.04, .19],
		"devotee_guard": ["ward", .12, "guard", .85, .15],
		"devotee_sunder": ["hammer", .21, "scythe", 1.18, .21],
		"devotee_ember": ["hellfire", .18, "cast", 1.10, .18],
		"devotee_resolve": ["ward", .16, "guard", 1.06, .18],
		"devotee_reap": ["dread", .24, "cast", 1.22, .23],
		"devotee_breaker": ["hellfire", .235, "breaker", 1.23, .22],
		"devotee_tempest": ["scythe", .27, "cleaver_sweep", 1.35, .25]
	},
	"michael": {
		"ivory_slash": ["scythe", .155, "attack", 1.03, .18],
		"white_fire": ["whitefire", .225, "cast", 1.22, .21],
		"heavenly_guard": ["ward", .142, "guard", 1.03, .18]
	}
}

static func get_move(actor: String, move_id: String) -> Array:
	if move_id == "secret_guard":
		return ["" if actor in ["alric", "joren"] else "ward", .13, "guard", .83, .145]
	return MOVES.get(actor, {}).get(move_id, [])

static func texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
