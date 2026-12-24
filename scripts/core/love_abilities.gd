extends RefCounted
## Love Beyond's three innate slots. A unit carries only its chosen inherited
## ID and encounter-local spent flags, so active/reserve swaps and suspended
## adventure snapshots cannot restore a consumed ability. No code here writes
## a save or changes XP, Bond gauges, cooldowns, or canonical outcomes.
const SLOT_COUNT:=3
const LEADS:=["asmodeus","haniel"]
const SAVE_KEY:="inherited_powers"

static func row(id:String,title:String,trigger:String,value:int,description:String,threshold:=.35,period:=3,cap:=0)->Dictionary:
	return {"id":id,"name":title,"trigger":trigger,"value":value,"description":description,"threshold":threshold,"period":period,"cap":cap}

static func full_options(who:String,full:=false)->Array:
	# The three choices are recognizably the same power at reduced magnitude
	# for a weakened protagonist. Selection is per individual, once.
	if who in ["asmodeus","asmodeus_full_power"]:
		return [
			row("obsidian_aegis","Obsidian Aegis","def_first",6 if full else 3,"Reduce the first damaging hit of each battle by %d." % (6 if full else 3)),
			row("hellfire_heart","Hellfire Heart","atk_low",6 if full else 3,"Deal +%d direct move damage while at 40%% HP or below." % (6 if full else 3),.40),
			row("infernal_crown","Infernal Crown","atk_period",5 if full else 2,"Every third round, damaging moves deal +%d damage." % (5 if full else 2),.35,3)]
	if who in ["haniel","haniel_full_power"]:
		return [
			row("seraphic_grace","Seraphic Grace","heal_plus",6 if full else 2,"Direct healing restores +%d HP." % (6 if full else 2)),
			row("heavenly_aegis","Heavenly Aegis","def_first",6 if full else 3,"Reduce the first damaging hit of each battle by %d." % (6 if full else 3)),
			row("last_light","Last Light","heal_low_once",12 if full else 8,"Once per battle, surviving a direct hit at 25%% HP or below restores %d%% max HP." % (12 if full else 8),.25)]
	return []

static func _dict(value:Variant)->Dictionary:
	return value if value is Dictionary else {}

static func inherited(save:Dictionary,who:String)->String:
	var love:=_dict(_dict(save.get("campaigns",{})).get("love_beyond",{}))
	var picked:=str(_dict(love.get(SAVE_KEY,{})).get(who,""))
	for a in full_options(who):
		if str(a.id)==picked:return picked
	return ""

static func eligible(save:Dictionary,who:String)->bool:
	if who not in LEADS or not inherited(save,who).is_empty():return false
	var love:=_dict(_dict(save.get("campaigns",{})).get("love_beyond",{}))
	var progress:=_dict(_dict(love.get("progression",{})).get(who,{}))
	return int(progress.get("level",1))>=2

static func pending(save:Dictionary)->Array[String]:
	var result:Array[String]=[]
	for who in LEADS:
		if eligible(save,who):result.append(who)
	return result

static func choose(save:Dictionary,who:String,id:String)->bool:
	if not eligible(save,who):return false
	var valid:=false
	for a in full_options(who):
		if a.id==id:valid=true
	if not valid:return false
	var campaigns:=_dict(save.get("campaigns",{}))
	var love:=_dict(campaigns.get("love_beyond",{}))
	var picks:=_dict(love.get(SAVE_KEY,{})).duplicate(true)
	picks[who]=id;love[SAVE_KEY]=picks;campaigns["love_beyond"]=love;save["campaigns"]=campaigns
	return true

