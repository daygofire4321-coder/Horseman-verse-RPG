extends RefCounted
## Authored meal definitions. One shared-day meal; damage bonus never exceeds two.
const GROUPS:=["Garden dishes","Hunter meals","Fire-roasted sides","Fruit desserts","Drinks & coolers","Fish dishes"]
const MEALS:Dictionary={
 "root_stew": {
  "name": "Root Stew",
  "group": "Pantry basics",
  "style": "soup",
  "ingredients": {},
  "cost": 2,
  "relief": 55,
  "bonus": 1,
  "stage": 0,
  "cuts": 6,
  "season": [
   1,
   2,
   1
  ],
  "heat": [
   44,
   64
  ],
  "stirs": 6,
  "color": "#a26634",
  "description": "A simple hearty stew from the shared pantry.",
  "cold": false,
  "protein": false
 },
 "hearty_roast": {
  "name": "Hearty Roast",
  "group": "Pantry basics",
  "style": "roast",
  "ingredients": {},
  "cost": 3,
  "relief": 80,
  "bonus": 2,
  "stage": 5,
  "cuts": 8,
  "season": [
   2,
   1,
   2
  ],
  "heat": [
   58,
   78
  ],
  "stirs": 8,
  "color": "#8e4933",
  "description": "A filling roast using ordinary food.",
  "cold": false,
  "protein": false
 },
 "coconut_taro_stew": {
  "name": "Coconut & Taro Stew",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "taro": 2,
   "coconut": 1,
   "lemongrass": 1
  },
  "cost": 1,
  "relief": 65,
  "bonus": 1,
  "stage": 4,
  "cuts": 6,
  "season": [
   1,
   2,
   1
  ],
  "heat": [
   43,
   63
  ],
  "stirs": 6,
  "color": "#e1c58e",
  "description": "Creamy coconut broth, mellow taro and fragrant lemongrass.",
  "cold": false,
  "protein": false
 },
 "ginger_root_soup": {
  "name": "Ginger Sweet Potato Soup",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "sweet_potato": 2,
   "ginger": 1
  },
  "cost": 1,
  "relief": 59,
  "bonus": 1,
  "stage": 0,
  "cuts": 6,
  "season": [
   1,
   2,
   0
  ],
  "heat": [
   44,
   64
  ],
  "stirs": 6,
  "color": "#c98149",
  "description": "A warming, golden soup of sweet roots and ginger.",
  "cold": false,
  "protein": false
 },
 "turmeric_roots": {
  "name": "Golden Turmeric Roots",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "sweet_potato": 1,
   "taro": 1,
   "turmeric": 1
  },
  "cost": 1,
  "relief": 63,
  "bonus": 1,
  "stage": 2,
  "cuts": 6,
  "season": [
   1,
   1,
   2
  ],
  "heat": [
   48,
   68
  ],
  "stirs": 6,
  "color": "#d2a036",
  "description": "Soft roots cooked with fragrant golden turmeric.",
  "cold": false,
  "protein": false
 },
 "lemongrass_broth": {
  "name": "Lemongrass Root Broth",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "taro": 1,
   "lemongrass": 2,
   "ginger": 1
  },
  "cost": 1,
  "relief": 58,
  "bonus": 1,
  "stage": 0,
  "cuts": 6,
  "season": [
   1,
   3,
   0
  ],
  "heat": [
   39,
   59
  ],
  "stirs": 5,
  "color": "#bba878",
  "description": "Light citrus-scented broth with chunks of taro.",
  "cold": false,
  "protein": false
 },
 "plantain_curry": {
  "name": "Plantain Coconut Curry",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "plantain": 2,
   "coconut": 1,
   "turmeric": 1
  },
  "cost": 2,
  "relief": 75,
  "bonus": 2,
  "stage": 4,
  "cuts": 8,
  "season": [
   2,
   1,
   2
  ],
  "heat": [
   50,
   70
  ],
  "stirs": 7,
  "color": "#dbad55",
  "description": "Rich spiced plantains simmered in coconut.",
  "cold": false,
  "protein": false
 },
 "breadfruit_pot": {
  "name": "Peppered Breadfruit Pot",
  "group": "Garden dishes",
  "style": "soup",
  "ingredients": {
   "breadfruit": 2,
   "black_pepper": 1,
   "ginger": 1
  },
  "cost": 1,
  "relief": 69,
  "bonus": 1,
  "stage": 5,
  "cuts": 8,
  "season": [
   2,
   1,
   2
  ],
  "heat": [
   50,
   70
  ],
  "stirs": 7,
  "color": "#b28e57",
  "description": "Starchy breadfruit makes a comforting peppered stew.",
  "cold": false,
  "protein": false
 },
 "pepper_boar": {
  "name": "Pepper-Crusted Boar",
  "group": "Hunter meals",
  "style": "roast",
  "ingredients": {
   "black_pepper": 2,
   "plantain": 1
  },
  "cost": 3,
  "relief": 83,
  "bonus": 2,
  "stage": 3,
  "cuts": 8,
  "season": [
   2,
   1,
   3
  ],
  "heat": [
   66,
   86
  ],
  "stirs": 8,
  "color": "#9d5433",
  "description": "Game roast with a pepper crust and golden plantain wedges.",
  "cold": false,
  "protein": true
 },
 "ginger_game": {
  "name": "Ginger-Glazed Game",
  "group": "Hunter meals",
  "style": "roast",
  "ingredients": {
   "ginger": 2,
   "mango": 1
  },
  "cost": 3,
  "relief": 82,
  "bonus": 2,
  "stage": 4,
  "cuts": 8,
  "season": [
   1,
   2,
   2
  ],
  "heat": [
   60,
   80
  ],
  "stirs": 8,
  "color": "#b16c3e",
  "description": "Tender roasted game brushed with a sweet ginger and mango glaze.",
  "cold": false,
  "protein": true
 },
 "pineapple_game": {
  "name": "Pineapple Game Skillet",
  "group": "Hunter meals",
  "style": "grill",
  "ingredients": {
   "pineapple": 1,
   "ginger": 1,
   "black_pepper": 1
  },
  "cost": 3,
  "relief": 80,
  "bonus": 2,
  "stage": 3,
  "cuts": 8,
  "season": [
   1,
   1,
   2
  ],
  "heat": [
   65,
   85
  ],
  "stirs": 7,
  "color": "#bd743f",
  "description": "Sweet pineapple caramelizes around savory pieces of game.",
  "cold": false,
  "protein": true
 },
 "coconut_game": {
  "name": "Coconut & Herb Game Stew",
  "group": "Hunter meals",
  "style": "soup",
  "ingredients": {
   "coconut": 1,
   "lemongrass": 1,
   "taro": 1
  },
  "cost": 3,
  "relief": 84,
  "bonus": 2,
  "stage": 4,
  "cuts": 8,
  "season": [
   2,
   2,
   1
  ],
  "heat": [
   48,
   68
  ],
  "stirs": 8,
  "color": "#d2b98b",
  "description": "A rich coconut stew with game and roots.",
  "cold": false,
  "protein": true
 },
 "turmeric_hunter": {
  "name": "Golden Hunter’s Pot",
  "group": "Hunter meals",
  "style": "soup",
  "ingredients": {
   "turmeric": 1,
   "sweet_potato": 1,
   "black_pepper": 1
  },
  "cost": 2,
  "relief": 72,
  "bonus": 1,
  "stage": 3,
  "cuts": 8,
  "season": [
   1,
   1,
   2
  ],
  "heat": [
   52,
   72
  ],
  "stirs": 7,
  "color": "#c78f39",
  "description": "A peppery golden broth filled with meat and sweet potatoes.",
  "cold": false,
  "protein": true
 },
 "papaya_game": {
  "name": "Papaya-Tenderized Roast",
  "group": "Hunter meals",
  "style": "roast",
  "ingredients": {
   "papaya": 1,
   "ginger": 1,
   "black_pepper": 1
  },
  "cost": 3,
  "relief": 85,
  "bonus": 2,
  "stage": 5,
  "cuts": 8,
  "season": [
   2,
   1,
   2
  ],
  "heat": [
   60,
   80
  ],
  "stirs": 8,
  "color": "#a95f42",
  "description": "Papaya and spices complement a substantial game roast.",
  "cold": false,
  "protein": true
 },
 "fire_breadfruit": {
  "name": "Hellfire Breadfruit",
  "group": "Fire-roasted sides",
  "style": "grill",
  "ingredients": {
   "breadfruit": 2,
   "lemongrass": 1
  },
  "cost": 1,
  "relief": 68,
  "bonus": 1,
  "stage": 5,
  "cuts": 6,
  "season": [
   1,
   2,
   0
  ],
  "heat": [
   66,
   86
  ],
  "stirs": 6,
  "color": "#b68e4d",
  "description": "Breadfruit slices toasted over controlled hellfire.",
  "cold": false,
  "protein": false
 },
 "plantain_skewers": {
  "name": "Golden Plantain Skewers",
  "group": "Fire-roasted sides",
  "style": "grill",
  "ingredients": {
   "plantain": 2,
   "turmeric": 1
  },
  "cost": 1,
  "relief": 60,
  "bonus": 1,
  "stage": 3,
  "cuts": 6,
  "season": [
   1,
   1,
   1
  ],
  "heat": [
   63,
   83
  ],
  "stirs": 6,
  "color": "#ddb256",
  "description": "Charred, golden plantain skewers with turmeric.",
  "cold": false,
  "protein": false
 },
 "fire_pineapple": {
  "name": "Hellfire Pineapple",
  "group": "Fire-roasted sides",
  "style": "grill",
  "ingredients": {
   "pineapple": 2,
   "ginger": 1
  },
  "cost": 1,
  "relief": 54,
  "bonus": 1,
  "stage": 2,
  "cuts": 6,
  "season": [
   0,
   1,
   2
  ],
  "heat": [
   68,
   88
  ],
  "stirs": 6,
  "color": "#d89d40",
  "description": "Caramelized pineapple with a little warming ginger.",
  "cold": false,
  "protein": false
 },
 "root_skewers": {
  "name": "Peppered Root Skewers",
  "group": "Fire-roasted sides",
  "style": "grill",
  "ingredients": {
   "taro": 1,
   "sweet_potato": 1,
   "black_pepper": 1
  },
  "cost": 1,
  "relief": 64,
  "bonus": 1,
  "stage": 3,
  "cuts": 8,
  "season": [
   2,
   1,
   2
  ],
  "heat": [
   64,
   84
  ],
  "stirs": 7,
  "color": "#bf8b47",
  "description": "Grilled taro and sweet potato finished with pepper.",
  "cold": false,
  "protein": false
 },
 "mango_sorbet": {
  "name": "Black-Ice Mango Sorbet",
  "group": "Fruit desserts",
  "style": "chilled",
  "ingredients": {
   "mango": 2,
   "coconut": 1
  },
  "cost": 1,
  "relief": 58,
  "bonus": 1,
  "stage": 5,
  "cuts": 6,
  "season": [
   2,
   1,
   0
  ],
  "heat": [
   6,
   26
  ],
  "stirs": 6,
  "color": "#edb54c",
  "description": "Asmodeus chills mango and coconut into a smooth frozen treat.",
  "cold": true,
  "protein": false
 },
 "coconut_root_pudding": {
  "name": "Coconut Root Pudding",
  "group": "Fruit desserts",
  "style": "dessert",
  "ingredients": {
   "sweet_potato": 2,
   "coconut": 1,
   "turmeric": 1
  },
  "cost": 1,
  "relief": 64,
  "bonus": 1,
  "stage": 4,
  "cuts": 8,
  "season": [
   2,
   1,
   1
  ],
  "heat": [
   40,
   60
  ],
  "stirs": 6,
  "color": "#e1c48b",
  "description": "Creamy sweet-potato pudding tinted with turmeric.",
  "cold": false,
  "protein": false
 },
 "papaya_cream": {
  "name": "Papaya Coconut Cream",
  "group": "Fruit desserts",
  "style": "chilled",
  "ingredients": {
   "papaya": 2,
   "coconut": 1
  },
  "cost": 1,
  "relief": 55,
  "bonus": 1,
  "stage": 5,
  "cuts": 6,
  "season": [
   2,
   2,
   0
  ],
  "heat": [
   10,
   30
  ],
  "stirs": 5,
  "color": "#ebaa65",
  "description": "Silky papaya and coconut cream, served perfectly cool.",
  "cold": true,
  "protein": false
 },
 "fruit_cup": {
  "name": "Guava & Pineapple Cup",
  "group": "Fruit desserts",
  "style": "chilled",
  "ingredients": {
   "guava": 1,
   "pineapple": 1
  },
  "cost": 1,
  "relief": 50,
  "bonus": 1,
  "stage": 4,
  "cuts": 6,
  "season": [
   1,
   1,
   2
  ],
  "heat": [
   15,
   35
  ],
  "stirs": 5,
  "color": "#aed16c",
  "description": "Fresh tropical fruit, gently chilled.",
  "cold": true,
  "protein": false
 },
 "ginger_tea": {
  "name": "Lemongrass Ginger Tea",
  "group": "Drinks & coolers",
  "style": "tea",
  "ingredients": {
   "lemongrass": 1,
   "ginger": 1
  },
  "cost": 1,
  "relief": 40,
  "bonus": 0,
  "stage": 0,
  "cuts": 4,
  "season": [
   1,
   2,
   0
  ],
  "heat": [
   50,
   70
  ],
  "stirs": 4,
  "color": "#c7b36c",
  "description": "A calming fragrant tea for a light evening.",
  "cold": false,
  "protein": false
 },
 "coconut_cooler": {
  "name": "Coconut Papaya Cooler",
  "group": "Drinks & coolers",
  "style": "cooler",
  "ingredients": {
   "coconut": 1,
   "papaya": 1
  },
  "cost": 1,
  "relief": 48,
  "bonus": 1,
  "stage": 5,
  "cuts": 4,
  "season": [
   2,
   1,
   0
  ],
  "heat": [
   8,
   28
  ],
  "stirs": 5,
  "color": "#f5c581",
  "description": "Cold coconut cream blended with ripe papaya.",
  "cold": true,
  "protein": false
 },
 "mango_guava_crush": {
  "name": "Mango Guava Crush",
  "group": "Drinks & coolers",
  "style": "cooler",
  "ingredients": {
   "mango": 1,
   "guava": 1
  },
  "cost": 1,
  "relief": 47,
  "bonus": 1,
  "stage": 4,
  "cuts": 4,
  "season": [
   2,
   0,
   1
  ],
  "heat": [
   10,
   30
  ],
  "stirs": 5,
  "color": "#e5b455",
  "description": "A refreshing golden-green fruit drink.",
  "cold": true,
  "protein": false
 },
 "pineapple_ice": {
  "name": "Pineapple Ginger Ice",
  "group": "Drinks & coolers",
  "style": "cooler",
  "ingredients": {
   "pineapple": 1,
   "ginger": 1
  },
  "cost": 1,
  "relief": 45,
  "bonus": 1,
  "stage": 2,
  "cuts": 4,
  "season": [
   1,
   1,
   2
  ],
  "heat": [
   4,
   24
  ],
  "stirs": 5,
  "color": "#e3cf71",
  "description": "Pineapple and ginger crushed over Asmodeus’s black ice.",
  "cold": true,
  "protein": false
 },
 "ginger_trout": {
  "name":"Ginger River Trout","group":"Fish dishes","style":"grill","ingredients":{"ginger":1},"fish":"river_trout",
  "cost":1,"relief":65,"bonus":1,"stage":0,"cuts":6,"season":[1,2,1],"heat":[54,74],"stirs":6,"color":"#daaf78","description":"River trout scented with fresh ginger.","cold":false,"protein":true
 },
 "coconut_tilapia": {
  "name":"Coconut Tilapia","group":"Fish dishes","style":"soup","ingredients":{"coconut":1,"lemongrass":1},"fish":"tilapia",
  "cost":1,"relief":75,"bonus":2,"stage":4,"cuts":6,"season":[1,2,1],"heat":[44,64],"stirs":6,"color":"#eddbb1","description":"Gentle coconut broth and fresh pond fish.","cold":false,"protein":true
 },
 "pepper_snapper": {
  "name":"Peppered Crimson Snapper","group":"Fish dishes","style":"roast","ingredients":{"black_pepper":1},"fish":"snapper",
  "cost":1,"relief":80,"bonus":2,"stage":3,"cuts":8,"season":[2,1,2],"heat":[58,78],"stirs":7,"color":"#d27252","description":"A fragrant, crisp-skinned coastal catch.","cold":false,"protein":true
 }
}

