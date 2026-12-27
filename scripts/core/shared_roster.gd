extends RefCounted
## Read-only, profile-scoped roster. The campaign engines remain authoritative
## for unlocks and progression. IDs are namespaced so variants never collide.
const Content := preload("res://scripts/core/content_store.gd")
const LoveParty := preload("res://scripts/core/party_engine.gd")
const LoveForms := preload("res://scripts/core/episode_zero_forms.gd")
const LoveSave := preload("res://scripts/core/save_store.gd")
const BladesSave := preload("res://scripts/blades/blades_save.gd")
const T := preload("res://scripts/blades/techniques.gd")
const A := preload("res://scripts/blades/adventures.gd")
const Trio := preload("res://scripts/blades/trio_battle.gd")
const PARTY_DATA := "res://data/party/love_beyond.json"
const BOND_DATA := "res://data/bonds/love_beyond.json"
const BLADES_IDS := ["calysta","clover",T.JACKET,T.DRAGON,T.VYRDEN,T.CHAMP,T.BINDER,T.CORRUPTED,T.EXCALIBUR,T.STAFFLESS,T.MORDRED,T.ARTHUR,T.MERLIN,T.MORGAN,T.KNIGHT_MORDRED]
const BLADES_PORTRAITS := {
	"calysta":"calysta_neutral","clover":"clover_neutral",T.JACKET:"calysta_jacket_confident",T.DRAGON:"clover_dragon_neutral",
	T.VYRDEN:"vyrden_serene",T.CHAMP:"champ_neutral",T.BINDER:"binder_neutral",T.CORRUPTED:"clover_corrupted_determined",
	T.EXCALIBUR:"calysta_excalibur_determined",T.STAFFLESS:"vyrden_staffless_determined",T.MORDRED:"mordred_berserker_helmeted",
	T.ARTHUR:"arthur_calm",T.MERLIN:"merlin_serene",T.MORGAN:"morgan_smug",T.KNIGHT_MORDRED:"mordred_wary"
}
const LOVE_PORTRAITS := {
	"asmodeus_full_power":"asmodeus","haniel_full_power":"haniel","infernal_devotee_ally":"infernal_devotee"
}

static func read_profile(slot:=0)->Array[Dictionary]:
	var love := LoveSave.load_save(slot)
	var blades := BladesSave.read(slot)
	return catalog(love,blades,LoveSave.save_block_reason(slot).is_empty(),not BladesSave.is_blocked(slot))

static func catalog(love:Dictionary,blades:Dictionary,love_valid:=true,blades_valid:=true)->Array[Dictionary]:
	var entries:Array[Dictionary]=[]
	var config:=Content.read_dictionary(PARTY_DATA)
	var party:=LoveParty.new()
	party.begin(love,config)
	var part:=int(love.get("campaigns",{}).get("love_beyond",{}).get("opening_parts_completed",0))
	for id in config.get("character_order",[]):
		var sheet:=party.sheet(str(id),love)
		var name:=LoveParty.display_name(str(id),love)
		if id in ["asmodeus","haniel"]:name+=" · Survival Arc"
		var portrait:="res://assets/love_beyond/dialogue_portraits/%s/neutral.webp" % str(LOVE_PORTRAITS.get(id,id))
		if id=="household_wyvern":portrait="res://assets/love_beyond/pixel_battles/household_wyvern.png"
		if not ResourceLoader.exists(portrait):
			portrait="res://assets/love_beyond/pixel_battles/%s.png" % str(id)
		entries.append({"id":"love/"+str(id),"native_id":str(id),"family":str(id),"campaign":"Love Beyond","name":name,"level":int(sheet.get("level",1)),"role":str(sheet.get("role","")),"portrait":portrait,"unlocked":love_valid and party.is_unlocked(str(id))})
	for id in LoveForms.FORM_IDS:
		var full:=Content.load_character(id)
		entries.append({"id":"love/"+id,"native_id":id,"family":LoveForms.base_form(id),"campaign":"Love Beyond","name":str(full.get("name",id)),"level":int(full.get("level",9)),"role":"Full Power","portrait":"res://assets/love_beyond/dialogue_portraits/%s/neutral.webp" % str(LOVE_PORTRAITS[id]),"unlocked":love_valid and LoveForms.unlocked(part)})
	# Base fighters are selectable when the native practice roster is unlocked;
	# spoiler preview fights do NOT grant finale or Camelot characters.
	var opening:=T.completed_chapter(blades)>=3
	for id in BLADES_IDS:
		var family:String=str(id)
		if id in ["calysta",T.JACKET,T.EXCALIBUR]:family="calysta"
		if id in ["clover",T.DRAGON,T.CORRUPTED]:family="clover"
		if id in [T.VYRDEN,T.STAFFLESS]:family="vyrden"
		if id in [T.MORDRED,T.KNIGHT_MORDRED]:family="mordred"
		entries.append({"id":"blades/"+id,"native_id":id,"family":family,"campaign":"Blades","name":T.display_name(id),"level":A.level(blades,"tremors" if id==T.BINDER else id),"role":"Companion" if id==T.CHAMP else ("Controller" if id==T.BINDER else ("Native power" if T.is_finale(id) else "Weapon partner")),"portrait":"res://assets/blades/portraits/%s.webp" % str(BLADES_PORTRAITS[id]),"unlocked":blades_valid and opening and T.actor_unlocked(blades,id)})
	return entries

