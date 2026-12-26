extends RefCounted
## The optional merchant quest, wallet and equipment are scoped to Blades.
## Mutations affect only the caller's save copy; the UI commits a successful
## transaction with BladesSave, never the Love Beyond or canon savings data.
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Inv:=preload("res://scripts/blades/special_investigations.gd")
const CloverMystery:=preload("res://scripts/blades/clover_mystery.gd")
const Folklore:=preload("res://scripts/blades/folklore_cases.gd")
const Secrets:=preload("res://scripts/blades/secret_subchapters.gd")
const KEY:="relic_vault"
const INVITATION_MISSIONS:=4
const CLEAR_REWARD:=100
const OUTING_REWARD:=10
const MAX_MARKS:=10000000
const DISCOUNT_PERCENT:=10
const CLUES:=["ledger","scratches","display"]
const ENCOUNTERS:=["gnome_scouts","mimic_first","gnome_wardens","mimic_second","gnome_vanguard","gilded_poltergeist"]
const MIMICS:=["mimic_first","mimic_second"]
const SLOTS:=["ward","relic"]
const WEARERS:=[T.DRAGON,T.JACKET,T.VYRDEN,T.CHAMP,T.BINDER]
const RECORDS:={
	"gnome_scouts":{"enemy":"Armored Gnome Scouts","enemy_sprite":"vault_relic_thief","enemy_hp":95,"enemy_attack":8,"location":"vault_gnomes"},
	"mimic_first":{"enemy":"Gilded Chest Mimic","enemy_sprite":"vault_mimic_chest","enemy_hp":110,"enemy_attack":9,"location":"vault_outer"},
	"gnome_wardens":{"enemy":"Gnome Wardens","enemy_sprite":"vault_armored_gnome","enemy_hp":125,"enemy_attack":10,"location":"vault_restricted"},
	"mimic_second":{"enemy":"Ironbound Mimic","enemy_sprite":"vault_mimic_case","enemy_hp":145,"enemy_attack":11,"location":"vault_restricted"},
	"gnome_vanguard":{"enemy":"Relic Gnome Vanguard","enemy_sprite":"vault_enchanted_gnome","enemy_hp":165,"enemy_attack":12,"location":"vault_central"},
	"gilded_poltergeist":{"enemy":"The Gilded Poltergeist","enemy_sprite":"vault_poltergeist","enemy_hp":180,"enemy_attack":14,"location":"vault_central"}
}
# One of each item per campaign; flat, encounter-local modifiers keep gear an
# optional choice rather than an arms race. None replaces Gram or Excalibur.
# Price, effect, value, threshold, period, minimum finished Tremor missions.
const ORIGINAL_ITEM_COUNT:=12
const ITEMS:=[
	["copper_ward","Copper Ward","ward",25,"def_first",3,.35,3,0,"Reduce the first damaging hit of each battle by 3."],
	["stitched_sigil","Stitched Sigil","ward",30,"def_guard",1,.35,3,0,"Take 1 less direct damage while guarding."],
	["riverstone_charm","Riverstone Charm","ward",35,"def_low",2,.35,3,0,"Take 2 less direct damage at 35% HP or below."],
	["mirror_brooch","Mirror Brooch","ward",45,"def_heavy",3,.35,30,8,"Reduce a direct hit of 30 damage or more by 3."],
	["silver_aegis","Silver Aegis","ward",55,"def_first",5,.35,3,12,"Reduce the first damaging hit by 5."],
	["last_ember","Last Ember","ward",60,"heal_low_once",5,.25,3,16,"Once per battle, recover 5% max HP after surviving a direct hit at 25% HP or below."],
	["iron_signet","Iron Signet","relic",25,"atk_first",2,.35,3,0,"Deal +2 damage on the first damaging move."],
	["fox_tooth","Fox-Tooth Token","relic",35,"atk_period",2,.35,3,0,"Deal +2 damage on every third round."],
	["dusk_shard","Dusk Shard","relic",40,"atk_low",2,.35,3,0,"Deal +2 damage while at 35% HP or below."],
	["golden_prism","Golden Prism","relic",45,"atk_active",1,.35,3,8,"Deal +1 damage while Blade Mode is active."],
	["hearth_bead","Hearth Bead","relic",55,"guard_heal",4,.35,3,12,"Once per battle, recover 4 HP after successfully covering an ally."],
	["blackstone_signet","Blackstone Signet","relic",65,"atk_first",4,.35,3,16,"Deal +4 damage on the first damaging move."],
	["lion_clasp","Lion Clasp","ward",35,"def_cover",2,.35,3,4,"Take 2 less direct damage when intercepting for an ally."],
	["pearl_cord","Pearl Cord","ward",40,"def_active",1,.35,3,8,"Take 1 less direct damage during an empowered mode."],
	["oak_leaf_ward","Oak Leaf Ward","ward",45,"def_healthy",2,.75,3,10,"Take 2 less direct damage while at 75% HP or above."],
	["moonstone_guard","Moonstone Guard","ward",50,"def_period",3,.35,4,14,"Reduce direct damage by 3 every fourth round."],
	["sun_medallion","Sun Medallion","relic",40,"atk_healthy",2,.75,3,6,"Deal +2 direct damage while at 75% HP or above."],
	["azure_whetstone","Azure Whetstone","relic",35,"atk_normal",1,.35,3,4,"Deal +1 direct damage while not empowered."],
	["silver_hourglass","Silver Hourglass","relic",50,"atk_period",3,.35,4,14,"Deal +3 direct damage every fourth round."],
	["crescent_fang","Crescent Fang","relic",45,"heal_plus",2,.35,3,10,"Binder companion healing restores 2 additional HP."]
]