## Meal category is the actual effect. The original two meals retain their
## existing damage bonus; no category adds a second buff or changes quality.
static func benefit(id:String)->Dictionary:
	var m:Dictionary=MEALS.get(id,{})
	if m.is_empty():return {"kind":"","value":0}
	match str(m.group):
		"Pantry basics","Hunter meals":return {"kind":"attack","value":clampi(int(m.bonus),0,2)}
		"Garden dishes","Fish dishes":return {"kind":"defense","value":clampi(int(m.bonus),1,2)}
		"Fire-roasted sides":return {"kind":"speed","value":2 if id in ["fire_breadfruit","root_skewers"] else 1}
		"Fruit desserts":return {"kind":"heal","value":12 if id in ["mango_sorbet","papaya_cream"] else 8}
		"Drinks & coolers":return {"kind":"resistance","value":25}
	return {"kind":"","value":0}

static func label(id:String)->String:
	var e:=benefit(id);var n:=int(e.value)
	match str(e.kind):
		"attack":return "+%d damage in optional fights" % n
		"defense":return "−%d incoming damage in optional fights" % n
		"speed":return "+%d speed in optional party fights" % n
		"heal":return "Restore %d HP to each conscious lead once" % n
		"resistance":return "%d%% less Slow in optional fights" % n
	return "No combat effect"
