extends RefCounted
## Optional Blades-only creature collection. All three artists' sketches
## become available together upon meeting a creature; no reward, action or stat cost.
const Content:=preload("res://scripts/core/content_store.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const CATALOG:="res://data/blades/adventures_tremors.json"
const NOTES:="res://data/blades/field_journal_notes.json"
const AUTHORS:=["calysta","clover","vyrden"]
const LABELS:={"calysta":"Calysta • Colored pencil","clover":"Clover • Ink","vyrden":"Vyrden • Watercolor"}
const TARASQUE:="tremor_tarasque"
const HYDRA:="ch14_hydra"
const CHAMP:="champ"
const OUTCOMES:=["previously observed","observed","completed","repelled","adopted"]
static var _catalog:Array=[]
static var _notes:Dictionary={}

static func catalog()->Array:
	if _catalog.is_empty():
		var events:Variant=Content.read_dictionary(CATALOG).get("events",[])
		for item in events:
			var lore:=""
			for line in item.intro:
				if line.speaker=="Vyrden":lore=str(line.text);break
			_catalog.append({"key":str(item.creature_sprite),"name":str(item.creature),"severity":str(item.severity),"lore":lore,"event":str(item.title)})
		_catalog.append({"key":TARASQUE,"name":"Tarasque","severity":"critical","event":"Unexpected invasion","lore":"Tales from the Rhône speak of a fearsome river dragon subdued by Martha. Its formidable shell protects it until the softer underside is exposed. An unexpected visitor to the tremors."})
		_catalog.append({"key":HYDRA,"name":"Hydra","severity":"critical","event":"Lerna • Chapter 14","lore":"The Hydra of Lerna is a famed many-headed serpent of Greek myth. The creature we met bore six enormous heads and regenerated its defenses. Clover and Calysta had to coordinate their attacks to stop it."})
		_catalog.append({"key":CHAMP,"name":"Champ (Wampus-cat)","severity":"low","event":"Preparations • Chapter 18","lore":"A wampus-cat is a fairly tame and unremarkable creature of unknown magical origin, as far as I am aware. Champ is an unusual six-legged feline with the ability to disappear from sight. She has become a beloved companion."})
		_catalog.append({"key":"folklore_nurikabe","name":"Nurikabe","severity":"low","event":"The Neighborhood That Goes Nowhere","lore":"Japanese tales describe an invisible supernatural wall that prevents travelers from continuing. Our tremor formed a whole neighborhood of invisible barriers."})
		_catalog.append({"key":"folklore_baobhan_sith","name":"Baobhan Sith","severity":"high","event":"The Last Dance","lore":"Scottish legends describe supernatural women who lure travelers into dancing and feed on them. The fairy we met bound dancers to a repeating rhythm. Breaking the rhythm released them."})
		_catalog.append({"key":"folklore_afanc","name":"Afanc","severity":"critical","event":"Dam Trouble","lore":"Welsh lake-monster tales describe the afanc in various forms, sometimes a mighty beaver. Ours dammed the river and flooded the neighborhood. Redirecting water could guide it safely away."})
	return _catalog

static func info(key:String)->Dictionary:
	for entry in catalog():
		if entry.key==key:return entry
	return {}

static func note(key:String,artist:String)->String:
	if _notes.is_empty():_notes=Content.read_dictionary(NOTES)
	return str(_notes.get(key,{}).get(artist,""))

static func image_path(key:String,artist:String)->String:
	if info(key).is_empty() or artist not in AUTHORS:return ""
	return "res://assets/blades/journal/%s/%s.webp" % [artist,key]

static func _integer(n:Variant,minimum:int,maximum:int)->bool:
	return (n is int or n is float) and is_finite(float(n)) and n==floor(n) and n>=minimum and n<=maximum

static func valid_state(data:Dictionary)->bool:
	var raw:Variant=data.get("field_journal",{})
	if not raw is Dictionary or raw.size()>catalog().size():return false
	for key in raw:
		if info(str(key)).is_empty() or not raw[key] is Dictionary:return false
		var item:Dictionary=raw[key]
		if not _integer(item.get("visits"),1,1000000):return false
		if not _integer(item.get("first_day"),0,int(data.get("day",1))) or not _integer(item.get("last_day"),0,int(data.get("day",1))):return false
		if int(item.first_day)>int(item.last_day) or str(item.get("outcome","")) not in OUTCOMES:return false
	return true

## Old saves stored the total but not which encounters were passed. The
## deterministic deck is reconstructible only when no outings were declined.
## Never reveal an uncertain specimen, and don't change any XP or day counters.
static func entries(data:Dictionary,ordered:Array)->Dictionary:
	if data.has("field_journal"):
		var stored:Dictionary=data.field_journal.duplicate(true)
		_story_sightings(data,stored)
		return stored
	var ledger:Dictionary={}
	var state:Dictionary=data.get("adventures",{})
	var completed:=clampi(int(state.get("tremors",0)),0,1000000)
	var cursor:=clampi(int(state.get("tremor_cursor",completed)),0,1000000)
	if cursor==completed and not ordered.is_empty():
		for index in mini(completed,ordered.size()):
			var key:=str(ordered[index].creature_sprite)
			var visits:=1+floori(float(completed-1-index)/float(ordered.size()))
			ledger[key]={"visits":visits,"first_day":0,"last_day":0,"outcome":"previously observed"}
	var wins:=clampi(int(state.get("tremor_invasion_wins",0)),0,1000000)
	if wins>0:ledger[TARASQUE]={"visits":wins,"first_day":0,"last_day":0,"outcome":"repelled"}
	_story_sightings(data,ledger)
	return ledger

## Story encounters are already persisted by the chapter checkpoint and
## canon unlock flags. Derive them on read, so existing saves and replays
## never have to repeat a battle or manufacture a new diary date.
static func _story_sightings(data:Dictionary,ledger:Dictionary)->void:
	var cleared:=T.completed_chapter(data)
	var key:=str(data.get("checkpoint",""))
	var flags:Dictionary=data.get("flags",{})
	var hydra_won:=cleared>=14 or bool(flags.get("chapter14_complete",false))
	if hydra_won or key.begins_with("ch14_"):
		_story_entry(ledger,HYDRA,"completed" if hydra_won else "observed")
	var adopted:=cleared>=18 or bool(flags.get("ch18_champ_adopted",false)) or bool(flags.get("chapter18_complete",false))
	if adopted or key.begins_with("ch18_"):
		_story_entry(ledger,CHAMP,"adopted" if adopted else "observed")

static func _story_entry(ledger:Dictionary,key:String,outcome:String)->void:
	if not ledger.has(key):
		ledger[key]={"visits":1,"first_day":0,"last_day":0,"outcome":outcome}
	elif OUTCOMES.find(outcome)>OUTCOMES.find(str(ledger[key].outcome)):
		ledger[key].outcome=outcome

static func preserve(data:Dictionary,ordered:Array)->void:
	if not data.has("field_journal"):data["field_journal"]=entries(data,ordered)

static func _add(ledger:Dictionary,key:String,day:int,outcome:String)->bool:
	if info(key).is_empty():return false
	var fresh:=not ledger.has(key)
	var old:Dictionary=ledger.get(key,{"visits":0,"first_day":day,"last_day":day,"outcome":"previously observed"})
	# Revisiting the very same offered encounter after backing out or
	# reloading is a single sighting; resolution only upgrades the record.
	if fresh or int(old.last_day)!=day:old.visits=mini(1000000,int(old.visits)+1)
	old.last_day=day
	if OUTCOMES.find(outcome)>OUTCOMES.find(str(old.outcome)):old.outcome=outcome
	ledger[key]=old
	return fresh

## Snapshot the first actual sighting into the save; do not count it again
## when the player finishes, retries, loses, retreats or reloads that outing.
static func observe(data:Dictionary,ordered:Array,key:String)->bool:
	if info(key).is_empty():return false
	var ledger:=entries(data,ordered)
	var day:=clampi(int(data.get("day",1)),1,1000000)
	if ledger.has(key) and int(ledger[key].last_day)==day:return false
	_add(ledger,key,day,"observed")
	data["field_journal"]=ledger
	return true

## Called by the real adventure reward transaction once the specific
## offered encounter has been validated. Repeated outings add a visit but
## never duplicate entries; an invasion repelling the original creature
## records it as observed rather than claiming it was fought.
static func record(data:Dictionary,ordered:Array,event:Dictionary,invasion_won:bool,invasion_seen:bool)->Array:
	var ledger:=entries(data,ordered)
	var discovered:Array=[]
	var key:=str(event.get("creature_sprite",""))
	var day:=clampi(int(data.get("day",1)),1,1000000)
	if _add(ledger,key,day,"observed" if invasion_won else "completed"):discovered.append(key)
	if invasion_seen or invasion_won:
		if _add(ledger,TARASQUE,day,"repelled" if invasion_won else "observed"):discovered.append(TARASQUE)
	data["field_journal"]=ledger
	return discovered

## Investigations are one-time sightings; completing them on a later day
## updates the outcome without counting the same creature twice.
static func resolve_case(data:Dictionary,ordered:Array,key:String)->bool:
	var ledger:=entries(data,ordered)
	if not ledger.has(key):return false
	var entry:Dictionary=ledger[key]
	entry.outcome="completed"
	entry.last_day=clampi(int(data.get("day",1)),1,1000000)
	data["field_journal"]=ledger
	return true