static func player_profile(id:String,choice:="")->Array:
	if id in ["asmodeus_full_power","haniel_full_power"]:return full_options(id,true)
	var items:Array=[]
	match id:
		"asmodeus":
			items=[row("black_ice_affinity","Black Ice Affinity","atk_ice",2,"Black ice techniques deal +2 damage.")]
		"haniel":
			items=[row("angelic_grace","Angelic Grace","heal_plus",3,"Direct healing restores +3 HP.")]
		"alric":
			items=[row("friends_family","Friends and Family","native",0,"Existing 20% discount at Alric's smithy."),
				row("smith_endurance","Smith’s Endurance","def_first",2,"Reduce the first damaging hit by 2."),
				row("hammer_resolve","Hammer Resolve","atk_low",2,"Deal +2 damage at 35% HP or below.")]
		"joren":
			items=[row("farmhand_aim","Farmhand’s Aim","atk_period",2,"Every third round, damaging attacks deal +2."),
				row("quickfooted","Quickfooted","def_first",2,"Reduce the first damaging hit by 2.")]
		"azazel":
			items=[row("hell_strategist","Hell’s Strategist","atk_first",2,"The first damaging move deals +2."),
				row("calculated_magic","Calculated Magic","atk_period",2,"Every third round, damaging magic deals +2.")]
		"azrael":
			items=[row("gravity_focus","Gravity Focus","atk_period",2,"Every third round, damaging attacks deal +2."),
				row("judgment","Judgment","atk_low",3,"Deal +3 damage at 35% HP or below."),
				row("mercy","Measured Mercy","heal_plus",2,"Direct healing restores +2 HP.")]
		"uriel":
			items=[row("lantern_insight","Lantern’s Insight","atk_period",2,"Every third round, damaging attacks deal +2."),
				row("heavens_ward","Heaven’s Ward","def_guard",2,"Take 2 less direct damage when bracing."),
				row("watchful_eye","Watchful Eye","def_first",3,"Reduce the first damaging hit by 3.")]
		"michael":
			items=[row("white_flame_ascendant","White Flame Ascendant","atk_ramp",1,"Gain +1 direct move damage each elapsed round, to a maximum of +6.",.35,3,6),
				row("heaven_authority","Heaven’s Authority","atk_first",2,"The first damaging move deals +2."),
				row("radiant_resolve","Radiant Resolve","def_first",3,"Reduce the first damaging hit by 3.")]
		"infernal_devotee_ally":
			items=[row("infernal_hunger","Infernal Hunger","native",0,"Soul Siphon restores HP through its existing drain."),
				row("devoted_fury","Devoted Fury","atk_low",3,"Deal +3 damage at 35% HP or below.")]
		"household_wyvern":
			items=[row("household_guardian","Household Guardian","native",0,"Can join Haniel's Guardian of the Heavens Bond Ultimate."),
				row("protective_wings","Protective Wings","def_first",3,"Reduce the first damaging hit by 3."),
				row("wing_momentum","Wing Momentum","atk_period",2,"Every third round, damaging attacks deal +2.")]
		"tavia_guest","tavia_valoryn":
			items=[row("vanguard_stance","Vanguard Stance","def_guard",2,"Take 2 less direct damage when bracing."),
				row("crimson_duty","Crimson Duty","atk_first",2,"First damaging attack deals +2.")]
		_:items=[row("steady","Steady Footing","native",0,"Standard move and guard rules.")]
	if id in LEADS:
		for a in full_options(id):
			if str(a.id)==choice:items.append(a)
	return items

