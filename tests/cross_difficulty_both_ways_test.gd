extends SceneTree
## Two-sided balance: basic spam and deliberate cooldown/support tactics
## at equal levels, with standout late variants and ordinary mixed teams.
const X:=preload("res://scripts/core/cross_battle.gd")
const V:=preload("res://scripts/blades/relic_vault.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const C:=preload("res://scripts/core/content_store.gd")
const L:=preload("res://scripts/core/save_store.gd")
const B:=preload("res://scripts/blades/blades_save.gd")
const TEAMS:={
	"full_offense":["blades/clover_corrupted","blades/vyrden_staffless","love/asmodeus_full_power"],
	"full_tank_heal":["blades/mordred_berserker","blades/calysta_excalibur","love/haniel_full_power"],
	"full_mixed":["blades/clover_corrupted","love/haniel_full_power","blades/calysta_excalibur"],
	"camelot":["blades/camelot_arthur","blades/camelot_merlin","blades/camelot_morgan"],
	"archangels":["love/haniel_full_power","love/michael","love/azrael"],
	"trio":["blades/clover_dragon","blades/calysta_jacket","blades/vyrden"],
	"survival":["love/asmodeus","love/haniel","love/alric"],
	"human_mix":["love/alric","love/joren","blades/calysta"],
	"odd_couple":["blades/clover","love/haniel","blades/champ"],
	"binder":["blades/tremor_binder","love/azazel","blades/calysta_jacket"]
}
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)

func _play(b:X,tactical:bool)->Dictionary:
	var initial:=0
	for u in b.fighters.values():initial+=int(u.max_hp)
	var steps:=0
	while b.outcome.is_empty() and steps<150:
		var u:=b.actor()
		var fired:=false
		if tactical:
			var offered:=b.bonds.duplicate()
			offered.sort_custom(func(a,c):return (1000 if a.id=="trio" else int(a.power))>(1000 if c.id=="trio" else int(c.power)))
			for bond in offered:
				if b.bond_ready(bond):
					fired=b.perform("bond:"+str(bond.id),b.enemy_slots()[0]);break
			if not fired and b.can_activate() and (b.stage!=2 or b.round_number%3==2):fired=b.perform("activate")
			if not fired and b.stage==2 and b.round_number%3!=0 and not b.marks.is_empty():
				var marked:Variant=b.marks.get(0,"")
				if marked!=u.key and b.alive(marked) and float(b.fighters[marked].hp)<float(b.foes[0].power)*1.15 and u.hp>u.max_hp*.55:
					fired=b.perform("cover",marked)
		if not fired:
			var best:Dictionary={};var score:=-1.0
			var target:Variant=b.enemy_slots()[0]
			# Prefer removing a low-HP enemy instead of wasting overkill damage.
			for f in b.enemy_slots():
				if int(b.foes[f].hp)<int(b.foes[target].hp):target=f
			var selected_target:Variant=target
			for m in b.moves():
				if not b.reason(m).is_empty():continue
				var kind:=str(m.kind)
				var value:=float(m.power)
				var pick:Variant=target
				if not tactical:
					if kind=="damage" and value>0 and int(m.cooldown)==0:
						best=m;selected_target=target;break
					if best.is_empty() and kind=="guard":best=m
					continue
				match kind:
					"heal":
						pick=b.living()[0]
						for key in b.living():
							if float(b.fighters[key].hp)/b.fighters[key].max_hp<float(b.fighters[pick].hp)/b.fighters[pick].max_hp:pick=key
						value=mini(int(m.power)+int(u.level)-1,int(b.fighters[pick].max_hp)-int(b.fighters[pick].hp))*1.6
					"guard":
						value=1.0
						if (b.stage==2 and b.round_number%3==0 or u.key in b.marks.values()) and int(u.hp)<int(u.max_hp)*.40:value=32.0 if b.round_number%3==2 else 28.0
					"ward","command":value=14.0
					"observe":value=8.0
					_:
						value+=int(u.level)-1 if value>0 else 0
						if u.active>0 and m.has("active_power"):value=float(m.active_power)+int(u.level)-1
						if bool(m.get("all_enemies",false)):value*=b.enemy_slots().size()
						if b.stage==2 and b.round_number%3==2:value*=.72
						value+=float(m.get("scorch",0))+float(m.get("expose",0))*.75+float(m.get("splash",0))*.7
						value+=float(m.get("weaken_percent",0))*.25
						if float(m.get("counter",1.0))<1.0 and u.key in b.marks.values():value+=12*(1.0-float(m.counter))
				if value>score:best=m;score=value;selected_target=pick
			if best.is_empty():best=b.move("cross_guard")
			fired=b.perform(str(best.id),selected_target)
		if not fired:
			check(false,"Failed action: "+str(u.name));break
		steps+=1
	var remaining:=0;var dead:=0
	for u in b.fighters.values():
		remaining+=int(u.hp)
		if int(u.hp)==0:dead+=1
	return {"won":b.outcome=="victory","rounds":b.round_number,"hp":snappedf(float(remaining)/initial,.001),"ko":dead}

