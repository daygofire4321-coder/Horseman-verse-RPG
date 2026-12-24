extends RefCounted
## Campaign-local binder contract. All mutation functions operate on the
## caller's save copy; callers commit one complete transaction only.
const Adventures := preload("res://scripts/blades/adventures.gd")
const Journal := preload("res://scripts/blades/field_journal.gd")
const Techniques := preload("res://scripts/blades/techniques.gd")
const BINDER := "tremor_binder"
const KEY := "tremor_binder"
const RECRUIT_MISSIONS := 3
const RECRUIT_ENTRIES := 6
const CLUE_COUNT := 3
# The original journal is the shrine's stable research assignment. Adding a
# new species later must not move the goalposts in existing campaigns.
const ORIGINAL_NORMAL := [
	"tremor_griffin","tremor_basilisk","tremor_cockatrice","tremor_amphisbaena",
	"tremor_manticore","tremor_hippocampus","tremor_sphinx","tremor_chimera",
	"tremor_kelpie","tremor_puca","tremor_catsith","tremor_nuckelavee",
	"tremor_selkie","tremor_brownie","tremor_wisp","tremor_redcap",
	"tremor_kitsune","tremor_tanuki","tremor_baku","tremor_kappa",
	"tremor_qilin","tremor_nekomata","tremor_tengu","tremor_simurgh",
	"tremor_anzu","tremor_ahuizotl","tremor_makara","tremor_leucrocota",
	"tremor_bonnacon","tremor_bunyip"
]
const STORY_RESEARCH := ["ch14_hydra","champ","tremor_tarasque"]
const ELIGIBLE := {
	"tremor_cockatrice":{"role":"Debuff","moves":[["cockatrice_peck","Startled Peck","damage",15,2,0],["cockatrice_gaze","Withering Glance","weaken",9,3,2]]},
	"tremor_amphisbaena":{"role":"Offense","moves":[["amphisbaena_bite","Twin Fang","damage",18,2,0],["amphisbaena_coil","Guarding Coil","guard",0,3,0]]},
	"tremor_kappa":{"role":"Defense","moves":[["kappa_shell","Shell Brace","ward",0,3,4],["kappa_splash","River Strike","damage",14,2,0]]},
	"tremor_tengu":{"role":"Control","moves":[["tengu_air","Crosswind","slow",9,3,2],["tengu_strike","Mountain Wind","damage",16,2,0]]},
	"tremor_bonnacon":{"role":"Defense","moves":[["bonnacon_charge","Hearth Charge","damage",17,2,0],["bonnacon_dust","Defensive Burst","weaken",10,3,2]]},
	"tremor_basilisk":{"role":"Control","moves":[["basilisk_gaze","Dreadful Stare","slow",12,3,2],["basilisk_bite","Venomous Bite","damage",21,3,0]]},
	"tremor_kelpie":{"role":"Control","moves":[["kelpie_current","Treacherous Current","slow",12,3,2],["kelpie_water","Water Form","guard",0,2,0]]},
	"tremor_redcap":{"role":"Offense","moves":[["redcap_rush","Bloodied Rush","damage",23,3,0],["redcap_roar","Ferocious Feint","weaken",10,3,2]]},
	"tremor_ahuizotl":{"role":"Control","moves":[["ahuizotl_grasp","Grasping Tail","slow",11,3,2],["ahuizotl_rake","River Rake","damage",20,2,0]]},
	"tremor_leucrocota":{"role":"Offense","moves":[["leucrocota_jaw","Powerful Jaws","damage",23,3,0],["leucrocota_mimic","Mimic’s Distraction","weaken",10,3,2]]},
	"tremor_bunyip":{"role":"Defense","moves":[["bunyip_hide","Muddy Hide","ward",0,3,5],["bunyip_pool","Pool Ambush","damage",21,2,0]]},
	"tremor_manticore":{"role":"Offense","moves":[["manticore_tail","Thorned Tail","damage",24,3,0],["manticore_maul","Cornered Hunter","damage",19,2,0]]},
	"tremor_chimera":{"role":"Offense","moves":[["chimera_flame","Threefold Flame","damage",24,3,0],["chimera_hide","Composite Hide","ward",0,3,5]]},
	"tremor_nuckelavee":{"role":"Debuff","moves":[["nuckelavee_breath","Blighted Breath","weaken",12,3,3],["nuckelavee_dread","Dread Presence","damage",22,3,0]]},
	"tremor_anzu":{"role":"Control","moves":[["anzu_storm","Storm Wings","slow",13,3,3],["anzu_strike","Leonine Strike","damage",24,3,0],["anzu_plumage","Storm Plumage","ward",0,3,5]]}
}

