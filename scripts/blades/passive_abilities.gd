extends RefCounted
## Three fixed innate slots per combatant. Definitions are shared by every
## Blades battle model; only this encounter-local runtime consumes triggers.
## Native mechanical traits describe existing authored behavior without
## applying the same modifier twice.
const T:=preload("res://scripts/blades/techniques.gd")
const SLOT_COUNT:=3
const ENEMY:="enemy"

static func ability_row(id:String,title:String,trigger:String,value:int,description:String,threshold:=.35,period:=3)->Dictionary:
	return {"id":id,"name":title,"trigger":trigger,"value":value,"description":description,"threshold":threshold,"period":period}

static func player_slots(who:String)->Array:
	match who:
		"clover":
			return [ability_row("street_instinct","Street Instinct","def_first",2,"Reduce the first damaging counter in each battle by 2."),
				ability_row("scrappy","Cornered Fighter","atk_low",2,"Deal +2 damage with ordinary moves below 35% HP.")]
		"calysta":
			return [ability_row("heroic_resolve","Heroic Resolve","def_guard",1,"Reduce direct damage by 1 while guarding."),
				ability_row("cali_ward","Cali’s Protection","native",0,"Excalibur’s Blade Mode supplies its existing protective ward.")]
		T.DRAGON:
			return [ability_row("dragon_hide","Dragon Scales","def_first",3,"Reduce the first damaging hit of each battle by 3."),
				ability_row("dragon_ferocity","Draconic Ferocity","atk_low",3,"Deal +3 move damage below 35% HP."),
				ability_row("gram_instinct","Gram’s Instinct","atk_active",1,"Deal +1 damage with ordinary moves while Blade Mode is active.")]
		T.JACKET:
			return [ability_row("guardian","Stand With Me","def_cover",2,"Take 2 less direct damage while intercepting an ally’s hit."),
				ability_row("heroic_flame","Cali’s Flame","atk_active",1,"Deal +1 move damage while Blade Mode is active."),
				ability_row("cali_ward","Cali’s Protection","native",0,"Excalibur’s Blade Mode supplies its existing protective ward.")]
		T.VYRDEN:
			return [ability_row("fae_focus","Fae Discipline","def_guard",1,"Take 1 less direct damage when guarding."),
				ability_row("swarm_rhythm","Butterfly Convergence","atk_period",2,"Deal +2 damage with moves every third turn."),
				ability_row("white_manifestation","White Manifestation","native",0,"White Butterfly mode empowers his magic for two turns.")]
		"tremor_binder":
			return [ability_row("binder_link","Companion Link","native",0,"The creature shares the Binder’s turn and health; the Binder has no direct attack or Blade Mode."),
				ability_row("patient_observer","Patient Observer","native",0,"Observe and weaken an eligible creature before spending one of two binding tags."),
				ability_row("steady_heart","Steady Heart","def_guard",2,"Take 2 less direct damage while bracing.")]
		T.CHAMP:
			return [ability_row("invisible","Vanishing Instinct","def_first",4,"Her invisibility reduces the first incoming damaging hit by 4."),
				ability_row("six_paw","Six-Paw Momentum","atk_always",3,"Deal +3 damage with every ordinary damaging move."),
				ability_row("companion","Loyal Companion","def_cover",3,"Take 3 less damage while covering an ally.")]
		T.CORRUPTED:
			return [ability_row("fury","Fafnir’s Wrath","atk_low",6,"Deal +6 damage below 35% HP."),
				ability_row("obsidian_hide","Obsidian Hide","def_heavy",3,"Reduce direct hits of at least 30 damage by 3.",.35,30),
				ability_row("unbound_form","Unbound Dragon","native",0,"Full corruption is permanent; no Blade or Bond gauge.")]
		T.EXCALIBUR:
			return [ability_row("excalibur_aegis","Excalibur’s Aegis","native",0,"Full Excalibur Bond grants its existing 35% reduction."),
				ability_row("unyielding","Unyielding Courage","heal_low_once",8,"Once per battle, heal 8% max HP when surviving a hit at 25% HP or below.",.25),
				ability_row("radiant_resolve","Radiant Resolve","atk_low",4,"Deal +4 move damage below 35% HP.")]
		T.STAFFLESS:
			return [ability_row("fae_sanctuary","Butterfly Sanctuary","def_guard",2,"Take 2 less direct damage when using a defensive move."),
				ability_row("magic_resolve","Pure Resolve","atk_low",5,"Deal +5 move damage below 35% HP."),
				ability_row("unbound_fae","Unbound White Magic","native",0,"White Butterflies remain manifested; no Blade or Bond gauge.")]
		T.MORDRED:
			return [ability_row("fafnir_armor","Fafnir’s Armor","native",0,"First heavy hit of at least 45 damage is nullified; helmet breaks."),
				ability_row("berserker_hide","Berserker’s Endurance","native",0,"Existing armor reduces incoming damage by 28%."),
				ability_row("relentless","Relentless Fury","atk_low",5,"Deal +5 move damage below 35% HP.")]
		T.ARTHUR:
			return [ability_row("royal_guard","Royal Guard","def_guard",3,"Reduce guarded damage by 3."),ability_row("royal_resolve","Royal Resolve","atk_low",4,"Deal +4 move damage below 35% HP."),ability_row("peaceful_king","Disciplined Opening","def_first",4,"Reduce the first damaging counter by 4.")]
		T.MERLIN:
			return [ability_row("master_seal","Master of Seals","atk_period",5,"Every third turn deals +5 damage."),ability_row("fae_mastery","Fae Mastery","def_guard",3,"Reduce guarded hits by 3."),ability_row("magical_insight","Magical Insight","atk_first",4,"First damaging move deals +4.")]
		T.MORGAN:
			return [ability_row("dark_focus","Dark Focus","atk_period",5,"Every third turn deals +5 damage."),ability_row("witch_ward","Witch's Ward","def_first",5,"Reduce first damaging counter by 5."),ability_row("witch_last","Condensed Malice","atk_low",4,"Deal +4 damage below 35% HP.")]
		T.KNIGHT_MORDRED:
			return [ability_row("knight_resolve","Mordred's Resolve","atk_low",5,"Deal +5 damage below 35% HP."),ability_row("knight_pressure","Relentless Pressure","atk_period",3,"Every third turn deals +3 damage."),ability_row("lessons","Arthur’s Lessons","def_guard",2,"Reduce guarded damage by 2.")]
		"arthur":
			return [ability_row("king_resolve","King’s Resolve","atk_low",2,"Deal +2 move damage below 35% HP."),
				ability_row("clarent_rhythm","Clarent’s Rhythm","native",0,"Golden waves alternate with precise sword strikes in the memory duel.")]
		_:return [ability_row("steady","Steady Footing","def_first",1,"Reduce the first damaging hit by 1.")]

