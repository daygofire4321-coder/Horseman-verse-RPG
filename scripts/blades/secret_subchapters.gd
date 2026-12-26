extends RefCounted
## Blades-only alternate scenes, discovered during the appropriate canon page.
## Never replace the actual story checkpoint or allow a clear to pay twice.
const T:=preload("res://scripts/blades/techniques.gd")
const KEY:="blades_secret_subchapters"
const FIRST:="first_clash"
const ANCHOR:="ch09_descend"
const TITLE:="A Different First Meeting"
const REWARD:="scorched_feather"
const SECOND:="vyrden_duel"
const SECOND_ANCHOR:="ch10_clover_accuses"
const SECOND_TITLE:="An Unwelcome Introduction"
const SECOND_REWARD:="butterfly_token"
const IDS:=[FIRST,SECOND]
const VYRDEN_INTRO:=[
	{"speaker":"Narrator","art":"ch10_teleport_cliff","text":"Clover shifts the weight of Gram in his left hand. Calysta keeps Excalibur drawn. The cliff lies between them and an explanation."},
	{"speaker":"Clover","portrait":"clover_hood_claw_angry","text":"You sent those knights after us and now you've dragged us out here. Give me one good reason not to swing."},
	{"speaker":"Calysta","portrait":"calysta_early_blade_angry","text":"That knight could have hurt someone at my school! You'd better explain yourself."},
	{"speaker":"Vyrden","portrait":"vyrden_flustered","text":"I assure you, this was not my intention. Perhaps introductions would have been preferable."},
	{"speaker":"Clover","portrait":"clover_hood_claw_stern","text":"NO SHIT."},
	{"speaker":"Narrator","art":"secret_vyrden_duel","text":"A rush of black butterflies scatters between the blades. Vyrden raises a ward rather than striking to kill. For once, the two teenagers attack the same target."}
]
const VYRDEN_WIN:=[
	{"speaker":"Narrator","art":"secret_vyrden_duel","text":"Gram and Excalibur break through the ward. Vyrden lowers his staff before either can follow through."},
	{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Enough, please. I never wished to hurt either of you."},
	{"speaker":"Calysta","portrait":"calysta_early_blade_protective","text":"Then stop fighting and tell us what you want."},
	{"speaker":"Narrator","text":"One tiny black butterfly settles on Calysta's palm before its magic fades, leaving a faintly enchanted token. The three return to their conversation."}
]
const VYRDEN_LOSS:=[
	{"speaker":"Narrator","art":"secret_vyrden_duel","text":"A cloud of black butterflies parts the blades. Vyrden releases the ward at once; both teenagers are unharmed."},
	{"speaker":"Vyrden","portrait":"vyrden_concerned","text":"Please. I brought you here to ask for your help, not to fight you."},
	{"speaker":"Clover","portrait":"clover_hood_claw_stern","text":"Then start talking."},
	{"speaker":"Narrator","text":"They lower their weapons and return to the conversation."}
]
static func title(id:String)->String:return SECOND_TITLE if id==SECOND else TITLE
static func chapter(id:String)->int:return 10 if id==SECOND else 9
static func anchor(id:String)->String:return SECOND_ANCHOR if id==SECOND else ANCHOR
static func intro(id:String)->Array:return (VYRDEN_INTRO if id==SECOND else INTRO).duplicate(true)
static func any_discovered(data:Dictionary)->bool:
	for id in IDS:
		if state(data,id).discovered:return true
	return false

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

static func available(data:Dictionary,id:=FIRST)->bool:
	return id in IDS and T.completed_chapter(data)>=(9 if id==SECOND else 8)

static func valid_state(data:Dictionary)->bool:
	var raw:Variant=data.get(KEY,{})
	if not raw is Dictionary or raw.size()>IDS.size():return false
	for id in raw:
		if id not in IDS or not available(data,id) or not raw[id] is Dictionary:return false
		var row:Dictionary=raw[id]
		if row.size()!=2 or row.get("discovered")!=true or not row.get("cleared") is bool or not row.get("discovered") is bool:return false
	return true

static func state(data:Dictionary,id:=FIRST)->Dictionary:
	var raw:Variant=data.get(KEY,{})
	if id not in IDS or not valid_state(data) or not raw.has(id):return {"discovered":false,"cleared":false}
	return raw[id].duplicate(true)

static func discover(data:Dictionary,id:=FIRST)->bool:
	if id not in IDS or not available(data,id) or not valid_state(data) or state(data,id).discovered:return false
	var raw:Dictionary=data.get(KEY,{}).duplicate(true)
	raw[id]={"discovered":true,"cleared":false};data[KEY]=raw
	return true

static func clear(data:Dictionary,id:=FIRST)->bool:
	if not valid_state(data) or not state(data,id).discovered or state(data,id).cleared:return false
	var raw:Dictionary=data[KEY].duplicate(true)
	raw[id].cleared=true;data[KEY]=raw
	return true

static func reward_ids(data:Dictionary)->Array:
	var result:Array=[]
	if state(data).cleared:result.append(REWARD)
	if state(data,SECOND).cleared:result.append(SECOND_REWARD)
	return result

static func encounter(id:=FIRST)->Dictionary:
	if id==SECOND:
		return {"id":SECOND,"secret_vyrden_duel":true,"vault_profile":"secret_vyrden_duel","label":SECOND_TITLE,"enemy":"Vyrden","enemy_sprite":"secret_vyrden","enemy_hp":185,"enemy_attack":16,"location":"ch10_cliff"}
	# Fixed early kit, never endgame levels or future training. The initial
	# Blade Mode represents Cali materializing in the introduction.
	return {"id":FIRST,"secret_first_clash":true,"label":"A Different First Meeting","fighter":"calysta","enemy":"Unknown boy","enemy_sprite":"secret_first_clash","enemy_action_sprite":"secret_first_clash_action","enemy_hp":125,"enemy_attack":12,"player_hp":100,"player_level":3,"known_moves":["turning_kick","calis_guidance","radiant_break"],"initial_blade":true,"allow_blade":true,"outcome":"win","narrative":"His breath glows crimson before a black fireball. Guard the heavy attack."}