# Earned investigation rewards are derived from completed case records. They
# never enter merchant stock or the wallet's mutable purchase ledger.
const SPECIAL_ITEMS:=[
	["midnight_ticket","Midnight Ticket","relic",0,"atk_first",3,.35,3,0,"Deal +3 damage on the first damaging move of each battle."],
	["oathbound_crest","Oathbound Crest","ward",0,"def_cover",2,.35,3,0,"Take 2 less direct damage when intercepting for an ally."],
	["silvered_reflection","Silvered Reflection","ward",0,"def_heavy",3,.35,30,0,"Reduce a direct hit of 30 damage or more by 3."],
	["guiding_lantern","Guiding Lantern","relic",0,"guard_heal",5,.35,3,0,"Once per battle, recover 5 HP after successfully covering an ally."],
	["drowned_bell_fragment","Drowned Bell Fragment","relic",0,"atk_period",3,.35,3,0,"Deal +3 damage on every third round."],
	["doppelgangers_mirror","Doppelgänger's Mirror","ward",0,"resist_deception",1,.35,3,0,"True Reflection: once per battle, prevent a deception or confusion status. Direct damage still applies."],
	["wayfarers_compass","Wayfarer's Compass","ward",0,"def_period",3,.35,3,0,"Reduce direct damage by 3 every third round."],
	["silver_dance_brooch","Silver Dance Brooch","ward",0,"resist_deception",1,.35,3,0,"Once per battle, resist a deception or enchanting dance status. Direct damage still applies."],
	["afanc_riverstone","Floodkeeper's Riverstone","relic",0,"guard_heal",6,.35,3,0,"Once per battle, recover 6 HP after successfully covering an ally."],
	["scorched_feather","Scorched Feather","ward",0,"def_first",4,.35,3,0,"Reduce the first damaging hit of each optional battle by 4."],
	["butterfly_token","Butterfly Token","ward",0,"def_period",2,.35,3,0,"Reduce direct damage by 2 every third round."]
]

static func _earned_rewards(data:Dictionary)->Array:
	if not Inv.valid_state(data) or not CloverMystery.valid_state(data) or not Folklore.valid_state(data) or not Secrets.valid_state(data):return []
	var rewards:=Inv.reward_ids(data)+CloverMystery.reward_ids(data)+Folklore.reward_ids(data)+Secrets.reward_ids(data)
	var result:Array=[]
	for row in SPECIAL_ITEMS:
		if row[0] in rewards:result.append(row[0])
	return result

static func _default()->Dictionary:
	return {"accepted":false,"visited":false,"clues":[],"mimics":{},"wins":[],"completed":false,"marks":0,"paid_through":0,"owned":[],"equipped":{}}

static func _integer(value:Variant,minimum:int,maximum:int)->bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=minimum and value<=maximum

static func _unique_known(value:Variant,allowed:Array)->bool:
	if not value is Array or value.size()>allowed.size():return false
	var seen:Dictionary={}
	for key in value:
		if not key is String or key not in allowed or seen.has(key):return false
		seen[key]=true
	return true

static func _item_ids()->Array:
	var result:Array=[]
	for row in ITEMS:result.append(row[0])
	return result

