extends RefCounted
## Separate character routines. Completing any one of the authored events
## grants identical XP. Read-only event selection cannot reroll or advance it.
const Content := preload("res://scripts/core/content_store.gd")
const Techniques := preload("res://scripts/blades/techniques.gd")
const Journal := preload("res://scripts/blades/field_journal.gd")
const PATHS := {"clover":"res://data/blades/adventures_clover.json", "calysta":"res://data/blades/adventures_calysta.json","tremors":"res://data/blades/adventures_tremors.json"}
const XP_PER_EVENT := 25
const XP_PER_LEVEL := 100
const MAX_LEVEL := 8
const MAX_COUNT := 1000000
const LEGACY_SEED := 726137
const TREMOR_LEGACY_COUNT := 15
const INVASION_CHANCE := 1 # exactly one successful outcome in 100
const INVASION_BONUS := 25
const SEVERITY := {"harmless":"Harmless","low":"Low","moderate":"Moderate","high":"High","critical":"Critical"}
const SEVERITY_LEVELS := {"harmless":Vector2i(4,4),"low":Vector2i(4,5),"moderate":Vector2i(5,6),"high":Vector2i(6,7),"critical":Vector2i(7,8)}
static var _catalogs: Dictionary = {}


static func catalog(who: String) -> Array:
	if not PATHS.has(who):
		return []
	if not _catalogs.has(who):
		var raw: Variant = Content.read_dictionary(PATHS[who]).get("events", [])
		var events: Array = []
		var seen := {}
		if raw is Array:
			for item in raw:
				if not valid_event(item, who) or seen.has(item.id):
					continue
				events.append(item)
				seen[item.id] = true
		_catalogs[who] = events
	return _catalogs[who]


static func _lines(value: Variant) -> bool:
	if not value is Array or value.is_empty() or value.size() > 12:
		return false
	for line in value:
		if not line is Dictionary or not line.get("speaker") is String or not line.get("text") is String or line.text.strip_edges().is_empty():
			return false
	return true


static func valid_event(value: Variant, who: String) -> bool:
	if not value is Dictionary:
		return false
	var id := str(value.get("id", ""))
	var kind := str(value.get("kind", ""))
	if not id.begins_with(who + "_") or str(value.get("title", "")).is_empty() or str(value.get("location", "")).is_empty():
		return false
	if not _lines(value.get("intro")) or not _lines(value.get("resolution")):
		return false
	if who=="tremors":return _valid_tremor(value)
	if kind == "dialogue":
		var choices: Variant = value.get("choices")
		if not choices is Array or choices.size() != 2:
			return false
		for choice in choices:
			if not choice is Dictionary or str(choice.get("label", "")).is_empty() or not _lines(choice.get("reply")):
				return false
		return true
	if kind == "combat":
		var battle: Variant = value.get("battle")
		if not battle is Dictionary or str(battle.get("enemy", "")).is_empty() or str(battle.get("enemy_sprite", "")).is_empty():
			return false
		for key in ["enemy_hp", "enemy_attack"]:
			var n: Variant = battle.get(key)
			if not (n is int or n is float) or not is_finite(float(n)) or n < 1 or n != floor(n):
				return false
		return int(battle.enemy_hp) <= 200 and int(battle.enemy_attack) <= 20
	return false


static func _valid_tremor(event:Dictionary)->bool:
	var threat:=str(event.get("severity",""))
	if not SEVERITY.has(threat):return false
	var lv:Variant=event.get("recommended_level")
	if not (lv is int or lv is float) or not is_finite(float(lv)) or lv!=floor(lv):return false
	var range_:Vector2i=SEVERITY_LEVELS[threat]
	if int(lv)<range_.x or int(lv)>range_.y:return false
	var creature:=str(event.get("creature",""))
	var sprite:=str(event.get("creature_sprite",""))
	if creature.is_empty() or not sprite.begins_with("tremor_") or not sprite.is_valid_identifier():return false
	var explained:=false
	for line in event.intro:
		if line.speaker=="Vyrden" and not line.text.strip_edges().is_empty():explained=true
	if not explained:return false
	var kind:=str(event.get("kind",""))
	var needs_battle:=kind=="combat"
	if kind=="choice":
		var choices:Variant=event.get("choices")
		if not choices is Array or choices.size()!=2:return false
		if not choices[0] is Dictionary or not choices[1] is Dictionary:return false
		if choices[0].get("label")==choices[1].get("label"):return false
		for choice in choices:
			if str(choice.get("label","")).is_empty() or not choice.get("fight") is bool or not _lines(choice.get("reply")):return false
			needs_battle=needs_battle or bool(choice.fight)
	elif kind not in ["dialogue","combat"]:return false
	if not needs_battle:return true
	if threat=="harmless":return false
	var battle:Variant=event.get("battle")
	if not battle is Dictionary or str(battle.get("enemy","")).is_empty() or str(battle.get("enemy_sprite",""))!=sprite:return false
	for key in ["enemy_hp","enemy_attack"]:
		var n:Variant=battle.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<1 or n!=floor(n):return false
	return int(battle.enemy_hp)<=200 and int(battle.enemy_attack)<=20