static func enemy_profile(id:String)->Array:
	match id:
		"asmodeus_full_power","haniel_full_power":return full_options(id,true)
		"asmodeus","haniel":return player_profile(id)
		"michael":return [
			row("white_flame_ascendant","White Flame Ascendant","atk_ramp",2,"Gain +2 direct attack damage per elapsed round, capped at +8.",.35,3,8),
			row("heaven_authority","Heaven’s Authority","atk_first",3,"First direct attack deals +3."),
			row("radiant_resolve","Radiant Resolve","def_first",4,"First damaging hit is reduced by 4.")]
		"azrael","azrael_trial":return [
			row("gravity_dominion","Gravity Dominion","native",0,"Gravity telegraphs slow exposed fighters in his trial."),
			row("scythe_momentum","Scythe Momentum","atk_period",3,"Every third round, damaging attacks deal +3."),
			row("judgment_ward","Judgment Ward","def_first",4,"Reduce the first damaging blow by 4.")]
		"uriel":return [
			row("lantern_insight","Lantern’s Insight","atk_period",3,"Every third round, damage increases by 3."),
			row("heavens_ward","Heaven’s Ward","def_guard",2,"Take 2 less incoming damage when bracing."),
			row("watchful_eye","Watchful Eye","def_first",4,"First damaging hit is reduced by 4.")]
		"azazel":return player_profile("azazel")
		"bandit_club","bandit_thug":
			return [row("rough_swing","Rough Swing","atk_period",2,"Every third round, direct attacks deal +2.")]
		"bandit_dagger":return [row("cheap_shot","Cheap Shot","atk_first",2,"First direct attack deals +2.")]
		"bandit_heavy":return [row("heavy_plate","Heavy Plate","def_first",4,"First incoming hit is reduced by 4."),row("haymaker","Haymaker","atk_period",2,"Every third round deals +2.")]
		"bandit_shield":return [row("shieldwall","Shield Wall","def_first",4,"First damaging hit is reduced by 4.")]
		"bandit_veteran":return [row("veteran","Veteran Reflexes","def_first",3,"First damaging hit reduced by 3."),row("last_stand","Last Stand","atk_low",2,"Deal +2 below 35% HP.")]
		"forest_outlaw_hunter":return [row("hunter","Hunter’s Ambush","atk_first",2,"First damaging attack deals +2.")]
		"gray_wolf":return [row("pack_step","Pack Instinct","atk_period",1,"Every third round, attack deals +1.")]
		"wild_boar":return [row("thick_hide","Thick Hide","def_first",2,"First damaging hit reduced by 2.")]
		"forest_lynx":return [row("lynx_reflex","Lynx Reflexes","def_first",3,"First damaging hit reduced by 3.")]
		"grizzly_bear":return [row("bear_hide","Bear Hide","def_first",3,"First damaging hit reduced by 3."),row("bear_fury","Cornered Fury","atk_low",2,"Deal +2 at 35% HP or below.")]
		"joren":return [row("street_scrapper","Street Scrapper","atk_period",2,"Every third round deals +2.")]
		"alric":return [row("smith_endurance","Smith’s Endurance","def_first",3,"First damaging hit reduced by 3.")]
		"militia_guard":return [row("militia_training","Militia Training","def_first",2,"First damaging hit reduced by 2.")]
		"militia_captain":return [row("captain_orders","Captain’s Orders","native",0,"Existing formation protects the guard."),row("veteran_parry","Veteran Parry","def_first",3,"First damaging hit reduced by 3.")]
		"cliffside_wyvern":return [
			row("wyvern_dive","Wyvern Dive","native",0,"A telegraphed dive exposes it when grounded."),
			row("wyvern_scales","Wyvern Scales","def_first",5,"First damaging hit reduced by 5."),
			row("wyvern_rage","Wounded Wyvern","atk_low",3,"Deal +3 when below 35% HP.")]
		"infernal_devotee":return [row("soul_feast","Soul Feast","native",0,"His telegraphed feast drains HP; brace to break it."),
			row("demon_fervor","Demonic Fervor","atk_period",2,"Every third round deals +2."),
			row("demon_hide","Infernal Hide","def_first",4,"First damaging attack reduced by 4.")]
		"tavia_valoryn","tavia_guest":return [
			row("duelist_stance","Vanguard Stance","native",0,"Marked defensive stance and telegraphed red-flame technique."),
			row("vanguard_training","Vanguard Training","def_first",4,"First damaging hit reduced by 4."),
			row("dragon_rhythm","Dragon Rhythm","atk_period",2,"Every third round deals +2.")]
		"false_vanguard_commander":return [
			row("formation","False Vanguard","native",0,"Outlaws shield their commander while the formation holds."),
			row("desperate_order","Desperate Orders","atk_low",3,"Deal +3 below 35% HP."),
			row("stolen_armor","Stolen Armor","def_first",3,"First damaging hit reduced by 3.")]
		"false_vanguard_outlaw":return [row("formation_support","Formation Support","native",0,"Follows the commander's mark; fights in formation."),row("stolen_armor","Stolen Armor","def_first",2,"First hit reduced by 2.")]
		"household_wyvern","infernal_devotee_ally":return player_profile(id)
		_:return [row("watchful","Watchful","def_first",1,"First damaging hit reduced by 1.")]