# Enemy slots are keyed by the real encounter sprite; named bosses and
# playable incarnations intentionally have different profiles.
static func enemy_slots(record:Dictionary)->Array:
	var key:=str(record.get("enemy_sprite",""))
	var name:=str(record.get("enemy",""))
	if bool(record.get("secret_first_clash",false)):
		return [ability_row("black_breath","Black Flame Breath","native",0,"His mouth glows crimson before every heavy fireball. Guard or use Cali’s Guidance."),ability_row("scaled_claw","Draconic Claw","def_first",2,"The first damaging hit is softened by 2.")]
	if name in ["Training echo","Training dummy","Practice dummy"]:
		return [ability_row("training","Practice Target","native",0,"Retaliates predictably to let you test your techniques.")]
	match str(record.get("vault_profile","")):
		"secret_vyrden_duel":return [ability_row("black_butterfly_ward","Black Butterfly Ward","native",0,"The ward reduces incoming damage by 35% on its announced round."),ability_row("blink_reflex","Blink Reflex","def_first",3,"First damaging hit reduced by 3.")]
		"folklore_baobhan_sith":return [ability_row("compelling_waltz","Compelling Waltz","native",0,"Unbraced marked hits enchant the next round, reducing outgoing damage. Broken Rhythm exposes the fairy."),ability_row("crimson_step","Crimson Step","native",0,"Unguarded drain heals from a limited 8% reserve. Guard to deny it.")]
		"folklore_afanc":return [ability_row("river_dam","River Dam","native",0,"The dam cushions damage during its construction. The collapse exposes the Afanc."),ability_row("flood_strength","Flood Strength","atk_low",2,"Deal +2 direct damage at 35% HP or below.")]
		"investigation_midnight_express":return [ability_row("last_departure","Last Departure","native",0,"Alternates between marked charges, whistle and braking. Braking leaves an opening."),ability_row("ticket_guard","Spectral Ticket","def_first",3,"First damaging hit reduced by 3.")]
		"investigation_forgotten_knight":return [ability_row("oathguard","Oathguard","native",0,"Oathguard softens hits and counters once; strike when its stance breaks."),ability_row("ancient_plate","Ancient Plate","def_first",4,"First damaging hit reduced by 4.")]
		"investigation_mirror_thief":return [ability_row("mirror_rhythm","Stolen Reflections","native",0,"Mimics the trio's abilities; the ward shatters below half health."),ability_row("reflection_opening","Borrowed Strike","atk_first",2,"First damaging attack deals +2.")]
		"investigation_lantern_keeper":return [ability_row("wandering_light","Wandering Light","native",0,"Unguarded marked hits prevent covering allies next round. Attack in the dimming window."),ability_row("flickering_veil","Flickering Veil","def_first",3,"First damaging hit reduced by 3.")]
		"investigation_drowned_bell":return [ability_row("dread_toll","Dread Toll","native",0,"Alternates charged area tolls and marked undertow. Below half health the toll intensifies."),ability_row("last_echo","Last Echo","atk_low",1,"Deal +1 damage below 35% HP.")]
		"investigation_doppelganger":return [ability_row("false_dragon","False Dragon","native",0,"A counterfeit Clover’s feint weakens the next round unless braced or protected by True Reflection. Its disguise breaks below half HP."),ability_row("false_guard","Borrowed Reflexes","def_first",3,"First damaging hit reduced by 3.")]
		"investigation_clover_duel":return [ability_row("true_dragon","True Dragon","native",0,"The real Clover uses genuine draconic claw, wing guard and breath in a controlled, nonlethal duel."),ability_row("duel_resolve","Draconic Resolve","atk_low",1,"Deal +1 damage below 35% HP.")]
		"gnome_scouts":return [ability_row("swift_thief","Swift Thief","atk_first",2,"First direct attack deals +2."),ability_row("stolen_charm","Stolen Charm","native",0,"An unguarded marked hit suppresses equipment and weakens the next move for one round.")]
		"gnome_wardens":return [ability_row("armored_ward","Armored Ward","native",0,"Warded rounds soften incoming moves; use the recovery window."),ability_row("plate_first","Gilded Plate","def_first",4,"First damaging hit reduced by 4.")]
		"gnome_vanguard":return [ability_row("unstable_ward","Unstable Enchantment","native",0,"Alternates between protected rounds and exposed misfires.")]
		"mimic_first","mimic_second":return [ability_row("false_treasure","False Treasure","native",0,"Uninspected surprise bite; false treasure counters the first attacker."),ability_row("adhesive","Adhesive Grip","native",0,"Unbraced victims cannot cover allies for the next round.")]
		"gilded_poltergeist":return [ability_row("gilded_helm","Gilded Helm","native",0,"Intact Helm reduces core damage until destroyed."),ability_row("restless_blade","Restless Blade","native",0,"Intact Blade boosts attacks and counters core strikes."),ability_row("hoarded_amulet","Hoarded Amulet","native",0,"Intact Amulet heals core from one bounded reserve.")]
	match key:
		"first_bound":
			return [ability_row("living_seal","Living Seal","native",0,"Cannot be slain; weaken and observe it, protect the Binder in phase three and use the final seal."),
				ability_row("rune_shell","Rune Shell","def_first",5,"Reduce the first damaging blow by 5. Phase one softens the first hit every round; brace against phase two Rune Break to expose the sigil."),
				ability_row("unbound_resolve","Unbound Resolve","atk_low",3,"At 35% health or below, direct strikes deal +3 damage.")]
		"adventure_hoodie":
			return [ability_row("cheap_shot","Cheap Shot","atk_first",1,"First damaging hit deals +1 damage.")]
		"adventure_brawler":
			return [ability_row("haymaker","Haymaker","atk_period",2,"Every third turn, direct hits deal +2 damage.")]
		"adventure_rival":
			return [ability_row("read_motion","Read the Motion","def_first",3,"First incoming attack deals 3 less damage.")]
		"adventure_lookout":
			return [ability_row("quickstep","Quickstep","def_first",2,"Avoid 2 damage from the first successful attack.")]
		"adventure_gang":
			return [ability_row("gang_pressure","Gang Pressure","atk_period",2,"Every third turn, the gang’s attack deals +2 damage.")]
		"adventure_trespasser":
			return [ability_row("desperation","Desperation","atk_low",2,"Deal +2 damage below 35% HP.")]
		"ch06_shadow_swordsman":
			return [ability_row("shadow_cloak","Shadow Cloak","def_first",4,"First damaging blow deals 4 less damage."),
				ability_row("shadow_hunger","Shadow Hunger","atk_low",2,"Deals +2 damage below 35% HP.")]
		"ch08_black_knight":
			return [ability_row("black_plate","Black Plate","def_first",5,"First attack is reduced by 5."),
				ability_row("black_knight_charge","Relentless Pursuit","atk_period",2,"Every third turn deals +2 damage."),
				ability_row("death_throes","Last Stand","atk_low",2,"Deal +2 damage below 35% HP.")]
		"ch12_warehouse_criminal":
			return [ability_row("surround","Surrounded","atk_first",3,"First counter deals +3 damage."),
				ability_row("numbers","Strength in Numbers","atk_period",2,"Every third turn, direct hits deal +2 damage.")]
		"ch18_champ":
			return [ability_row("wild_invisibility","Wampus Invisibility","def_first",5,"First damaging strike deals 5 less damage."),
				ability_row("wild_pounce","Wild Pounce","atk_period",2,"Every third turn deals +2 damage.")]
		"ch14_hydra":
			return [ability_row("hydra_regen","Regenerating Necks","native",0,"Regenerates defenses unless both allies attack; only the joint finisher can end the fight."),
				ability_row("many_heads","Many-Headed Fury","atk_period",2,"Every third round, the emerald inferno deals +2 direct damage."),
				ability_row("hydra_last","Lerna’s Defiance","atk_low",3,"When defenses fall below 35%, direct attacks deal +3 damage.")]
		"ch22_morgan":
			return [ability_row("dark_magic","Black Witch","native",0,"Her existing spells weaken, expose or poison opponents; brace to resist."),
				ability_row("morgan_spike","Condensed Malice","atk_period",2,"Every third round or exchange, direct spell damage increases by 2."),
				ability_row("morgan_ward","Royal Ward","def_first",6,"First damaging blow is reduced by 6.")]
		"ch17_mordred","mordred_berserker","mordred_berserker_unmasked":
			var armor:=ability_row("boss_armor","Fafnir’s Armor","native",0,"A heavy blow can shatter the helmet while nullifying that hit.")
			if key=="mordred_berserker_unmasked" or key=="ch17_mordred":armor=ability_row("berserker_will","Berserker’s Will","def_first",5,"The first damaging attack is reduced by 5.")
			return [armor,ability_row("boss_berserk","Berserker Rage","atk_period",4,"Every fourth exchange or round, direct damage increases by 4.",.35,4),
				ability_row("boss_fury","Crimson Fury","atk_low",3,"When below 35% HP, direct hits deal +3 damage.")]
		"tremor_tarasque":
			return [ability_row("shell","Armored Shell","native",0,"Braced shell reduces damage; exposed belly is vulnerable."),
				ability_row("living_bulwark","Living Bulwark","def_first",8,"First damaging attack is reduced by 8."),
				ability_row("stampede","Mountain Stampede","atk_period",3,"Every third round, direct attacks deal +3 damage.")]
		"tremor_basilisk":
			return [ability_row("deadly_stare","Deadly Stare","atk_period",2,"Every second round, direct attacks deal +2 damage.",.35,2),
				ability_row("scales","Venomous Scales","def_first",4,"First damaging attack is reduced by 4.")]
		"tremor_cockatrice":
			return [ability_row("plumage","Startled Plumage","def_first",4,"First damaging attack is reduced by 4."),
				ability_row("fright","Panic Peck","atk_low",2,"Deal +2 damage below 35% HP.")]
		"tremor_amphisbaena":
			return [ability_row("two_heads","Two-Headed Assault","atk_period",2,"Every second round, both heads build pressure: +2 damage.",.35,2)]
		"tremor_manticore":
			return [ability_row("tail","Thorned Tail","atk_first",3,"First attack deals +3 damage."),
				ability_row("hunter","Cornered Hunter","atk_low",3,"Deal +3 damage below 35% HP.")]
		"tremor_chimera":
			return [ability_row("three_heads","Three-Headed Fury","atk_period",3,"Every third round deals +3 damage."),
				ability_row("hide","Composite Hide","def_first",5,"First attack deals 5 less damage."),
				ability_row("wildfire","Wildfire","atk_low",3,"Deal +3 damage below 35% HP.")]
		"tremor_kelpie":
			return [ability_row("water_form","Water Form","def_first",4,"First incoming blow is reduced by 4."),
				ability_row("lure","Treacherous Current","atk_period",2,"Every third round deals +2 damage.")]
		"tremor_nuckelavee":
			return [ability_row("blight","Blighted Breath","atk_period",3,"Every third round deals +3 damage."),
				ability_row("dread","Dread Presence","atk_first",2,"First attack deals +2 damage."),
				ability_row("sea_skin","Sea-Born Endurance","def_low",3,"Reduce direct hits by 3 below 35% HP.")]
		"tremor_redcap":
			return [ability_row("redcap_fury","Bloodied Fury","atk_low",3,"Deal +3 damage below 35% HP.")]
		"tremor_kappa":
			return [ability_row("kappa_shell","Shell Guard","def_first",5,"First hit deals 5 less damage.")]
		"tremor_tengu":
			return [ability_row("mountain_wind","Mountain Wind","atk_period",2,"Every third round deals +2 damage."),
				ability_row("tengu_reflex","Swift Reflexes","def_first",3,"First hit deals 3 less damage.")]
		"tremor_anzu":
			return [ability_row("storm","Storm Wings","atk_period",3,"Every third round deals +3 damage."),
				ability_row("leonine","Leonine Ferocity","atk_low",3,"Deal +3 damage below 35% HP."),
				ability_row("feathers","Storm Plumage","def_first",5,"First hit deals 5 less damage.")]
		"tremor_ahuizotl":
			return [ability_row("tail_grasp","Grasping Tail","atk_period",2,"Every second round deals +2 damage.",.35,2)]
		"tremor_leucrocota":
			return [ability_row("mimic","Mimic’s Ambush","atk_first",3,"First attack deals +3 damage."),
				ability_row("jaws","Powerful Jaws","atk_low",2,"Deal +2 damage below 35% HP.")]
		"tremor_bonnacon":
			return [ability_row("escape","Defensive Burst","atk_low",3,"Deal +3 damage below 35% HP.")]
		"tremor_bunyip":
			return [ability_row("mud","Muddy Hide","def_low",3,"Direct hits are reduced by 3 below 35% HP."),
				ability_row("ambush","Pool Ambush","atk_first",2,"First attack deals +2 damage.")]
		"tremor_griffin":return [ability_row("gold_guard","Hoard Guardian","def_first",3,"First hit deals 3 less damage.")]
		"tremor_hippocampus":return [ability_row("swim","Sea-Born","def_first",2,"First hit deals 2 less damage.")]
		"tremor_sphinx":return [ability_row("riddle","Mindful Guardian","def_first",3,"First hit deals 3 less damage.")]
		"tremor_puca":return [ability_row("shape","Shapeshifter","def_first",3,"First hit deals 3 less damage.")]
		"tremor_catsith","tremor_nekomata":return [ability_row("cat_step","Feline Grace","def_first",3,"First hit deals 3 less damage.")]
		"tremor_selkie":return [ability_row("seal_skin","Sea Skin","def_first",2,"First hit deals 2 less damage.")]
		"tremor_brownie":return [ability_row("shy","Shy Spirit","def_first",2,"First hit deals 2 less damage.")]
		"tremor_wisp":return [ability_row("wisp_glow","Flickering Light","def_first",3,"First hit deals 3 less damage.")]
		"tremor_kitsune":return [ability_row("illusion","Fox Illusion","def_first",4,"First hit deals 4 less damage.")]
		"tremor_tanuki":return [ability_row("disguise","Disguise","def_first",3,"First hit deals 3 less damage.")]
		"tremor_baku":return [ability_row("dream","Dream Veil","def_first",3,"First hit deals 3 less damage.")]
		"tremor_qilin":return [ability_row("gentle","Auspicious Presence","def_first",3,"First hit deals 3 less damage.")]
		"tremor_simurgh":return [ability_row("wisdom","Ancient Wisdom","def_first",4,"First hit deals 4 less damage.")]
		"tremor_makara":return [ability_row("water_guard","Water Guardian","def_first",4,"First hit deals 4 less damage.")]
		_:return [ability_row("watchful","Watchful","def_first",1,"First attack deals 1 less damage.")]