static func _default()->Dictionary:
	return {"recruited":false,"shrine_clues":0,"first_bound_sealed":false,"seal":false,"companion":""}

static func state(data:Dictionary)->Dictionary:
	var raw:Variant=data.get(KEY,{})
	var result:=_default()
	if not raw is Dictionary:return result
	if raw.get("recruited") is bool:result.recruited=raw.recruited
	var clues:Variant=raw.get("shrine_clues",0)
	if _integer(clues,0,CLUE_COUNT):result.shrine_clues=int(clues)
	if raw.get("first_bound_sealed") is bool:result.first_bound_sealed=raw.first_bound_sealed
	if raw.get("seal") is bool:result.seal=raw.seal
	if raw.get("companion") is String and ELIGIBLE.has(raw.companion):result.companion=raw.companion
	if not result.recruited:return _default()
	if result.shrine_clues!=CLUE_COUNT:result.first_bound_sealed=false
	if not result.first_bound_sealed:result.seal=false
	if not result.companion.is_empty() and not result.seal and bool(species(result.companion).get("requires_seal",false)):
		result.companion=""
	return result

static func _integer(n:Variant,minimum:int,maximum:int)->bool:
	return (n is int or n is float) and is_finite(float(n)) and n==floor(n) and n>=minimum and n<=maximum

static func valid_state(data:Dictionary)->bool:
	if not data.has(KEY):return true
	var raw:Variant=data.get(KEY)
	if not raw is Dictionary:return false
	for key in raw:
		if key not in ["recruited","shrine_clues","first_bound_sealed","seal","companion"]:return false
	if not raw.get("recruited",false) is bool or not raw.get("first_bound_sealed",false) is bool or not raw.get("seal",false) is bool:return false
	if not _integer(raw.get("shrine_clues",0),0,CLUE_COUNT):return false
	var companion_key:Variant=raw.get("companion","")
	if not companion_key is String:return false
	if not raw.get("recruited",false):
		return int(raw.get("shrine_clues",0))==0 and not raw.get("first_bound_sealed",false) and not raw.get("seal",false) and companion_key==""
	if raw.get("first_bound_sealed",false) and int(raw.get("shrine_clues",0))!=CLUE_COUNT:return false
	if raw.get("seal",false) and not raw.get("first_bound_sealed",false):return false
	if companion_key!="":
		var info:=species(companion_key)
		if info.is_empty() or (info.requires_seal and not raw.get("seal",false)):return false
	return true

static func _commit(data:Dictionary,next:Dictionary)->void:
	data[KEY]=next

static func _entries(data:Dictionary)->Dictionary:
	return Journal.entries(data,Adventures.order(data,"tremors"))

static func required_species()->Array:
	return ORIGINAL_NORMAL+STORY_RESEARCH

static func journal_progress(data:Dictionary)->int:
	var entries:=_entries(data)
	var count:=0
	for key in required_species():
		if entries.has(key):count+=1
	return count

static func completed_missions(data:Dictionary)->int:
	return Adventures.completed(data,"tremors")

static func recruit_available(data:Dictionary)->bool:
	return not recruited(data) and Techniques.actor_unlocked(data,Techniques.VYRDEN) and completed_missions(data)>=RECRUIT_MISSIONS

static func recruit_progress(data:Dictionary)->int:
	return mini(RECRUIT_ENTRIES,_entries(data).size())

static func recruited(data:Dictionary)->bool:
	return bool(state(data).recruited)

static func recruit(data:Dictionary)->bool:
	if not recruit_available(data) or recruit_progress(data)<RECRUIT_ENTRIES:return false
	var next:=state(data)
	next.recruited=true
	_commit(data,next)
	return true

## One explicit research-only sighting after the original thirty creatures
## are documented. UI must show the distant Tarasque scene before calling;
## this never fabricates a fight, victory, XP, or an adventure day/cursor.
static func research_available(data:Dictionary)->bool:
	if not recruited(data):return false
	var entries:=_entries(data)
	if entries.has(Journal.TARASQUE):return false
	for key in ORIGINAL_NORMAL:
		if not entries.has(key):return false
	return true