static func profile(unit:Dictionary,enemy:=false)->Array:
	var id:=str(unit.get("id",""))
	if bool(unit.get("full_power",false)) and id in LEADS:id+="_full_power"
	return enemy_profile(id) if enemy else player_profile(id,str(unit.get("inherited_power","")))

static func slots(unit:Dictionary,enemy:=false)->Array:
	var result:=profile(unit,enemy).duplicate(true)
	while result.size()<SLOT_COUNT:result.append({})
	return result.slice(0,SLOT_COUNT)

static func _spent(unit:Dictionary,id:String)->bool:
	return bool(_dict(unit.get("passive_spent",{})).get(id,false))

static func _spend(unit:Dictionary,id:String)->void:
	var used:=_dict(unit.get("passive_spent",{}));used[id]=true;unit["passive_spent"]=used

static func _announce(unit:Dictionary,a:Dictionary,detail:String,notes:Array)->void:
	var text:="%s • %s: %s" % [str(unit.get("name","Fighter")),a.name,detail]
	if not notes.has(text):notes.append(text)

static func _low(unit:Dictionary,a:Dictionary)->bool:
	return float(unit.get("hp",1))/maxf(1.0,float(unit.get("max_hp",1)))<=float(a.threshold)

static func attack(unit:Dictionary,amount:int,round_number:int,move_id:String,enemy:bool,notes:Array)->int:
	if amount<=0:return amount
	var total:=amount
	for a in profile(unit,enemy):
		var trigger:=str(a.trigger)
		var extra:=0
		match trigger:
			"atk_ice":
				if move_id.begins_with("black_ice"):extra=int(a.value)
			"atk_first":
				if not _spent(unit,str(a.id)):extra=int(a.value);_spend(unit,str(a.id))
			"atk_low":
				if _low(unit,a):extra=int(a.value)
			"atk_period":
				if round_number%maxi(1,int(a.period))==0:extra=int(a.value)
			"atk_ramp":extra=mini(int(a.cap),maxi(0,round_number-1)*int(a.value))
		if enemy and extra>0:extra=maxi(1,roundi(extra*float(unit.get("passive_damage_scale",1.0))))
		if extra>0:
			total+=extra;_announce(unit,a,"+%d damage" % extra,notes)
	return total

static func defend(unit:Dictionary,amount:int,round_number:int,guarding:bool,enemy:bool,notes:Array)->int:
	if amount<=0:return amount
	var total:=amount
	for a in profile(unit,enemy):
		var trigger:=str(a.trigger)
		var reduce:=0
		if trigger=="def_first" and not _spent(unit,str(a.id)):
			reduce=int(a.value);_spend(unit,str(a.id))
		elif trigger=="def_guard" and guarding:reduce=int(a.value)
		if enemy and reduce>0:reduce=maxi(1,roundi(reduce*float(unit.get("passive_defense_scale",1.0))))
		if reduce>0:
			var actual:=mini(reduce,total-1)
			if actual>0:total-=actual;_announce(unit,a,"−%d damage" % actual,notes)
	return total

static func heal_power(unit:Dictionary,amount:int,enemy:bool,notes:Array)->int:
	if amount<=0:return amount
	for a in profile(unit,enemy):
		if str(a.trigger)=="heal_plus":
			amount+=int(a.value);_announce(unit,a,"+%d healing" % int(a.value),notes)
	return amount

# Only call after a surviving direct hit; never during ember/poison ticks,
# passive regeneration, a switch or the start of a new round.
static func recover(unit:Dictionary,enemy:bool,notes:Array)->int:
	var hp:=int(unit.get("hp",0));var maximum:=int(unit.get("max_hp",1))
	if hp<=0 or hp>=maximum:return hp
	for a in profile(unit,enemy):
		if a.trigger=="heal_low_once" and _low(unit,a) and not _spent(unit,str(a.id)):
			_spend(unit,str(a.id))
			var restored:=mini(maximum-hp,maxi(1,roundi(float(maximum)*int(a.value)/100.0)))
			hp+=restored;_announce(unit,a,"+%d HP" % restored,notes)
			unit["hp"]=hp
	return hp