# Relic equipment is separate from the three innate slots. A validated
# encounter-local copy cannot grant extra turns or mutate the campaign.
var gear_profiles:Dictionary={}
var gear_suppressed:Dictionary={}
var profiles:Dictionary={}
var spent:Dictionary={}
var events:Array[String]=[]
var difficulty:="normal"

func configure(players:Array,record:Dictionary,mode:="normal")->void:
	profiles.clear();gear_profiles.clear();gear_suppressed.clear();spent.clear();events.clear();difficulty=mode
	for who in players:profiles[str(who)]=player_slots(str(who))
	profiles[ENEMY]=enemy_slots(record)

func equip(who:String,items:Array)->void:
	if who==ENEMY or not profiles.has(who):return
	var rows:Array=[]
	var seen:Dictionary={}
	var limits:={"def_first":5,"def_guard":2,"def_low":2,"def_heavy":3,"heal_low_once":5,"atk_first":4,"atk_period":3,"atk_low":3,"atk_active":1,"heal_plus":2,"guard_heal":5,"def_cover":2,"def_active":1,"def_healthy":2,"def_period":3,"atk_healthy":2,"atk_normal":1,"resist_deception":1}
	for item in items:
		if not item is Dictionary:continue
		var slot:=str(item.get("slot",""))
		var trigger:=str(item.get("effect",""))
		var id:=str(item.get("id",""))
		if not slot in ["ward","relic"] or seen.has(slot) or not limits.has(trigger) or id.is_empty():continue
		if trigger=="resist_deception" and (slot!="ward" or id not in ["doppelgangers_mirror","silver_dance_brooch"]):continue
		var cap:=6 if id=="afanc_riverstone" and trigger=="guard_heal" else int(limits[trigger])
		var value:=clampi(int(item.get("value",0)),0,cap)
		if value<=0:continue
		var threshold:=.25 if trigger=="heal_low_once" else (.75 if trigger in ["atk_healthy","def_healthy"] else .35)
		var period:=30 if trigger=="def_heavy" else clampi(int(item.get("period",3)),3,4)
		rows.append(ability_row("gear_"+id,str(item.get("name",id)),trigger,value,str(item.get("description","Optional equipment")),threshold,period))
		seen[slot]=true
	gear_profiles[who]=rows