static func unlocked_rows(entries:Array)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for row in entries:
		if row is Dictionary and bool(row.get("unlocked",false)):
			result.append(row.duplicate(true))
	return result

static func entry(entries:Array,id:String)->Dictionary:
	for row in entries:
		if row is Dictionary and str(row.get("id",""))==id:return row
	return {}

# Reject duplicates and locked/missing entries rather than granting a stale
# preset access to a deleted or blocked campaign save.
static func validate_team(entries:Array,members:Array)->bool:
	if members.is_empty() or members.size()>3:return false
	var seen:Dictionary={}
	for raw in members:
		if not raw is String or seen.has(raw) or not bool(entry(entries,raw).get("unlocked",false)):return false
		seen[raw]=true
	return true

static func safe_team(entries:Array,members:Array)->Array[String]:
	var safe:Array[String]=[]
	for raw in members:
		if raw is String and raw not in safe and bool(entry(entries,raw).get("unlocked",false)) and safe.size()<3:safe.append(raw)
	return safe

static func team_name(entries:Array,members:Array)->String:
	var families:Array[String]=[]
	for id in members:
		var row:=entry(entries,str(id))
		if not row.is_empty():families.append(str(row.family))
	families.sort()
	match "/".join(families):
		"calysta/clover/vyrden":return "Team Blades"
		"asmodeus/calysta/clover":return "Team Blond Girl and Edgelords"
		"asmodeus/azrael/haniel":return "Heaven and Hell"
		"asmodeus/azazel/infernal_devotee_ally":return "Infernal Entourage"
		"alric/asmodeus/haniel":return "Cliffside Household"
		_:return "Custom Team"

# This is a preview only. No gauge is spent here, and source-native unlock
# conditions remain mandatory. No guessed cross-series bond attacks.
static func compatible_bonds(love:Dictionary,blades:Dictionary,entries:Array,members:Array)->Array[String]:
	var names:Array[String]=[]
	if not validate_team(entries,members):return names
	var lb:Dictionary=love.get("campaigns",{}).get("love_beyond",{})
	var flags:=LoveParty.story_flags(lb)
	var part:=int(lb.get("opening_parts_completed",0))
	for bond:Dictionary in Content.read_dictionary(BOND_DATA).get("definitions",[]):
		var required:=str(bond.get("requires_story_flag",""))
		if part<int(bond.get("unlock_after_part",0)) or (not required.is_empty() and not bool(flags.get(required,false))):continue
		if bond.get("partners",[]).all(func(id):return members.has("love/"+str(id))):names.append(str(bond.name))
	if bool(flags.get("wyvern_adult_fighter",false)) and members.has("love/haniel") and members.has("love/household_wyvern"):names.append("Guardian of the Heavens")
	for key in Trio.PAIRS:
		var bond:Dictionary=Trio.PAIRS[key]
		if bond.members.all(func(id):return members.has("blades/"+str(id))):names.append(str(bond.name))
	return names
