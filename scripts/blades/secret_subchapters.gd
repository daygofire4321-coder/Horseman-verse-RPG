extends RefCounted
## Blades-only alternate scenes, discovered during the appropriate canon page.
## Never replace the actual story checkpoint or allow a clear to pay twice.
const T:=preload("res://scripts/blades/techniques.gd")
const KEY:="blades_secret_subchapters"
const FIRST:="first_clash"
const ANCHOR:="ch09_descend"
const TITLE:="A Different First Meeting"
const REWARD:="scorched_feather"
const IDS:=[FIRST]
const INTRO:=[
	{"speaker":"Narrator","art":"secret_first_clash_ambush","text":"A black fireball tears up from the rooftops, striking Cali's wing. Calysta is knocked from her back."},
	{"speaker":"Cali","portrait":"cali_phoenix_alarm","art":"secret_first_clash_ambush","text":"Calysta! Hold tight to the jar!"},
	{"speaker":"Narrator","art":"secret_first_clash_ambush","text":"Cali sweeps beneath her and carries her down into the alley. Calysta clutches the intact jar. The butterfly still points ahead."},
	{"speaker":"Unknown boy","portrait":"clover_hood_claw_stern","text":"A giant flaming bird. Subtle. What the hell are you doing around here?"},
	{"speaker":"Calysta","portrait":"calysta_resolve","text":"Looking for someone! Is shooting people out of the sky how you usually say hello?"},
	{"speaker":"Unknown boy","portrait":"clover_hood_claw_stern","text":"You're following that damn bug, aren't you? Leave. I've got enough problems."},
	{"speaker":"Calysta","portrait":"calysta_teasing","text":"Well, that was rude. And those nails are gnarly. Want a nail file?"},
	{"speaker":"Narrator","art":"secret_first_clash_confrontation","text":"Crimson glows in the boy's mouth. Calysta's ring becomes a golden sword as black fire surges toward her."},
	{"speaker":"Cali","portrait":"cali_phoenix_stern","art":"secret_first_clash_confrontation","text":"Be careful, Calysta. You will not be facing him alone."},
	{"speaker":"Calysta","portrait":"calysta_early_blade_startled","art":"secret_first_clash_confrontation","text":"I don't want to hurt you. But I'm not going to let you hurt anyone else!"}
]
const ENDING:=[
	{"speaker":"Narrator","art":"secret_first_clash_confrontation","text":"A flash of gold knocks the boy back. Calysta lowers her blade instead of following through."},
	{"speaker":"Unknown boy","portrait":"clover_hood_claw_stern","text":"Some wannabe superhero. You think you've fixed anything?"},
	{"speaker":"Calysta","portrait":"calysta_resolve","text":"Maybe not. But I don't think having power gives either of us the right to hurt people."},
	{"speaker":"Narrator","text":"A final burst of black flame fills the alley with dust. When it clears, he is gone. A scorched golden feather remains."},
	{"speaker":"Cali","portrait":"cali_phoenix_neutral","text":"I believe this boy may be more like you than we first thought."},
	{"speaker":"Calysta","portrait":"calysta_curious","text":"Then I guess we have a few more questions for him."}
]

static func available(data:Dictionary)->bool:
	return T.completed_chapter(data)>=8

static func valid_state(data:Dictionary)->bool:
	var raw:Variant=data.get(KEY,{})
	if not raw is Dictionary or raw.size()>IDS.size():return false
	for id in raw:
		if id not in IDS or not available(data) or not raw[id] is Dictionary:return false
		var row:Dictionary=raw[id]
		if row.size()!=2 or row.get("discovered")!=true or not row.get("cleared") is bool or not row.get("discovered") is bool:return false
	return true

static func state(data:Dictionary,id:=FIRST)->Dictionary:
	var raw:Variant=data.get(KEY,{})
	if id not in IDS or not valid_state(data) or not raw.has(id):return {"discovered":false,"cleared":false}
	return raw[id].duplicate(true)

static func discover(data:Dictionary,id:=FIRST)->bool:
	if id not in IDS or not available(data) or not valid_state(data) or state(data,id).discovered:return false
	var raw:Dictionary=data.get(KEY,{}).duplicate(true)
	raw[id]={"discovered":true,"cleared":false};data[KEY]=raw
	return true

static func clear(data:Dictionary,id:=FIRST)->bool:
	if not valid_state(data) or not state(data,id).discovered or state(data,id).cleared:return false
	var raw:Dictionary=data[KEY].duplicate(true)
	raw[id].cleared=true;data[KEY]=raw
	return true

static func reward_ids(data:Dictionary)->Array:
	return [REWARD] if state(data).cleared else []

static func encounter()->Dictionary:
	# Fixed early kit, never endgame levels or future training. The initial
	# Blade Mode represents Cali materializing in the introduction.
	return {"id":FIRST,"secret_first_clash":true,"label":"A Different First Meeting","fighter":"calysta","enemy":"Unknown boy","enemy_sprite":"secret_first_clash","enemy_action_sprite":"secret_first_clash_action","enemy_hp":125,"enemy_attack":12,"player_hp":100,"player_level":3,"known_moves":["turning_kick","calis_guidance","radiant_break"],"initial_blade":true,"allow_blade":true,"outcome":"win","narrative":"His breath glows crimson before a black fireball. Guard the heavy attack."}
