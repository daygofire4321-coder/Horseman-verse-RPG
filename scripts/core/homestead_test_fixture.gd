extends RefCounted
## Temporary developer test fixture. Never save this state to a real slot.
const Save:=preload("res://scripts/core/save_store.gd")
const F:=preload("res://scripts/core/figurines.gd")
const Garden:=preload("res://scripts/core/ingredient_garden.gd")
const Fish:=preload("res://scripts/core/fishing.gd")
static func build()->Dictionary:
	var d:=Save.new_save()
	d.campaigns["love_beyond"]={"opening_parts_completed":17,"economy":{"gold":250},"home_projects":{"stage":6},
		"household_food":{"food":90,"hunger":55},
		"interludes":{"homestead_asmodeus":{"gardening_sessions":8,"hunts":12},"homestead_haniel":{"woodwork_sessions":32}},
		"enemy_intel":{"wild_boar":true,"gray_wolf":true,"forest_lynx":true,"grizzly_bear":true,"cliffside_wyvern":true},
		"field_outcomes":{"cliffside_wyvern":"fight","test_1":"done","test_2":"done","test_3":"done","test_4":"done"},
		"wyvern_companion":{"adopted":true,"quest":"completed","name":"Bramble","feeds":3,"seen":["adoption"]},
		"carpentry":{"owned":{"bookshelf":"wax","table":"wax","display":"wax","stool":"oil"},"placed":{"back":"bookshelf","center":"table","right":"display"}}}
	d=F.build(d)
	var f:=F.read(d)
	f.serial=1
	f.collection=[{"id":1,"name":"Test rabbit","design":f.draft.duplicate(true),"quality":80}]
	F.put(d,f)
	var garden:=Garden.read(d)
	for id in Garden.CROPS:
		garden.seeds[id]=5;garden.produce[id]=8;garden.discovered[id]=true
	garden.compost=8;garden.copper_can=true
	garden.plots={"bed_1":{"id":"taro","growth":2,"water_day":-1,"credited":-1,"mature":false,"fertilized":false},
		"tree_1":{"id":"mango","growth":2,"water_day":-1,"credited":-1,"mature":false,"fertilized":false}}
	Garden.put(d,garden)
	var fish:=Fish.read(d)
	fish.bait=12;fish.rod=1
	for id in Fish.FISH:fish.basket[id]=1;fish.journal[id]=1
	Fish.put(d,fish)
	return d