func suppress_gear(who:String,until_round:int)->void:
	gear_suppressed[who]=until_round

func _combat_rows(who:String,turn:int)->Array:
	var base:Array=profiles.get(who,[]).duplicate()
	if int(gear_suppressed.get(who,0))<turn:base.append_array(gear_profiles.get(who,[]))
	return base

# Call only once a defined deceptive status would actually take effect; this
# never alters damage, unrelated debuffs, or an encounter's action selection.
func resist_deception(who:String,turn:int=1)->bool:
	if who==ENEMY or int(gear_suppressed.get(who,0))>=turn:return false
	for row in gear_profiles.get(who,[]):
		if row.trigger!="resist_deception":continue
		var key:=who+":"+str(row.id)
		if spent.has(key):continue
		spent[key]=true
		_announce(who,row,"Enchantment resisted" if row.id=="gear_silver_dance_brooch" else "True Reflection prevented deception")
		return true
	return false

func bonus_healing(who:String,amount:int,turn:int)->int:
	if amount<=0:return amount
	for row in _combat_rows(who,turn):
		if row.trigger=="heal_plus":
			amount+=int(row.value);_announce(who,row,"+%d healing" % int(row.value))
	return amount

func cover_healing(who:String,hp:int,max_hp:int,turn:int)->int:
	if hp<=0 or hp>=max_hp:return hp
	for row in _combat_rows(who,turn):
		if row.trigger=="guard_heal" and not spent.has(who+":"+str(row.id)):
			var extra:=mini(max_hp-hp,int(row.value))
			hp+=extra;_announce(who,row,"+%d HP after cover" % extra)
			spent[who+":"+str(row.id)]=true
	return hp