static func severity_label(event:Dictionary)->String:
	return str(SEVERITY.get(str(event.get("severity","")),"Unknown"))

static func cursor(data:Dictionary)->int:
	# Legacy saves counted completed daily expeditions; the new cursor also
	# counts declined optional threats without ever granting them XP.
	return clampi(int(data.get("adventures",{}).get("tremor_cursor",completed(data,"tremors"))),0,MAX_COUNT)

static func invasion_wins(data:Dictionary)->int:
	return clampi(int(data.get("adventures",{}).get("tremor_invasion_wins",0)),0,MAX_COUNT)

static func prepare_invasion(data:Dictionary)->bool:
	# Seed is separate from the shuffled encounter deck. Initialize once and
	# commit before showing the outing, including on older Chapter 18 saves.
	if not available(data,"tremors"):return false
	var state:Dictionary=data.get("adventures",{}).duplicate(true)
	if state.has("tremor_invasion_seed"):return false
	state.tremor_invasion_seed=randi_range(1,2147483647)
	data["adventures"]=state
	return true

static func invasion_roll(data:Dictionary)->bool:
	if not available(data,"tremors"):return false
	var seed:=int(data.get("adventures",{}).get("tremor_invasion_seed",0))
	if seed<1:return false
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed+cursor(data)*1000003+90437
	return rng.randi_range(1,100)<=INVASION_CHANCE

static func defer_tremor(data:Dictionary,expected_id:String)->bool:
	if not available(data,"tremors"):return false
	var next:=next_event(data,"tremors")
	if next.is_empty() or next.id!=expected_id:return false
	Journal.preserve(data,order(data,"tremors"))
	var state:Dictionary=data.get("adventures",{}).duplicate(true)
	if not state.has("seed"):state.seed=LEGACY_SEED
	state.tremor_cursor=mini(MAX_COUNT,cursor(data)+1)
	state.tremor_last_day=int(data.day)
	data["adventures"]=state
	return true


static func valid_state(data: Dictionary) -> bool:
	var state: Variant = data.get("adventures", {})
	if not state is Dictionary:
		return false
	for key in state:
		if key not in ["seed", "clover", "calysta", "tremors", "tremor_last_day", "tremor_cursor", "tremor_invasion_seed", "tremor_invasion_wins"]:
			return false
		var n: Variant = state[key]
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n != floor(n):
			return false
		if key in ["seed","tremor_invasion_seed"] and n > 2147483647:
			return false
		if key=="tremor_last_day" and n > int(data.get("day",1)):
			return false
		if key=="tremor_invasion_seed" and n<1:return false
		if key not in ["seed","tremor_invasion_seed"] and n > MAX_COUNT:
			return false
	if state.has("tremor_cursor") and int(state.tremor_cursor)<int(state.get("tremors",0)):return false
	if int(state.get("tremor_invasion_wins",0))>int(state.get("tremors",0)):return false
	return true


static func completed(data: Dictionary, who: String) -> int:
	if who in Techniques.CURRENT_TRIO or who in [Techniques.CHAMP,Techniques.BINDER]: who="tremors"
	if not PATHS.has(who):
		return 0
	var state: Dictionary = data.get("adventures", {})
	if state.has(who):
		return clampi(int(state[who]), 0, MAX_COUNT)
	# Legacy saves had a deed counter and $35 per street victory. Retro-credit
	# both, including money lost in the canon theft, without modifying saves.
	if who=="tremors":return 0
	if who == "calysta":
		return clampi(int(data.get("deeds", 0)), 0, MAX_COUNT)
	return clampi(int(float(int(data.get("street_savings", 0)) + int(data.get("street_savings_lost", 0))) / 35.0), 0, MAX_COUNT)


static func xp(data: Dictionary, who: String) -> int:
	return completed(data,who)*XP_PER_EVENT+(invasion_wins(data)*INVASION_BONUS if who=="tremors" or who in Techniques.CURRENT_TRIO or who in [Techniques.CHAMP,Techniques.BINDER] else 0)


static func story_base_level(data:Dictionary,who:String)->int:
	# Story milestones grow both original protagonists equally; derive from
	# authored progress, never grant or mutate the daily EXP ledger.
	if Techniques.is_finale(who):return MAX_LEVEL
	if who in Techniques.CURRENT_TRIO or who in ["tremors",Techniques.CHAMP,Techniques.BINDER]:return 4
	if who not in ["clover","calysta"]:return 1
	var cleared:=Techniques.completed_chapter(data)
	return 1+int(cleared>=6)+int(cleared>=8)+int(cleared>=12)

static func level(data: Dictionary, who: String) -> int:
	# Later incarnations retain independent progression at their Lv4 entry.
	# Existing optional EXP is additive, so no saved progress can be lost.
	return clampi(story_base_level(data,who)+int(float(xp(data,who))/XP_PER_LEVEL),1,MAX_LEVEL)


