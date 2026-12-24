extends RefCounted
## Berserker never plans around statuses; he alternates strikes and telegraphed force.
const ID := "mordred"
const HEAVY_HIT := 45
const DEFENSE := .80
const PLAYER_DEFENSE := .72
const WAVE := "clarent_crimson_cataclysm"
const SPELLS := [
	{"id":"clarent_crush","name":"Clarent Crush","scope":"single","power":1.30,"fx":"smash","hint":"Heavy single strike • guard or cover"},
	{"id":"berserker_cleave","name":"Berserker Cleave","scope":"all","power":.66,"fx":"cleave","hint":"Sweeping blade • all allies"},
	{"id":"crimson_charge","name":"Crimson Charge","scope":"none","power":0.0,"fx":"charge","hint":"Mordred gathers power • attack while he charges"},
	{"id":WAVE,"name":"Clarent: Crimson Cataclysm","scope":"adjacent","power":1.85,"fx":"crimson","hint":"Devastating wave • main target + 20% adjacent splash"}
]
static func record()->Dictionary:
	return {"id":"mordred_boss_practice","boss_profile":ID,"label":"Berserker Mordred • Boss Practice","enemy":"Mordred","enemy_sprite":"mordred_berserker","enemy_action_sprite":"mordred_berserker_attack","enemy_windup_sprite":"mordred_berserker_windup","enemy_hp":174,"enemy_attack":13,"location":"ch17_ruined_city"}
static func spell(round_number:int)->Dictionary:
	return SPELLS[posmod(maxi(1,round_number)-1,SPELLS.size())]
static func heavy(amount:int)->bool:
	return amount>=HEAVY_HIT
