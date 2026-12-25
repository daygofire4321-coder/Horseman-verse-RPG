extends RefCounted
## Vault telegraphs are an encounter-local extension to Trio Battle. They do
## not create extra party slots, extra turns or new saved combat currencies.
const PROFILES:=["gnome_scouts","mimic_first","gnome_wardens","mimic_second","gnome_vanguard","gilded_poltergeist"]
const MIMICS:=["mimic_first","mimic_second"]
const BOSS:="gilded_poltergeist"
const COMPONENTS:=["helm","blade","amulet"]

static func spell(id:String,title:String,scope:String,power:float,fx:String,hint:String="")->Dictionary:
	return {"id":id,"name":title,"scope":scope,"power":power,"fx":fx,"hint":hint}

static func components(maximum:int)->Dictionary:
	var result:={}
	for id in COMPONENTS:
		var fraction:=float({"helm":.14,"blade":.16,"amulet":.13}[id])
		var hp:=maxi(1,roundi(float(maximum)*fraction))
		result[id]={"id":id,"name":str({"helm":"Gilded Helm","blade":"Restless Blade","amulet":"Hoarded Amulet"}[id]),"hp":hp,"max_hp":hp}
	return result

static func next(profile:String,round_number:int,phase:int,inspected:bool)->Dictionary:
	var beat:=posmod(round_number-1,3)
	match profile:
		"gnome_scouts": # Thieves: a slash, an announced theft, then a recovery.
			if beat==0:return spell("gnome_rush","Fast Slash","single",1.25,"gnome_rush")
			if beat==1:return spell("stolen_charm","Stolen Charm","single",.95,"stolen_charm","Guard the mark to keep your charm")
			return spell("gnome_recover","Retreating Cut","single",.72,"gnome_recover")
		"gnome_wardens": # The stance is visibly active before the players act.
			if beat==0:return spell("gnome_ward","Armored Ward","none",0.0,"gnome_ward","Ward softens incoming attacks; prepare")
			if beat==1:return spell("armored_strike","Armored Hammer","single",1.35,"armored_strike","Guard the mark")
			return spell("gnome_sweep","Shield Sweep","all",.72,"armored_strike")
		"gnome_vanguard": # A glass-cannon ward alternates with an open misfire.
			if round_number%2==1:return spell("enchanted_wave","Enchanted Ward","all",.75,"enchanted_wave","Enchantment softens damage")
			return spell("enchanted_misfire","Enchantment Misfire","none",0.0,"enchanted_misfire","Gnome exposed; attack now")
		"mimic_first","mimic_second":
			if round_number==1:
				return spell("mimic_bite","Revealed Bite" if inspected else "Surprise Bite","single",.85 if inspected else 1.55,"mimic_bite","The inspected creature loses its ambush" if inspected else "Guard the ambush")
			if beat==1:return spell("mimic_grip","Adhesive Grip","single",1.05 if profile=="mimic_first" else 1.15,"mimic_grip","Guard or be rooted next round")
			if beat==2:return spell("mimic_lure","False Treasure","none",0.0,"mimic_lure","First strike draws a counter; prepare or brace")
			return spell("mimic_bite","Gnashing Bite","single",1.2 if profile=="mimic_first" else 1.35,"mimic_bite")
		BOSS:
			if phase==1:
				if beat==0:return spell("poltergeist_helm","Helm's Malice","single",1.05,"poltergeist_helm","Break the Helm to lower core defense")
				if beat==1:return spell("poltergeist_blade","Restless Blade","all",.68,"poltergeist_blade","Blade empowers attacks and counters core hits")
				return spell("poltergeist_amulet","Amulet's Pulse","none",0.0,"poltergeist_amulet","Break the Amulet to stop bounded healing")
			if phase==2:
				if beat==0:return spell("poltergeist_storm","Gilded Storm","all",.82,"poltergeist_storm","Brace while breaking the remaining relics")
				if beat==1:return spell("poltergeist_blade","Sundering Blade","single",1.3,"poltergeist_blade","Guard the mark")
				return spell("poltergeist_charge","Relics Re-form","none",0.0,"poltergeist_charge","Attack the remaining relics")
			if beat==0:return spell("poltergeist_core","Unbound Core","single",1.35,"poltergeist_core","All relics broken: core exposed")
			if beat==1:return spell("poltergeist_storm","Gilded Desperation","all",.82,"poltergeist_storm","Brace for the final pulse")
			return spell("poltergeist_charge","Core Flicker","none",0.0,"poltergeist_charge","Core defenseless")
	return {}