static func progress_text(data: Dictionary, who: String) -> String:
	var lv := level(data, who)
	return "Lv %d  •  %d XP (MAX)" % [lv, xp(data, who)] if lv >= MAX_LEVEL else "Lv %d  •  %d/%d XP" % [lv, xp(data, who) % XP_PER_LEVEL, XP_PER_LEVEL]


static func available(data: Dictionary, who: String) -> bool:
	if who=="tremors":
		return Techniques.actor_unlocked(data,Techniques.VYRDEN) and cursor(data)<MAX_COUNT and completed(data,who)<MAX_COUNT and int(data.get("adventures",{}).get("tremor_last_day",0))<int(data.get("day",1))
	if Techniques.actor_unlocked(data,Techniques.VYRDEN):return false
	if Techniques.completed_chapter(data) < 3 or completed(data, who) >= MAX_COUNT:
		return false
	if who == "calysta":
		return not bool(data.get("deed_today", false))
	if who == "clover":
		var flags: Dictionary = data.get("flags", {})
		return bool(flags.get("blades_streets_unlocked", false)) and not bool(flags.get("ch12_savings_stolen", false)) and not bool(data.get("street_today", false))
	return false


static func order(data: Dictionary, who: String) -> Array:
	var source := catalog(who)
	var prefix := mini(source.size(), 3 if who == "calysta" else 1)
	var front := source.slice(0, prefix)
	var tail := source.slice(prefix,mini(TREMOR_LEGACY_COUNT,source.size())) if who=="tremors" else source.slice(prefix)
	var rng := RandomNumberGenerator.new()
	var seed := int(data.get("adventures", {}).get("seed", LEGACY_SEED))
	rng.seed = seed + (397 if who == "calysta" else (1229 if who=="tremors" else 803))
	for i in range(tail.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swapped: Variant = tail[i]
		tail[i] = tail[j]
		tail[j] = swapped
	front.append_array(tail)
	if who=="tremors" and source.size()>TREMOR_LEGACY_COUNT:
		var expansion:=source.slice(TREMOR_LEGACY_COUNT)
		rng.seed=seed+3319
		for i in range(expansion.size()-1,0,-1):
			var j:=rng.randi_range(0,i)
			var swap:Variant=expansion[i]
			expansion[i]=expansion[j];expansion[j]=swap
		front.append_array(expansion)
	return front


static func next_event(data: Dictionary, who: String) -> Dictionary:
	var events := order(data, who)
	return {} if events.is_empty() else events[(cursor(data) if who=="tremors" else completed(data,who)) % events.size()]


## Log a real visible encounter, without consuming the outing or awarding XP.
## For the Tarasque, require the current deterministic invasion to be active.
static func observe_tremor(data:Dictionary,expected_id:String,invader:=false)->bool:
	if not available(data,"tremors"):return false
	var event:=next_event(data,"tremors")
	if event.is_empty() or str(event.id)!=expected_id:return false
	if invader and not invasion_roll(data):return false
	var key:=Journal.TARASQUE if invader else str(event.creature_sprite)
	return Journal.observe(data,order(data,"tremors"),key)

## Only accepts the exact currently offered event and the caller's COPY.
## The opener commits this together with XP, money and the daily gate.
static func complete(data: Dictionary, who: String, expected_id: String, invasion_victory:=false, invasion_seen:=false) -> Dictionary:
	if invasion_victory and (who!="tremors" or not invasion_roll(data)):return {}
	if not available(data, who):
		return {}
	var event := next_event(data, who)
	if event.is_empty() or event.id != expected_id:
		return {}
	var discovered:Array=[]
	if who=="tremors":
		discovered=Journal.record(data,order(data,"tremors"),event,invasion_victory,invasion_seen and invasion_roll(data))
	var old_level := level(data, who)
	var state: Dictionary = data.get("adventures", {}).duplicate(true)
	if not state.has("seed"):
		# The authored first slots are not shuffled. Randomize the remaining
		# deck for new saves; a legacy mid-deck must retain its offered event.
		state.seed = randi_range(1, 2147483647) if completed(data, who) == 0 and completed(data, "calysta" if who == "clover" else "clover") == 0 else LEGACY_SEED
	var old_count := completed(data, who)
	var old_cursor:=cursor(data) if who=="tremors" else 0
	state[who] = mini(MAX_COUNT, old_count + 1)
	data["adventures"] = state
	var gold := 0
	if who=="tremors":
		state.tremor_cursor=mini(MAX_COUNT,old_cursor+1)
		state.tremor_last_day=int(data.day)
		if invasion_victory:state.tremor_invasion_wins=mini(MAX_COUNT,int(state.get("tremor_invasion_wins",0))+1)
	elif who == "clover":
		data["street_today"] = true
		if event.kind == "combat":
			gold = mini(35, 1000000 - int(data.get("street_savings", 0)))
			data["street_savings"] = int(data.get("street_savings", 0)) + gold
	else:
		data["deed_today"] = true
		data["deeds"] = mini(MAX_COUNT, int(data.get("deeds", 0)) + 1)
	return {"xp":XP_PER_EVENT+(INVASION_BONUS if invasion_victory else 0), "cash":gold, "level":level(data, who), "leveled":level(data, who) > old_level,"journal_discovered":discovered}