func begin_action()->void:
	events.clear()

func slots(who:String)->Array:
	var result:Array=profiles.get(who,[]).duplicate(true)
	while result.size()<SLOT_COUNT:result.append({})
	return result.slice(0,SLOT_COUNT)

static func context(hp:int,max_hp:int,turn:int,active:=false,guarding:=false,covering:=false,bond:=false)->Dictionary:
	return {"hp":hp,"max_hp":max_hp,"turn":turn,"active":active,"guarding":guarding,"covering":covering,"bond":bond}

func _value(who:String,a:Dictionary)->int:
	# The baseline description is Normal. Base enemy stats already grow with difficulty.
	# Story softens extra enemy effects; never double-scale or scale player passives.
	var multiplier:=1.0
	if who==ENEMY:multiplier=float({"story":.60,"normal":1.0,"hard":1.0,"nightmare":1.0}.get(difficulty,1.0))
	return maxi(1,roundi(float(a.value)*multiplier))

func _qualifies(who:String,a:Dictionary,ctx:Dictionary,amount:int)->bool:
	var trigger:=str(a.trigger)
	var low:=float(ctx.get("hp",1))/maxf(1.0,float(ctx.get("max_hp",1)))<=float(a.threshold)
	if trigger.begins_with("atk_") and bool(ctx.get("bond",false)):return false
	match trigger:
		"atk_first","def_first","heal_low_once":
			if spent.has(who+":"+str(a.id)):return false
			return low if trigger=="heal_low_once" else amount>0
		"atk_low","def_low":return low
		"atk_always":return true
		"atk_active","def_active":return bool(ctx.get("active",false))
		"atk_normal":return not bool(ctx.get("active",false))
		"atk_healthy","def_healthy":return float(ctx.get("hp",1))/maxf(1.0,float(ctx.get("max_hp",1)))>=float(a.threshold)
		"def_period":return int(ctx.get("turn",1))%maxi(1,int(a.period))==0
		"atk_period":return int(ctx.get("turn",1))%maxi(1,int(a.period))==0
		"def_guard":return bool(ctx.get("guarding",false))
		"def_cover":return bool(ctx.get("covering",false))
		"def_heavy":return amount>=int(a.period)
		_:return false

