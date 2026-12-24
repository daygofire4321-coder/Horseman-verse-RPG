extends RefCounted
## Deterministic, telegraphed boss rotation. This reusable profile is
## independent of the fixed Chapter 22 Vyrden holdout and campaign saves.
const ID := "morgan"
const MIST := "mist"
const NEEDLES := "needles"
const POISON := "poison"
const POISON_DURATION := 3
const POISON_FRACTION := .03
const STATUS_DURATION := 2
const MIST_MULTIPLIER := .75
const NEEDLE_MULTIPLIER := 1.25
const SPELLS := [
	{"id":"black_mist","name":"Black Mist","scope":"all","power":.17,"status":MIST,"fx":"fog","hint":"All allies • damage −25% for 2 rounds; guard resists"},
	{"id":"arcane_bolt","name":"Arcane Bolt","scope":"single","power":1.0,"status":"","fx":"lightning","hint":"Single target • cover or guard"},
	{"id":"blackened_lightning","name":"Blackened Lightning","scope":"all","power":.78,"status":"","fx":"lightning","hint":"All allies • lightning storm; guard"},
	{"id":"needle_prison","name":"Needle Prison","scope":"all","power":.27,"status":NEEDLES,"fx":"needles","hint":"All allies • damage taken +25% for 2 rounds; guard resists"},
	{"id":"lancing_hex","name":"Lancing Hex","scope":"single","power":1.35,"status":"","fx":"needles","hint":"Single target • heavy strike; cover or guard"},
	{"id":"venomous_miasma","name":"Venomous Miasma","scope":"all","power":.48,"status":POISON,"fx":"fog","hint":"All allies • poison 3% max HP for 3 rounds; guard resists"}
]
static func record()->Dictionary:
	return {"id":"morgan_boss_practice","boss_profile":ID,"label":"Morgan La Fey • Boss Practice","enemy":"Morgan La Fey","enemy_sprite":"ch22_morgan","enemy_action_sprite":"ch22_morgan_cast","enemy_windup_sprite":"ch22_morgan_windup","enemy_hp":220,"enemy_attack":13,"location":"ch22_rooftop"}

static func spell(round_number:int)->Dictionary:
	return SPELLS[posmod(maxi(1,round_number)-1,SPELLS.size())]
static func all_targets(round_number:int)->bool:
	return spell(round_number).scope=="all"
static func status_name(id:String)->String:
	return "Mist" if id==MIST else ("Needles" if id==NEEDLES else ("Poison" if id==POISON else ""))
static func description(id:String)->String:
	return "Damage −25%" if id==MIST else ("Damage taken +25%" if id==NEEDLES else ("Lose 3% max HP per round" if id==POISON else ""))