static func valid_state(data:Dictionary)->bool:
	if not data.has(KEY):return true
	var raw:Variant=data[KEY]
	if not raw is Dictionary:return false
	for key in raw:
		if key not in _default():return false
	var s:=_default();s.merge(raw,true)
	for key in ["accepted","visited","completed"]:
		if not s[key] is bool:return false
	if not _integer(s.marks,0,MAX_MARKS) or not _integer(s.paid_through,0,A.completed(data,"tremors")):return false
	if not _unique_known(s.clues,CLUES) or not _unique_known(s.wins,ENCOUNTERS) or not _unique_known(s.owned,_item_ids()):return false
	if not s.mimics is Dictionary or not s.equipped is Dictionary:return false
	if not s.accepted:
		# Cases may award gear before the invitation. No merchant progress,
		# wallet or purchased stock can exist in that state.
		var merchant:=s.duplicate(true)
		merchant.equipped={}
		merchant.marks=int(merchant.marks);merchant.paid_through=int(merchant.paid_through)
		if merchant!=_default():return false
	if not s.visited and (not s.clues.is_empty() or not s.wins.is_empty() or not s.mimics.is_empty()):return false
	if s.clues.size()!=CLUES.size() and (not s.wins.is_empty() or not s.mimics.is_empty()):return false
	if s.wins!=ENCOUNTERS.slice(0,s.wins.size()):return false
	for id in s.mimics:
		if id not in MIMICS or not s.mimics[id] is bool:return false
		# A choice is legal only in an already cleared mimic or the offered one.
		if ENCOUNTERS.find(id)>s.wins.size():return false
	for id in s.wins:
		if id in MIMICS and not s.mimics.has(id):return false
	if s.completed and s.wins.size()!=ENCOUNTERS.size():return false
	if not s.completed and not s.owned.is_empty():return false
	var owned:Array=s.owned+_earned_rewards(data)
	var assigned:Dictionary={}
	for who in s.equipped:
		if not who is String or not wearer_available(data,who):return false
		var gear:Variant=s.equipped[who]
		if not gear is Dictionary or gear.is_empty():return false
		for slot in gear:
			if slot not in SLOTS or not gear[slot] is String:return false
			var id:String=gear[slot]
			var info:=item(id)
			if info.is_empty() or info.slot!=slot or id not in owned or assigned.has(id):return false
			assigned[id]=true
	return true

static func state(data:Dictionary)->Dictionary:
	var result:=_default()
	if data.has(KEY) and valid_state(data):result.merge(data[KEY].duplicate(true),true)
	return result

static func _commit(data:Dictionary,next:Dictionary)->void:
	data[KEY]=next

static func available(data:Dictionary)->bool:
	return not bool(state(data).accepted) and T.actor_unlocked(data,T.VYRDEN) and A.completed(data,"tremors")>=INVITATION_MISSIONS

static func accept(data:Dictionary)->bool:
	if not available(data):return false
	var next:=_default()
	next.equipped=state(data).equipped.duplicate(true)
	next.accepted=true;next.paid_through=A.completed(data,"tremors")
	_commit(data,next)
	return true

static func visit(data:Dictionary)->bool:
	var next:=state(data)
	if not next.accepted or next.visited:return false
	next.visited=true;_commit(data,next)
	return true

static func examine(data:Dictionary,key:String)->bool:
	var next:=state(data)
	if not next.visited or next.completed or key not in CLUES or key in next.clues:return false
	next.clues.append(key);_commit(data,next)
	return true

static func next_encounter(data:Dictionary)->String:
	var next:=state(data)
	if not next.visited or next.completed or next.clues.size()!=CLUES.size() or next.wins.size()>=ENCOUNTERS.size():return ""
	return str(ENCOUNTERS[next.wins.size()])

static func inspect_mimic(data:Dictionary,id:String,inspect:bool)->bool:
	if id not in MIMICS or next_encounter(data)!=id:return false
	var next:=state(data)
	if next.mimics.has(id):return false
	next.mimics[id]=inspect;_commit(data,next)
	return true

static func encounter(data:Dictionary,id:String,replay:=false)->Dictionary:
	if not RECORDS.has(id):return {}
	var s:=state(data)
	if replay:
		if not s.completed:return {}
	elif id!=next_encounter(data):return {}
	if id in MIMICS and not s.mimics.has(id):return {}
	var result:Dictionary=RECORDS[id].duplicate(true)
	result.id=id;result.vault_profile=id
	result.inspected=id in MIMICS and bool(s.mimics.get(id,false))
	result.surprise=id in MIMICS and not result.inspected
	result.label=str(result.enemy)
	result.vault_replay=replay
	return result