func _announce(who:String,a:Dictionary,change:String)->void:
	var text:="%s: %s" % [a.name,change]
	if text not in events:events.append(text)
	if str(a.trigger) in ["atk_first","def_first","heal_low_once"]:spent[who+":"+str(a.id)]=true

func attack(who:String,amount:int,ctx:Dictionary)->int:
	if amount<=0:return amount
	var result:=amount
	for a in _combat_rows(who,int(ctx.get("turn",1))):
		if str(a.trigger).begins_with("atk_") and _qualifies(who,a,ctx,amount):
			var extra:=_value(who,a)
			result+=extra;_announce(who,a,"+%d damage" % extra)
	return result

func defend(who:String,amount:int,ctx:Dictionary)->int:
	if amount<=0:return amount
	var result:=amount
	for a in _combat_rows(who,int(ctx.get("turn",1))):
		if str(a.trigger).begins_with("def_") and _qualifies(who,a,ctx,amount):
			var reduction:=mini(result-1,_value(who,a))
			if reduction>0:
				result-=reduction;_announce(who,a,"−%d damage" % reduction)
			elif str(a.trigger)=="def_first":spent[who+":"+str(a.id)]=true
	return result

## Healing is at most once per encounter, only if alive after a direct hit.
## It never revives, alters poison ticks, or fills any gauge.
func recover(who:String,hp:int,max_hp:int,turn:int)->int:
	if hp<=0 or hp>=max_hp:return hp
	var ctx:=context(hp,max_hp,turn)
	for a in _combat_rows(who,turn):
		if a.trigger=="heal_low_once" and _qualifies(who,a,ctx,1):
			var heal:=mini(max_hp-hp,maxi(1,roundi(float(max_hp)*float(_value(who,a))/100.0)))
			hp+=heal;_announce(who,a,"+%d HP" % heal)
	return hp

func feedback()->String:
	return " • ".join(events)
