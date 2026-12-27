extends RefCounted
## Read-only projection of both native rulesets onto one encounter scale.
## Shared practice never grants XP, currency, equipment or captured creatures.
const R:=preload("res://scripts/core/shared_roster.gd")
const C:=preload("res://scripts/core/content_store.gd")
const P:=preload("res://scripts/core/party_engine.gd")
const F:=preload("res://scripts/core/episode_zero_forms.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const A:=preload("res://scripts/blades/adventures.gd")
const B:=preload("res://scripts/blades/tremor_binder.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const W:=preload("res://scripts/core/wyvern_care.gd")
const LA:=preload("res://scripts/core/love_abilities.gd")
const BA:=preload("res://scripts/blades/passive_abilities.gd")
const LEVEL_CAP:=9
# Crossover-only values. Native story stats and saved progression stay intact.
const BLADE_SPEED:={"clover":22,"calysta":24,T.DRAGON:22,T.JACKET:24,T.VYRDEN:26,T.CHAMP:28,T.BINDER:20,T.CORRUPTED:23,T.EXCALIBUR:25,T.STAFFLESS:28,T.MORDRED:12,T.ARTHUR:21,T.MERLIN:26,T.MORGAN:22,T.KNIGHT_MORDRED:17}
const BLADE_HP:={"clover":98,"calysta":100,T.DRAGON:112,T.JACKET:106,T.VYRDEN:94,T.CHAMP:102,T.BINDER:110}
const MODES:={"clover":"Gram","calysta":"Excalibur",T.DRAGON:"Gram",T.JACKET:"Excalibur",T.VYRDEN:"White Butterflies"}
const FINAL_MULT:={T.CORRUPTED:.67,T.MORDRED:.68,T.MERLIN:.68,T.ARTHUR:.76,T.MORGAN:.75,T.KNIGHT_MORDRED:.76,T.EXCALIBUR:.77,T.STAFFLESS:.78}
const LOVE_MULT:={"alric":1.26,"joren":1.3,"asmodeus":1.02,"haniel":1.0,"azazel":1.09,"azrael":1.04,"infernal_devotee_ally":1.12,"household_wyvern":1.19,"michael":.99,"uriel":1.0,"asmodeus_full_power":.86,"haniel_full_power":.86}

static func _move(raw:Dictionary,source:String,scale:float)->Dictionary:
	var m:=raw.duplicate(true)
	m["kind"]=str(raw.get("kind","damage"))
	m["power"]=maxi(0,roundi(float(raw.get("power",raw.get("damage",0)))*scale))
	m["form"]=str(raw.get("form","any"))
	m["cooldown"]=clampi(int(raw.get("cooldown",0)),0,6)
	m["native_source"]=source
	return m

static func project(love:Dictionary,blades:Dictionary,members:Array,love_valid:=true,blades_valid:=true,benchmark_level:=0)->Dictionary:
	var roster:=R.catalog(love,blades,love_valid,blades_valid)
	if not R.validate_team(roster,members):return {}
	var out:Dictionary={}
	var party:=P.new()
	party.begin(love,C.read_dictionary(R.PARTY_DATA))
	var part:=int(love.get("campaigns",{}).get("love_beyond",{}).get("opening_parts_completed",0))
	for q in members:
		var e:=R.entry(roster,str(q))
		var id:=str(e.native_id)
		var is_love:=str(e.campaign)=="Love Beyond"
		var native_level:=maxi(1,int(e.level))
		var source_level:=clampi(native_level,1,LEVEL_CAP)
		var level:=clampi(benchmark_level,1,LEVEL_CAP) if benchmark_level>0 else source_level
		var u:Dictionary={"key":q,"id":id,"name":e.name,"source":"love" if is_love else "blades","level":level,"portrait":e.portrait,"moves":[],"cooldowns":{},"gauge":0,"active":0,"ward":0,"guard":0.0,"passive_spent":{},"armor":0,"helm":id==T.MORDRED,"equipment":[],"mode":"","damage_scale":1.0}
		if is_love:
			var sheet:=F.sheet(id,part) if F.is_full_power(id) else party.sheet(id,love)
			if sheet.is_empty():return {}
			var base:=C.load_character(id)
			var full:=F.is_full_power(id)
			var base_hp:=int(base.get("max_hp",100)) if not full else int(base.get("max_hp",164))-48
			u.max_hp=clampi(base_hp,84,126)+(level-1)*6
			var equip:Dictionary=sheet.get("equipment_bonuses",{})
			u.max_hp+=clampi(int(equip.get("max_hp",0)),0,15)
			u.speed=clampi(int(sheet.get("speed",20))+level-native_level,12,42)
			u.armor=clampi(roundi((float(sheet.get("defense",20))-(native_level-1)*2-14.0)/5.0),0,5)+clampi(int(sheet.get("damage_reduction",0)),0,5)
			u["attack_bonus"]=clampi(roundi((float(sheet.get("attack",20))-(native_level-1)*2-20.0)/5.0),0,5)
			u["inherited_power"]=str(sheet.get("inherited_power",""))
			u["equipment"]=sheet.get("item_slot_details",[])
			u["full_power"]=full
			for m:Dictionary in sheet.get("battle_moves",sheet.get("moves",[])):
				if not m.is_empty():u.moves.append(_move(m,"love",float(LOVE_MULT.get(id,1.0)) if str(m.get("kind","damage"))=="damage" else 1.0))
		else:
			u.max_hp=(mini(T.finale_base_hp(id),148) if T.is_finale(id) else int(BLADE_HP.get(id,100)))+(level-1)*6
			u.speed=int(BLADE_SPEED.get(id,20))+(level-1)
			u.mode=str(MODES.get(id,""))
			u.equipment=V.equipped(blades,id)
			if id==T.BINDER:
				var companion:=B.companion(blades)
				u["companion"]=companion;u["companion_name"]=str(B.species(companion).get("name","No bound creature"))
				u.moves.append({"id":"binder_observe","name":"Field Observation","kind":"observe","power":0,"cooldown":0,"form":"any"})
				u.moves.append({"id":"binder_command","name":"Steady Command","kind":"command","power":0,"cooldown":2,"form":"any"})
				for m:Dictionary in B.species(companion).get("moves",[]):
					var move:=_move(m,"blades",1.12)
					move.power=roundi(float(m.get("damage",0))*1.12)
					if move.kind in ["guard","ward"]:move.power=0
					u.moves.append(move)
			else:
				var basic:=T.basic_damage(id,false)
				var scale:=float(FINAL_MULT.get(id,.79)) if T.is_finale(id) else (1.24 if id in ["clover","calysta"] else 1.16)
				u.moves.append({"id":"strike","name":"Strike","kind":"damage","power":roundi(basic*scale),"active_power":roundi(T.basic_damage(id,true)*scale),"form":"any","cooldown":0,"charge":25})
				for mid in T.known(blades,id):
					var m:=T.definition(str(mid))
					if not m.is_empty():u.moves.append(_move(m,"blades",scale))
			if id==T.MORDRED:u["native_reduction"]=.28
			elif id==T.EXCALIBUR:u["native_reduction"]=.35
		u.hp=u.max_hp
		u.moves.append({"id":"cross_guard","name":"Guard","kind":"guard","power":0,"form":"any","cooldown":0})
		out[q]=u
	return out

static func bonds(love:Dictionary,blades:Dictionary,roster:Array,members:Array)->Array[Dictionary]:
	var output:Array[Dictionary]=[]
	var labels:=R.compatible_bonds(love,blades,roster,members)
	for row:Dictionary in C.read_dictionary(R.BOND_DATA).get("definitions",[]):
		if not labels.has(str(row.name)):continue
		var b:=row.duplicate(true)
		b.partners=row.partners.map(func(id):return "love/"+str(id))
		b["native_source"]="love";b["gauge"]=0
		output.append(b)
	if labels.has("Guardian of the Heavens"):
		var b:=W.bond_definition(love)
		if not b.is_empty():
			b.partners=["love/haniel","love/household_wyvern"]
			b.companion=false;b.power=38;b.ward=24;b["native_source"]="love";b["gauge"]=0
			output.append(b)
	for key in Trio.PAIRS:
		var row:Dictionary=Trio.PAIRS[key]
		if not labels.has(str(row.name)):continue
		var b:Dictionary={"id":key,"name":row.name,"partners":row.members.map(func(id):return "blades/"+str(id)),"native_source":"blades","power":roundi(float(row.damage)*.72),"target":"single","gauge":0,"art":row.art}
		match key:
			"calysta_vyrden":b["heal_percent"]=10
			"clover_vyrden":b["weaken_percent"]=30
			"trio":b["ward"]=35
			"clover_champ":b["expose_percent"]=15
		output.append(b)
	return output

static func sprite(unit:Dictionary)->String:
	var id:=str(unit.get("id",""))
	if unit.get("source")=="blades":
		if id==T.MORDRED:id="mordred_berserker_player" if unit.get("helm",true) else "mordred_berserker_unmasked_player"
		elif int(unit.get("active",0))>0 and MODES.has(id):id+="_blade"
		return "res://assets/blades/practice/%s.png" % id
	if id in F.FORM_IDS:
		var p:="res://assets/love_beyond/pixel_battles/first_duel/%s_idle.png" % F.base_form(id)
		return p
	var p:="res://assets/love_beyond/pixel_battles/actions/%s_idle_base.png" % id
	if ResourceLoader.exists(p,"Texture2D"):return p
	p="res://assets/love_beyond/pixel_battles/%s.png" % id
	if id=="uriel":p="res://assets/love_beyond/pixel_battles/variants/uriel.png"
	return p if ResourceLoader.exists(p,"Texture2D") else str(unit.get("portrait",""))