static func record_victory(data:Dictionary,id:String)->bool:
	if encounter(data,id).is_empty():return false
	var next:=state(data)
	next.wins.append(id);_commit(data,next)
	return true

static func finish(data:Dictionary)->bool:
	var next:=state(data)
	if not next.accepted or not next.visited or next.completed or next.wins!=ENCOUNTERS:return false
	next.completed=true
	next.marks=mini(MAX_MARKS,int(next.marks)+CLEAR_REWARD)
	_commit(data,next)
	return true

static func balance(data:Dictionary)->int:
	return int(state(data).marks)

static func award_outing(data:Dictionary)->bool:
	var next:=state(data)
	if not next.accepted:return false
	var completed:=A.completed(data,"tremors")
	if completed<=int(next.paid_through):return false
	# Called together with the real outing completion transaction. If an old
	# version skipped the hook, do not award a retroactive pile of currency.
	next.paid_through=completed
	next.marks=mini(MAX_MARKS,int(next.marks)+OUTING_REWARD)
	_commit(data,next)
	return true

static func shop_unlocked(data:Dictionary)->bool:
	return bool(state(data).completed)

static func owned_items(data:Dictionary)->Array:
	return state(data).owned+_earned_rewards(data)

static func gear_available(data:Dictionary)->bool:
	return shop_unlocked(data) or not _earned_rewards(data).is_empty()

static func item(id:String)->Dictionary:
	for row in ITEMS+SPECIAL_ITEMS:
		if row[0]==id:
			var original:=int(row[3])
			var reward_only:=original==0
			var price:=0 if reward_only else maxi(1,ceili(float(original)*(1.0-DISCOUNT_PERCENT/100.0)))
			return {"reward_only":reward_only,"id":id,"name":row[1],"slot":row[2],"base_price":original,"price":price,"effect":row[4],"value":row[5],"threshold":row[6],"period":row[7],"min_completed":row[8],"description":row[9]}
	return {}

static func shop_items(data:Dictionary)->Array:
	var s:=state(data);var rows:Array=[]
	if not s.completed:return rows
	for id in _item_ids():
		var info:=item(id)
		info.owned=id in s.owned
		info.available=not info.owned and A.completed(data,"tremors")>=int(info.min_completed)
		rows.append(info)
	return rows

static func buy(data:Dictionary,id:String)->bool:
	var s:=state(data);var info:=item(id)
	if not s.completed or info.is_empty() or bool(info.reward_only) or id in s.owned or int(s.marks)<int(info.price) or A.completed(data,"tremors")<int(info.min_completed):return false
	s.marks=int(s.marks)-int(info.price);s.owned.append(id);_commit(data,s)
	return true

static func wearer_available(data:Dictionary,who:String)->bool:
	return who in WEARERS and T.actor_unlocked(data,who)

static func equipped(data:Dictionary,who:String)->Array[Dictionary]:
	var s:=state(data);var result:Array[Dictionary]=[]
	if not wearer_available(data,who):return result
	var gear:Dictionary=s.equipped.get(who,{})
	for slot in SLOTS:
		var info:=item(str(gear.get(slot,"")))
		if not info.is_empty():result.append(info)
	return result

static func equip(data:Dictionary,who:String,slot:String,id:String)->bool:
	var s:=state(data)
	if not gear_available(data) or slot not in SLOTS or not wearer_available(data,who):return false
	var gear:Dictionary=s.equipped.get(who,{})
	if str(gear.get(slot,""))==id:return false
	if id!="":
		var info:=item(id)
		if info.is_empty() or info.slot!=slot or id not in owned_items(data):return false
		# Transfer the one copy from its former wearer before assigning.
		for old_wearer in s.equipped.keys():
			var previous:Dictionary=s.equipped[old_wearer]
			if previous.get(slot,"")==id:
				previous.erase(slot)
				if previous.is_empty():s.equipped.erase(old_wearer)
		gear=s.equipped.get(who,{})
		gear[slot]=id;s.equipped[who]=gear
	else:
		gear.erase(slot)
		if gear.is_empty():s.equipped.erase(who)
		else:s.equipped[who]=gear
	_commit(data,s)
	return true