func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var love:=L.new_save()
	var blades:=B.initial()
	love.campaigns["love_beyond"]={"opening_parts_completed":17,"arc1_story_flags":{"azazel_roster_unlocked":true,"azrael_roster_unlocked":true,"secret_michael":true,"secret_uriel":true,"bounty_devotee_recruited":true},"wyvern_companion":{"adopted":true,"feeds":14,"name":"Bramble"},"training":{}}
	blades.checkpoint="chapter26_complete";blades.flags={"chapter26_complete":true,"blades_epilogue_seen":true}
	blades.tremor_binder={"recruited":true,"companion":"tremor_manticore"}
	blades["training"]={}
	for id in T.PATHS:blades.training[id]={"learned":T.PATHS[id].map(func(m):return m.id),"points":0,"last_day":0}
	var love_tree:Dictionary=C.read_dictionary("res://data/training/love_beyond.json").get("paths",{})
	for id in love_tree:love.campaigns.love_beyond.training[id]={"learned":love_tree[id].map(func(m):return m.id)}
	# This is a legally shaped post-bounty/vault fixture; item copies are
	# distinct and compatible. Full-power practice variants have fixed sets.
	love.campaigns.love_beyond["inventory"]={"starter_granted":true,"backpack":{},"slots":{
		"asmodeus":["frostbound_brace","riveted_vest","vanguards_insignia"],
		"haniel":["fletchers_brace","iron_buckler","wyvern_scale_charm"],
		"alric":["counterweight_cap","riveted_vest","iron_charm"],
		"joren":["slingstone_pouch","quilted_coat","wyvern_scale_charm"],
		"azazel":["iron_shortsword","riveted_vest","iron_charm"],
		"azrael":["ashwood_spear","iron_buckler","iron_charm"],
		"michael":["notched_cleaver","riveted_vest","iron_charm"]}}
	blades["relic_vault"]={"accepted":true,"visited":true,"clues":V.CLUES.duplicate(),"mimics":{"mimic_first":true,"mimic_second":true},"wins":V.ENCOUNTERS.duplicate(),"completed":true,"marks":0,"paid_through":0,"owned":["mirror_brooch","blackstone_signet","oak_leaf_ward","sun_medallion","moonstone_guard","silver_hourglass","last_ember","azure_whetstone","silver_aegis","crescent_fang"],"equipped":{
		T.DRAGON:{"ward":"mirror_brooch","relic":"blackstone_signet"},
		T.JACKET:{"ward":"oak_leaf_ward","relic":"sun_medallion"},
		T.VYRDEN:{"ward":"moonstone_guard","relic":"silver_hourglass"},
		T.CHAMP:{"ward":"last_ember","relic":"azure_whetstone"},
		T.BINDER:{"ward":"silver_aegis","relic":"crescent_fang"}}}
	check(V.valid_state(blades),"Valid unique Blades gear fixture")
	var before:=var_to_str([love,blades])
	var results:Array=[]
	for mode in X.MODES:
		for name in TEAMS:
			for stage in X.STAGES.size():
				for tactical in [false,true]:
					var b:=X.new()
					check(b.configure(love,blades,TEAMS[name],mode,stage,true,true,9),"Stress configure "+name)
					var r:=_play(b,tactical)
					r.merge({"mode":mode,"team":name,"stage":stage,"tactical":tactical})
					results.append(r)
	# Protect both ends of the difficulty curve. These broad bands tolerate
	# legitimate tuning while detecting an unwinnable mode or easy Nightmare.
	var nightmare_spam:=0;var nightmare_tactics:=0;var nightmare_boss_spam:=0;var nightmare_boss_tactics:=0;var trivial_bosses:=0;var trivial_nightmare:=0
	var story_tactics:=0;var normal_tactics:=0;var hard_tactics:=0
	var canon_trio:=false;var canon_survival:=false
	for r in results:
		if r.mode=="nightmare" and r.won:
			if r.tactical:
				nightmare_tactics+=1
				if r.hp>=.75 and r.rounds<=4:trivial_nightmare+=1
				if r.stage==2:
					nightmare_boss_tactics+=1
					if r.hp>=.75 and r.rounds<=5:trivial_bosses+=1
					if r.team=="trio":canon_trio=true
					if r.team=="survival":canon_survival=true
			else:
				nightmare_spam+=1
				if r.stage==2:nightmare_boss_spam+=1
		elif r.won and r.tactical:
			match r.mode:
				"story":story_tactics+=1
				"normal":normal_tactics+=1
				"hard":hard_tactics+=1
	check(story_tactics>=29 and normal_tactics>=26 and hard_tactics>=24,"Easier setting win floors")
	check(nightmare_tactics>=22 and nightmare_tactics<=29,"Nightmare remains attainable without universal automatic victory")
	check(nightmare_spam<=16 and nightmare_tactics-nightmare_spam>=8,"Nightmare punishes basic attack spam")
	check(nightmare_boss_spam<=2 and nightmare_boss_tactics>=7,"Boss requires tactics, not just powerful base attacks")
	check(trivial_bosses==0 and trivial_nightmare<=3,"No trivial Nightmare boss and few trivial ordinary fights")
	check(canon_trio and canon_survival,"Both trained native starting casts can win the Nightmare trial")
	print("DIFFICULTY GUARDRAILS: Nightmare tactics %d/30, spam %d/30; boss tactics %d/10, spam %d/10; trivial bosses %d." % [nightmare_tactics,nightmare_spam,nightmare_boss_tactics,nightmare_boss_spam,trivial_bosses])
	check(before==var_to_str([love,blades]),"Campaigns unmodified by benchmark")
	if OS.get_environment("PALEVERSE_BALANCE_VERBOSE")=="1":print("DIFFICULTY_STRESS "+JSON.stringify(results))
	print("TWO-SIDED STRESS %d simulations, %d failures" % [results.size(),failures])
	quit(1 if failures>0 else 0)