static func research_tarasque(data:Dictionary)->bool:
	if not research_available(data):return false
	return Journal.observe(data,Adventures.order(data,"tremors"),Journal.TARASQUE)

static func observe_tarasque(data:Dictionary)->bool:
	return research_tarasque(data)

static func shrine_available(data:Dictionary)->bool:
	return recruited(data) and not bool(state(data).seal) and journal_progress(data)==required_species().size()

static func clue(data:Dictionary,index:int)->bool:
	if not shrine_available(data) or index<0 or index>=CLUE_COUNT:return false
	var next:=state(data)
	if index!=int(next.shrine_clues):return false
	next.shrine_clues=index+1
	_commit(data,next)
	return true

static func record_first_bound(data:Dictionary)->bool:
	if not shrine_available(data):return false
	var next:=state(data)
	if int(next.shrine_clues)!=CLUE_COUNT or bool(next.first_bound_sealed):return false
	next.first_bound_sealed=true
	_commit(data,next)
	return true

static func seal_reward(data:Dictionary)->bool:
	if not shrine_available(data):return false
	var next:=state(data)
	if int(next.shrine_clues)!=CLUE_COUNT or not bool(next.first_bound_sealed):return false
	next.seal=true
	_commit(data,next)
	return true

static func companion(data:Dictionary)->String:
	return str(state(data).companion)

static func species(key:String)->Dictionary:
	# Whitelist ordinary combat-capable creatures only; Hydra, Champ,
	# Tarasque and all other story bosses remain immune.
	if not ELIGIBLE.has(key):return {}
	var event:Dictionary={}
	for candidate in Adventures.catalog("tremors"):
		if str(candidate.creature_sprite)==key and candidate.has("battle"):
			var fight:=str(candidate.kind)=="combat"
			for choice in candidate.get("choices",[]):
				if bool(choice.get("fight",false)):fight=true
			if fight:event=candidate;break
	if event.is_empty():return {}
	var info:Dictionary=ELIGIBLE[key]
	var moves:Array=[]
	for m in info.moves:
		var desc:=""
		match str(m[2]):
			"damage":desc="%d damage." % int(m[3])
			"guard":desc="Brace for a direct attack."
			"weaken":desc="%d damage and weaken the enemy." % int(m[3])
			"slow":desc="%d damage and slow the enemy." % int(m[3])
			"ward":desc="Provide a modest defensive ward."
		moves.append({"id":str(m[0]),"name":str(m[1]),"kind":str(m[2]),"damage":int(m[3]),"cooldown":int(m[4]),"power":int(m[5]),"description":desc})
	var severity:=str(event.severity)
	return {"key":key,"name":str(event.creature),"role":str(info.role),"severity":severity,"requires_seal":severity=="critical","moves":moves}

static func eligible(data:Dictionary,key:String)->bool:
	if not recruited(data):return false
	var info:=species(key)
	return not info.is_empty() and (not info.requires_seal or bool(state(data).seal))

## Chances are percentages, never automatic. Wounded normal creatures
## become bindable at 40%; a correctly exposed target at 60%. Each stronger
## severity and difficulty tier modestly reduces success probability.
static func chance(data:Dictionary,key:String,hp:int,max_hp:int,exposed:=false,difficulty:="normal")->int:
	if not eligible(data,key) or hp<=0 or max_hp<=0 or hp>max_hp:return 0
	var health:=float(hp)/float(max_hp)
	if health>(.60 if exposed else .40):return 0
	var info:=species(key)
	var severity_penalty:=int({"moderate":0,"high":10,"critical":20}.get(info.severity,0))
	var difficulty_penalty:=int({"story":-10,"normal":0,"hard":8,"nightmare":15}.get(difficulty,0))
	return clampi(roundi(72.0-health*80.0)+(15 if exposed else 0)-severity_penalty-difficulty_penalty,8,90)

## Actual combat confirms and rolls first. This atomic mutation is deliberately
## one ID, not a list: replacing releases the former creature permanently.
static func replace(data:Dictionary,key:String)->bool:
	if not eligible(data,key) or companion(data)==key:return false
	var next:=state(data)
	next.companion=key
	_commit(data,next)
	return true
