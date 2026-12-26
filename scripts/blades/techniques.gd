extends RefCounted
## Game-exclusive drills inspired by the manuscript. No new lore,
## resources or changes to the canonical outcomes.
const DRAGON := "clover_dragon"
const JACKET := "calysta_jacket"
const VYRDEN := "vyrden"
const CHAMP := "champ"
const BINDER := "tremor_binder"
const CURRENT_TRIO := [DRAGON,JACKET,VYRDEN]
# The finale incarnations are native forms, never temporarily empowered
# versions of the earlier trio. The original pair/tri-Bond roster is unchanged.
const CORRUPTED := "clover_corrupted"
const EXCALIBUR := "calysta_excalibur"
const STAFFLESS := "vyrden_staffless"
const MORDRED := "mordred_berserker"
const ARTHUR := "camelot_arthur"
const MERLIN := "camelot_merlin"
const MORGAN := "camelot_morgan"
const KNIGHT_MORDRED := "camelot_mordred"
const CAMELOT_FORMS := [ARTHUR,MERLIN,MORGAN,KNIGHT_MORDRED]
const FINALE_FORMS := [CORRUPTED,EXCALIBUR,STAFFLESS]
const NATIVE_FORMS := [CORRUPTED,EXCALIBUR,STAFFLESS,MORDRED]
const FINALE_STARTERS := {
	ARTHUR: [
		{"id":"arthur_clarent_wave","name":"Clarent: Golden Wave","damage":49,"counter":0.78,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A golden wave from the sword of peace; 20% damage to immediate neighbors. 49 base damage.","adjacent_splash":0.2},
		{"id":"arthur_king_cut","name":"King’s Precision","damage":52,"counter":0.8,"charge":0,"cooldown":2,"form":"any","cue":"strike","range":"melee","description":"A decisive controlled strike. 52 base damage."},
		{"id":"arthur_peace_ward","name":"Sword of Peace","damage":23,"counter":0.12,"charge":0,"cooldown":2,"form":"any","cue":"guard","range":"melee","description":"Deflect and counter without a killing blow. 23 base damage."},
		{"id":"arthur_round_sweep","name":"Round Table Sweep","damage":29,"counter":0.85,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"melee","description":"A broad sweep across the enemy formation. 29 base damage.","all_enemies":true}
	],
	MERLIN: [
		{"id":"merlin_crystal_bolt","name":"Crystal Bolt","damage":60,"counter":0.9,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A focused staff-cast bolt of magic. 60 base damage."},
		{"id":"merlin_white_envoys","name":"White Envoys","damage":33,"counter":0.75,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"White butterflies converge across the formation. 33 base damage.","all_enemies":true},
		{"id":"merlin_seal","name":"Quieting Seal","damage":38,"counter":0.4,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A sealing spell inspired by the magic that restrained Mordred. 38 base damage."},
		{"id":"merlin_barrier","name":"Fae Barrier","damage":20,"counter":0.14,"charge":0,"cooldown":2,"form":"any","cue":"guard","range":"ranged","description":"Guarded magic counter. 20 base damage."}
	],
	MORGAN: [
		{"id":"morgan_dark_mist","name":"Dark Mist","damage":31,"counter":0.75,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A heavy wave of dark mist across the enemy line. 31 base damage.","all_enemies":true},
		{"id":"morgan_venom","name":"Venomous Miasma","damage":42,"counter":0.7,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A concentrated poisonous mist with immediate-neighbor splash. 42 base damage.","adjacent_splash":0.2},
		{"id":"morgan_needle","name":"Needle Prison","damage":58,"counter":0.85,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"Conjure a cluster of piercing magical spikes. 58 base damage."},
		{"id":"morgan_royal_ward","name":"Royal Ward","damage":21,"counter":0.16,"charge":0,"cooldown":2,"form":"any","cue":"guard","range":"ranged","description":"Magical defensive stance and counter. 21 base damage."}
	],
	KNIGHT_MORDRED: [
		{"id":"knight_red_wave","name":"Crimson Slash","damage":51,"counter":0.9,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","description":"A crimson wave; 20% splash to adjacent foes. 51 base damage.","adjacent_splash":0.2},
		{"id":"knight_cleave","name":"Knight’s Cleave","damage":30,"counter":0.85,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"melee","description":"Sweep his blade across the line. 30 base damage.","all_enemies":true},
		{"id":"knight_crush","name":"Raging Strike","damage":57,"counter":1.0,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"melee","description":"A relentless overhead blow. 57 base damage."},
		{"id":"knight_control","name":"Hard-Won Restraint","damage":24,"counter":0.22,"charge":0,"cooldown":2,"form":"any","cue":"guard","range":"melee","description":"Remember Arthur’s discipline; brace and counter. 24 base damage."}
	],
	MORDRED: [
		{"id":"clarent_crimson_cataclysm","name":"Clarent: Crimson Cataclysm","damage":72,"counter":1.0,"charge":0,"cooldown":4,"form":"any","cue":"strike","range":"ranged","adjacent_splash":0.20,"description":"Crimson energy wave. 72 base damage to the selected enemy; 20% to immediate living neighbors."},
		{"id":"mordred_crush","name":"Clarent Crush","damage":67,"counter":1.0,"charge":0,"cooldown":3,"form":"any","cue":"strike","description":"A brutal overhead strike. 67 base damage."},
		{"id":"mordred_cleave","name":"Berserker Cleave","damage":39,"counter":1.0,"charge":0,"cooldown":3,"form":"any","cue":"strike","all_enemies":true,"description":"Sweep Clarent through the enemy line. 39 base damage to every living enemy."},
		{"id":"mordred_ram","name":"Iron Charge","damage":53,"counter":.85,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"A shoulder-first armored charge. 53 base damage."}
	],
	CORRUPTED: [
		{"id":"fafnirs_tempest","name":"Fafnir’s Tempest","damage":44,"counter":.85,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","all_enemies":true,"description":"Erupt the entire enemy side in black flames. 44 base damage to every living enemy, no primary bonus."},
		{"id":"corruption_gram","name":"Gram: Black Cataclysm","damage":72,"counter":1.0,"charge":0,"cooldown":3,"form":"any","cue":"strike","description":"A devastating cleave wreathed in black flames. 72 damage."},
		{"id":"corruption_breath","name":"Obsidian Torrent","damage":62,"counter":.85,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"A sustained torrent of Fafnir’s fire. 62 damage; reduced retaliation."},
		{"id":"corruption_wing","name":"Dragon-Scale Ward","damage":28,"counter":.18,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"Absorb the blow behind hardened scales and counter. 28 damage; take 18% retaliation."},
		{"id":"corruption_claw","name":"Ruinous Talons","damage":55,"counter":.65,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"A wing-propelled claw assault. 55 damage; take 65% retaliation."}
	],
	EXCALIBUR: [
		{"id":"excalibur_radiance","name":"Excalibur: Golden Horizon","damage":64,"counter":.75,"charge":0,"cooldown":3,"form":"any","cue":"strike","range":"ranged","adjacent_splash":0.20,"description":"A huge ranged wave of golden energy. 64 base damage to the selected target; 20% to each immediate living neighbor."},
		{"id":"excalibur_phoenix","name":"Golden Phoenix","damage":53,"counter":.65,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"Cali’s golden flames sweep the battlefield. 53 damage."},
		{"id":"excalibur_shelter","name":"Wings of Sanctuary","damage":25,"counter":.12,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"A radiant shield and counter. 25 damage; take 12% retaliation."},
		{"id":"excalibur_parry","name":"Heroine’s Resolve","damage":38,"counter":.25,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"Deflect and return a golden blow. 38 damage; take 25% retaliation."}
	],
	STAFFLESS: [
		{"id":"magics_true_nature","name":"Magic’s True Nature","damage":100,"counter":1.0,"charge":0,"cooldown":4,"form":"any","cue":"strike","range":"ranged","description":"White butterflies converge into a fireball of pure resolve. 100 base damage to one enemy only; no protection from retaliation."},
		{"id":"staffless_whitefire","name":"White Inferno","damage":68,"counter":.90,"charge":0,"cooldown":3,"form":"any","cue":"strike","description":"White butterflies converge into a brilliant fireball. 68 damage."},
		{"id":"staffless_tempest","name":"Fae Tempest","damage":56,"counter":.70,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"A swirl of white magic and wind. 56 damage; reduce retaliation."},
		{"id":"staffless_reflection","name":"Spell Reflection","damage":35,"counter":.15,"charge":0,"cooldown":3,"form":"any","cue":"guard","description":"Turn the incoming magic back upon its source. 35 damage; take 15% retaliation."},
		{"id":"staffless_barrier","name":"Butterfly Sanctuary","damage":22,"counter":.10,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"White butterflies form a protective barrier. 22 damage; take 10% retaliation."}
	]
}
const CHAMP_STARTERS := [
	{"id":"champ_pounce","name":"Silent Pounce","damage":27,"counter":.80,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"Fade from sight and pounce on the target. 27 damage; reduced retaliation."},
	{"id":"champ_fade","name":"Flicker Away","damage":8,"counter":.18,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"Slip into invisibility and rake the enemy as she retreats. 8 damage; take 18% retaliation."}
]
const VYRDEN_STARTERS := [
	{"id":"vyrden_butterfly_volley","name":"Butterfly Volley","damage":21,"counter":.90,"charge":24,"cooldown":2,"form":"any","cue":"strike","description":"A burst of fae butterflies. 21 damage and +24 gauge outside White Butterfly mode."},
	{"id":"vyrden_white_swarm","name":"White Swarm","damage":34,"counter":.8,"charge":0,"cooldown":3,"form":"blade","cue":"strike","description":"Brilliant white butterflies concentrate fae magic. 34 damage; empowered only."}
]
const DRAGON_STARTERS := [
	{"id":"half_dragon_breath", "name":"Draconic Breath", "damage":20, "counter":1.0, "charge":20, "cooldown":2, "form":"any", "cue":"strike", "description":"A controlled stream of black-blue fire. 20 damage, +20 gauge outside Blade mode."},
	{"id":"half_dragon_inferno", "name":"Gram’s Black Inferno", "damage":36, "counter":1.0, "charge":0, "cooldown":3, "form":"blade", "cue":"strike", "description":"Cleave with a broad wave of black flame. 36 damage. Blade mode only."}
]
const JACKET_STARTERS := [
	{"id":"jacket_roundhouse", "name":"Heroic Roundhouse", "damage":21, "counter":.8, "charge":20, "cooldown":2, "form":"normal", "cue":"strike", "description":"A quick athletic kick that opens space. 21 damage, counter reduced to 80%, +20 gauge."},
	{"id":"jacket_golden_slash", "name":"Golden Arc", "damage":28, "counter":1.0, "charge":0, "cooldown":2, "form":"blade", "cue":"strike", "description":"Excalibur cuts a broad golden arc. 28 damage. Blade mode only."}
]
const PATHS := {
	CHAMP: [
		{"id":"champ_ambush","name":"Six-Paw Ambush","after":18,"sessions":2,"damage":34,"counter":.85,"charge":0,"cooldown":3,"form":"any","cue":"strike","description":"Spring from invisibility with a flurry of claws. 34 damage; reduced retaliation."},
		{"id":"champ_guardian","name":"Protective Pounce","after":18,"sessions":3,"damage":16,"counter":.25,"charge":0,"cooldown":2,"form":"any","cue":"guard","description":"Intercept with a swift feint and return strike. 16 damage; take 25% retaliation."},
		{"id":"champ_rake","name":"Six-Claw Rake","after":18,"sessions":2,"damage":30,"counter":0.7,"charge":0,"cooldown":2,"form":"any","cue":"strike","description":"Dash past the foe and rake with six paws. 30 damage; take 70% retaliation."},
		{"id":"champ_shadow_step","name":"Shadow Step","after":18,"sessions":3,"damage":12,"counter":0.1,"charge":0,"cooldown":3,"form":"any","cue":"guard","description":"Vanish into an afterimage and return a swipe. 12 damage; take 10% retaliation."}
	],
	VYRDEN: [
		{"id":"vyrden_fae_ward","name":"Fae Ward","after":18,"sessions":2,"damage":8,"counter":.25,"charge":30,"cooldown":2,"form":"any","cue":"guard","description":"Butterflies ward the impact and counter. 8 damage, guarded counter at 25%."},
		{"id":"vyrden_white_tempest","name":"White Tempest","after":18,"sessions":3,"damage":42,"counter":.6,"charge":0,"cooldown":3,"form":"blade","cue":"strike","description":"An empowered torrent of white butterflies. 42 damage; reduce retaliation."},
		{"id":"vyrden_dusk_flock","name":"Dusk Flock","after":18,"sessions":2,"damage":23,"counter":0.75,"charge":25,"cooldown":2,"form":"normal","cue":"strike","description":"Dark butterflies gather and spiral into the foe. 23 damage; take 75% retaliation, +25 gauge. Normal only."},
		{"id":"vyrden_white_lance","name":"White Lance","after":18,"sessions":3,"damage":46,"counter":0.95,"charge":0,"cooldown":4,"form":"blade","cue":"strike","description":"White butterflies align into a piercing beam. 46 damage; take 95% retaliation. White Butterflies only."}
	],
	JACKET: [
		{"id":"jacket_cali_rally", "name":"Cali’s Rally", "after":14, "sessions":2, "damage":9, "counter":.25, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Trust Cali’s warning; brace and counter. 9 damage, counter reduced to 25%, +30 gauge."},
		{"id":"jacket_phoenix_aegis", "name":"Phoenix Aegis", "after":14, "sessions":3, "damage":16, "counter":.15, "charge":0, "cooldown":3, "form":"blade", "cue":"guard", "description":"Golden phoenix wings shelter Calysta and push back her opponent. 16 damage, counter reduced to 15%."},
		{"id":"cali_feather_step","name":"Feather Step","after":18,"sessions":2,"damage":13,"counter":0.2,"charge":28,"cooldown":3,"form":"normal","cue":"guard","description":"Slip away under Cali’s warning, then counter. 13 damage; take 20% retaliation, +28 gauge. Unarmed only."},
		{"id":"excalibur_sunward","name":"Excalibur Sunward","after":18,"sessions":3,"damage":22,"counter":0.3,"charge":0,"cooldown":2,"form":"blade","cue":"guard","description":"A bright shield and quick sword counter. 22 damage; take 30% retaliation. Blade only."}
	],
	DRAGON: [
		{"id":"half_dragon_wing_guard", "name":"Wing Guard", "after":14, "sessions":2, "damage":8, "counter":0.3, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Brace behind the draconic wing and counter. 8 damage; counter reduced to 30%, +30 gauge."},
		{"id":"half_dragon_claw_dash", "name":"Claw Dash", "after":14, "sessions":3, "damage":24, "counter":0.65, "charge":20, "cooldown":3, "form":"normal", "cue":"strike", "description":"A wing-assisted claw rush. 24 damage; counter reduced to 65%, +20 gauge. Unarmed only."},
		{"id":"dragon_ember_spiral","name":"Ember Spiral","after":18,"sessions":2,"damage":26,"counter":0.8,"charge":24,"cooldown":3,"form":"normal","cue":"strike","description":"A focused corkscrew of black fire at range. 26 damage, +24 gauge; take 80% retaliation. Unarmed only."},
		{"id":"gram_talon","name":"Gram: Talon Rend","after":18,"sessions":3,"damage":44,"counter":0.95,"charge":0,"cooldown":4,"form":"blade","cue":"strike","description":"A diving strike through black flame. 44 damage; take 95% retaliation. Blade only."}
	],
	"clover": [
		{"id":"street_counter", "name":"Street Counter", "after":3, "sessions":2, "damage":6, "counter":0.25, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Brace and retaliate. 6 damage; reduce the counter to 25%. +30 gauge out of Blade mode."},
		{"id":"dragon_breath", "name":"Dragon Breath", "after":5, "sessions":2, "damage":18, "counter":1.0, "charge":20, "cooldown":2, "form":"normal", "cue":"strike", "description":"Exhale a jet of black fire. 18 damage, +20 gauge. Unarmed only."},
		{"id":"black_flame_wave", "name":"Black Flame Wave", "after":8, "sessions":3, "damage":35, "counter":1.0, "charge":0, "cooldown":3, "form":"blade", "cue":"strike", "description":"Gram sweeps a wave of black fire through the target. 35 damage. Blade mode only."},
		{"id":"claw_rush", "name":"Claw Rush", "after":12, "sessions":3, "damage":21, "counter":0.75, "charge":15, "cooldown":3, "form":"normal", "cue":"strike", "description":"Rush with the manifested right claw. 21 damage, counter reduced to 75%, +15 gauge. Unarmed only."},
		{"id":"street_feint","name":"Street Feint","after":12,"sessions":2,"damage":15,"counter":0.45,"charge":24,"cooldown":2,"form":"normal","cue":"strike","description":"Quick sidestep and body blow. 15 damage; take 45% retaliation, +24 gauge. Unarmed only."},
		{"id":"gram_embers","name":"Gram: Ember Crescent","after":12,"sessions":3,"damage":39,"counter":0.9,"charge":0,"cooldown":3,"form":"blade","cue":"strike","description":"Black fire follows Gram in a crescent. 39 damage; 90% retaliation. Blade only."}
	],
	"calysta": [
		{"id":"turning_kick", "name":"Turning Kick", "after":3, "sessions":2, "damage":18, "counter":1.0, "charge":20, "cooldown":2, "form":"normal", "cue":"strike", "description":"A quick turning kick to push an attacker away. 18 damage, +20 gauge. Unarmed only."},
		{"id":"calis_guidance", "name":"Cali’s Guidance", "after":4, "sessions":2, "damage":6, "counter":0.25, "charge":30, "cooldown":2, "form":"any", "cue":"guard", "description":"Follow Cali’s warning, defend and counter. 6 damage; counter reduced to 25%. +30 gauge out of Blade mode."},
		{"id":"radiant_break", "name":"Radiant Break", "after":6, "sessions":3, "damage":24, "counter":1.0, "charge":0, "cooldown":2, "form":"blade", "cue":"strike", "description":"A golden overhead cut to break an opponent’s attack. 24 damage. Blade mode only."},
		{"id":"phoenix_shelter", "name":"Phoenix Shelter", "after":9, "sessions":3, "damage":12, "counter":0.15, "charge":0, "cooldown":3, "form":"blade", "cue":"guard", "description":"Cali’s non-burning golden wings shield the wielder as she counters. 12 damage; counter reduced to 15%. Blade mode only."},
		{"id":"resolute_step","name":"Resolute Step","after":12,"sessions":2,"damage":14,"counter":0.35,"charge":25,"cooldown":2,"form":"normal","cue":"strike","description":"A spinning evasive kick. 14 damage; take 35% retaliation, +25 gauge. Unarmed only."},
		{"id":"excalibur_cross","name":"Excalibur Cross","after":12,"sessions":3,"damage":30,"counter":0.85,"charge":0,"cooldown":3,"form":"blade","cue":"strike","description":"Two shining crossing cuts. 30 damage; take 85% retaliation. Blade only."}
	]
}

## Single source for strike balance in practice, solo, duet and trio.
## Excalibur's base wielder gets a modest empowered damage increase as
## well as its defensive ward, while Gram remains the offense specialist.
static func basic_damage(who:String,active:bool)->int:
	match who:
		ARTHUR:return 36
		MERLIN:return 35
		MORGAN:return 34
		KNIGHT_MORDRED:return 38
		MORDRED:return 44
		CORRUPTED:return 48
		EXCALIBUR:return 40
		STAFFLESS:return 42
		CHAMP:return 18
		DRAGON:return 33 if active else 17
		JACKET:return 23 if active else 15
		VYRDEN:return 26 if active else 16
		"clover":return 29 if active else 14
		"calysta":return 19 if active else 14
		_:return 14

static func is_finale(who:String)->bool:
	return who in NATIVE_FORMS or is_camelot(who)

static func is_camelot(who:String)->bool:
	return who in CAMELOT_FORMS

static func camelot_unlocked(data:Dictionary)->bool:
	return completed_chapter(data)>=26 and bool(data.get("flags",{}).get("blades_epilogue_seen",false))

static func is_vyrden(who:String)->bool:
	return who in [VYRDEN,STAFFLESS]

static func finale_partner(who:String)->String:
	return str({CORRUPTED:"Gram",EXCALIBUR:"Excalibur",STAFFLESS:"White Butterflies",MORDRED:"Clarent",ARTHUR:"Clarent",MERLIN:"Fae Magic",MORGAN:"Dark Magic",KNIGHT_MORDRED:"Swordsmanship"}.get(who,""))

static func finale_base_hp(who:String)->int:
	return int({CORRUPTED:150,EXCALIBUR:142,STAFFLESS:122,MORDRED:182,ARTHUR:145,MERLIN:118,MORGAN:112,KNIGHT_MORDRED:138}.get(who,100))

static func finale_preview_unlocked(data:Dictionary)->bool:
	return completed_chapter(data)>=22

static func display_name(who: String) -> String:
	if who==CHAMP:return "Champ"
	if who==BINDER:return "Tremor Binder"
	if who==MORDRED:return "Mordred (Berserker)"
	if who==ARTHUR:return "Arthur Pendragon"
	if who==MERLIN:return "Merlin"
	if who==MORGAN:return "Morgan"
	if who==KNIGHT_MORDRED:return "Mordred (Camelot)"
	if who==CORRUPTED:return "Clover (Full Corruption)"
	if who==EXCALIBUR:return "Calysta (Full Excalibur Bond)"
	if who==STAFFLESS:return "Vyrden (Staffless)"
	return "Clover (Half-Dragon)" if who == DRAGON else ("Calysta (Jacket)" if who==JACKET else who.capitalize())

static func is_calysta(who: String) -> bool:
	return who in ["calysta",JACKET,EXCALIBUR]

static func actor_unlocked(data: Dictionary, who: String) -> bool:
	if is_camelot(who):return camelot_unlocked(data)
	if is_finale(who):return completed_chapter(data)>=26
	if who==BINDER:
		var binder: Variant = data.get("tremor_binder", {})
		return binder is Dictionary and binder.get("recruited", false) == true
	if not PATHS.has(who):return false
	if who==CHAMP:return completed_chapter(data)>=18 or bool(data.get("flags",{}).get("ch18_champ_adopted",false))
	if who==VYRDEN:return bool(data.get("flags",{}).get("ch18_trio_unlocked",false)) or completed_chapter(data)>=18
	if who==DRAGON:return bool(data.get("flags", {}).get("ch14_dragon_revealed", false)) or completed_chapter(data)>=14
	if who==JACKET:
		return bool(data.get("flags",{}).get("ch13_jacket_revealed",false)) or completed_chapter(data)>=13 or str(data.get("checkpoint","")) in ["ch13_annie_door","ch13_cave_entrance","ch13_reveal","ch13_lerna_arrival"]
	return true

static func starters(who: String) -> Array:
	var ids: Array = []
	if is_finale(who):
		for entry in FINALE_STARTERS[who]:ids.append(entry.id)
		return ids
	if who==CHAMP:
		for entry in CHAMP_STARTERS:ids.append(entry.id)
	if who == VYRDEN:
		for entry in VYRDEN_STARTERS: ids.append(entry.id)
	if who == DRAGON:
		for entry in DRAGON_STARTERS: ids.append(entry.id)
	if who==JACKET:
		for entry in JACKET_STARTERS: ids.append(entry.id)
	return ids

static func definition(id: String) -> Dictionary:
	for who in NATIVE_FORMS+CAMELOT_FORMS:
		for entry in FINALE_STARTERS[who]:
			if entry.id==id:return entry
	for entry in DRAGON_STARTERS+JACKET_STARTERS+VYRDEN_STARTERS+CHAMP_STARTERS:
		if entry.id == id: return entry
	for who in PATHS:
		for entry in PATHS[who]:
			if entry.id == id:
				return entry
	return {}

# Resolve the ordered battlefield slots, not a compressed list of survivors.
# Splash is 20% of the outgoing primary hit before overkill; a dead slot is
# not skipped and a distant enemy cannot inherit the skipped hit.
static func impact_damage(id:String, amount:int, health:Array, primary:int)->Dictionary:
	var hits:Dictionary={}
	if amount<=0:return hits
	if bool(definition(id).get("all_enemies",false)):
		for index in health.size():
			if int(health[index])>0:hits[index]=mini(amount,int(health[index]))
		return hits
	if primary<0 or primary>=health.size() or int(health[primary])<=0:return hits
	hits[primary]=mini(amount,int(health[primary]))
	var splash:=roundi(float(amount)*float(definition(id).get("adjacent_splash",0.0)))
	if splash>0:
		for neighbor in [primary-1,primary+1]:
			if neighbor>=0 and neighbor<health.size() and int(health[neighbor])>0:
				hits[neighbor]=mini(splash,int(health[neighbor]))
	return hits

static func actor_has(who: String, id: String) -> bool:
	if id in starters(who): return true
	for entry in PATHS.get(who, []):
		if entry.id == id:
			return true
	return false

static func completed_chapter(data: Dictionary) -> int:
	var key := str(data.get("checkpoint", ""))
	if key == "chapter26_complete" or bool(data.get("flags",{}).get("chapter26_complete",false)):return 26
	if key == "chapter22_complete":
		return 22
	if key == "chapter18_complete":
		return 18
	if key == "chapter17_complete":
		return 17
	if key == "chapter14_complete":
		return 14
	if key == "chapter12_complete":
		return 12
	if key == "opening_complete":
		return 3
	if key.begins_with("ch") and key.length() >= 5 and key.substr(2, 2).is_valid_int() and key[4] == "_":
		return clampi(int(key.substr(2, 2)) - 1, 0, 25)
	return 3 if bool(data.get("flags", {}).get("grocery_store_resolved", false)) else 0

static func entry(data: Dictionary, who: String) -> Dictionary:
	var training: Dictionary = data.get("training", {})
	return training.get(who, {"points":0, "learned":[], "last_day":0})

static func next_move(data: Dictionary, who: String) -> Dictionary:
	var state := entry(data, who)
	for move in PATHS.get(who, []):
		if move.id not in state.learned:
			return move
	return {}

static func known(data: Dictionary, who: String, chapter_cap := 26) -> Array:
	if not actor_unlocked(data, who): return []
	if is_finale(who):return starters(who) if chapter_cap>=26 else []
	var result: Array = starters(who) if chapter_cap >= (18 if who in [VYRDEN,CHAMP] else 13) else []
	var cap := mini(completed_chapter(data), chapter_cap)
	for move in PATHS.get(who, []):
		if move.id in entry(data, who).learned and int(move.after) <= cap:
			result.append(move.id)
	return result

static func can_train(data: Dictionary, who: String) -> bool:
	var move := next_move(data, who)
	return actor_unlocked(data, who) and not move.is_empty() and completed_chapter(data) >= int(move.after) and int(entry(data, who).last_day) < int(data.get("day", 1))

## Mutate only a caller-owned save copy; the UI commits that copy atomically.
static func train(data: Dictionary, who: String) -> String:
	if not can_train(data, who):
		return ""
	var move := next_move(data, who)
	var state := entry(data, who).duplicate(true)
	state.last_day = int(data.day)
	state.points = int(state.points) + 1
	var note := "%s practiced %s (%d/%d)." % [display_name(who), move.name, state.points, move.sessions]
	if int(state.points) >= int(move.sessions):
		state.points = 0
		state.learned.append(move.id)
		note = "%s learned %s!" % [display_name(who), move.name]
	var training: Dictionary = data.get("training", {})
	training[who] = state
	data["training"] = training
	return note

static func valid_training(data: Dictionary) -> bool:
	var training: Variant = data.get("training", {})
	if not training is Dictionary:
		return false
	for who in training:
		if not PATHS.has(who) or not training[who] is Dictionary:
			return false
		var row: Dictionary = training[who]
		var learned: Variant = row.get("learned")
		if not learned is Array or learned.size() > PATHS[who].size():
			return false
		# Unlock order is stable; older saves with no training field are valid.
		for i in learned.size():
			if learned[i] != PATHS[who][i].id:
				return false
		for key in ["points", "last_day"]:
			var n: Variant = row.get(key)
			if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n != floor(n):
				return false
		if int(row.last_day) > int(data.get("day", 1)):
			return false
		var ceiling := int(PATHS[who][learned.size()].sessions) if learned.size() < PATHS[who].size() else 1
		if int(row.points) >= ceiling:
			return false
	return true

static func sanitize_known(who: String, ids: Array) -> Array:
	var result: Array = []
	for id in starters(who):
		if id in ids: result.append(id)
	for move in PATHS.get(who, []):
		if move.id in ids:
			result.append(move.id)
	return result

static func unavailable(who: String, id: String, ids: Array, cooldowns: Dictionary, active: bool) -> String:
	if id not in ids or not actor_has(who, id):
		return "Not learned"
	var move := definition(id)
	if int(cooldowns.get(id, 0)) > 0:
		return "Cooldown %d" % int(cooldowns[id])
	if move.form == "blade" and not active:
		return "White Butterflies" if who==VYRDEN else "Blade mode"
	if move.form == "normal" and active:
		return "Unarmed only"
	return ""

static func tick(cooldowns: Dictionary, used: String = "") -> void:
	for key in cooldowns.keys():
		var remaining := int(cooldowns[key]) - 1
		if remaining <= 0:
			cooldowns.erase(key)
		else:
			cooldowns[key] = remaining
	var move := definition(used)
	if not move.is_empty():
		cooldowns[used] = int(move.cooldown)
