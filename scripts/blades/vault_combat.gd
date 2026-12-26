extends RefCounted
## Vault telegraphs are an encounter-local extension to Trio Battle. They do
## not create extra party slots, extra turns or new saved combat currencies.
const INVESTIGATIONS:=["investigation_midnight_express","investigation_forgotten_knight","investigation_mirror_thief","investigation_lantern_keeper","investigation_drowned_bell"]
const MYSTERY:=["investigation_doppelganger","investigation_clover_duel"]
const FOLKLORE:=["folklore_baobhan_sith","folklore_afanc"]
const PROFILES:=["gnome_scouts","mimic_first","gnome_wardens","mimic_second","gnome_vanguard","gilded_poltergeist"]+INVESTIGATIONS+MYSTERY+FOLKLORE+["secret_vyrden_duel"]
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
		"secret_vyrden_duel":
			if beat==0:return spell("vyrden_ward","Butterfly Ward","none",0.0,"inv_vyrden","Ward slows incoming damage; prepare together")
			if beat==1:return spell("vyrden_blink","Blink Strike","single",1.38,"inv_vyrden","Protect the marked ally from the teleporting mage")
			return spell("vyrden_swarm","Black Butterfly Swarm","all",.80,"inv_vyrden","Brace together against the nonlethal swarm")
		"folklore_baobhan_sith":
			if beat==0:return spell("fae_charm","Compelling Waltz","single",.90 if phase==1 else 1.12,"inv_dance","Brace or become enchanted: next-round damage reduced")
			if beat==1:return spell("fae_drain","Crimson Step","single",1.24 if phase==1 else 1.42,"inv_dance","Guard the marked ally to prevent health drain")
			return spell("fae_open","Broken Rhythm","none",0.0,"inv_dance","The rhythm breaks; attack the exposed fairy")
		"folklore_afanc":
			if beat==0:return spell("afanc_dam","Dam Builder","none",0.0,"inv_afanc","The dam cushions attacks; water gathers behind it")
			if beat==1:return spell("afanc_wave","Flood Surge","all",.72 if phase==1 else .90,"inv_afanc","Brace together against the released water")
			return spell("afanc_lash","Tail Sweep","single",1.38 if phase==1 else 1.54,"inv_afanc","Protect the marked ally; the dam has collapsed")
		"investigation_doppelganger":
			if phase==2:
				if beat==0:return spell("doppel_lunge","Unmasked Fury","single",1.40,"inv_doppel","The impostor abandons its pretense; guard")
				if beat==1:return spell("doppel_sweep","Shapeshifter’s Lash","all",.72,"inv_doppel","Brace together")
				return spell("doppel_open","Broken Disguise","none",0.0,"inv_doppel","Unmasked and vulnerable")
			if beat==0:return spell("doppel_feint","False Blade Feint","single",.90 if inspected else 1.18,"inv_doppel","An imitation, not Gram; brace against deception")
			if beat==1:return spell("doppel_guard","Stolen Stance","none",0.0,"inv_doppel","First hit is softened; wait for the opening")
			return spell("doppel_slash","Counterfeit Slash","all",.61 if inspected else .73,"inv_doppel","Superficial blade imitation")
		"investigation_clover_duel":
			if beat==0:return spell("duel_claw","Restrained Claw Dash","single",.78,"inv_duel","Clover pulls his strikes; sparring only")
			if beat==1:return spell("duel_wing","Half-Dragon Wing Guard","none",0.0,"inv_duel","Wing ward softens blows; prepare")
			return spell("duel_breath","Controlled Dragon Breath","all",.50,"inv_duel","Nonlethal training breath; brace")
		"investigation_midnight_express":
			if beat==0:return spell("train_brake","Emergency Brake","none",0.0,"inv_rail","Brake briefly opens the conductor’s defenses")
			if beat==1:return spell("train_charge","Last Departure","single",1.20 if inspected else 1.40,"inv_rail","Guard the marked passenger")
			return spell("train_whistle","Midnight Whistle","all",.61 if inspected else .73,"inv_rail","Brace for the spectral carriage")
		"investigation_forgotten_knight":
			if beat==0:return spell("knight_oath","Oathguard","none",0.0,"inv_knight","Armor softens blows and counters the first attacker; prepare")
			if beat==1:return spell("knight_lunge","Trial of Steel","single",1.40 if inspected else 1.55,"inv_knight","Guard the knight’s challenge")
			return spell("knight_open","Broken Stance","none",0.0,"inv_knight","The knight’s stance is open to extra damage")
		"investigation_mirror_thief":
			if beat==0:return spell("mirror_black","Copied Black Flames","single",1.10 if phase==1 else 1.30,"inv_mirror","Guard the echo of Clover")
			if beat==1:return spell("mirror_gold","Copied Golden Edge","all",.63 if phase==1 else .75,"inv_mirror","Guard the echo of Calysta")
			if phase==1:return spell("mirror_reflect","Copied Fae Ward","none",0.0,"inv_mirror","Mirror counters the first strike; prepare or attack once")
			return spell("mirror_shatter","Shattered Glass","none",0.0,"inv_mirror","The imitation breaks; exposed to extra damage")
		"investigation_lantern_keeper":
			if beat==0:return spell("lantern_snare","Wandering Light","single",.89 if inspected else 1.10,"inv_lantern","Brace or the light roots you next round")
			if beat==1:return spell("lantern_glow","Lantern Flare","all",.57 if inspected else .69,"inv_lantern","Brace for the flare")
			return spell("lantern_dim","Dimming Ember","none",0.0,"inv_lantern","The lantern’s ward falters")
		"investigation_drowned_bell":
			if beat==0:return spell("bell_charge","Rising Tide","none",0.0,"inv_bell","Water gathers; attack before the pulse")
			if beat==1:return spell("bell_toll","Drowned Toll","all",(.66 if phase==1 else .89)-(.08 if inspected else 0.0),"inv_bell","A louder pulse at low HP; brace together")
			return spell("bell_drag","Undertow","single",1.15 if phase==1 else 1.45,"inv_bell","Guard the marked ally against the tide")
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
