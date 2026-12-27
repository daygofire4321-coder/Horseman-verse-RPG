extends SceneTree
const T:=preload("res://scripts/blades/techniques.gd")
const C:=preload("res://scripts/core/content_store.gd")
const X:=preload("res://scripts/core/cross_battle.gd")
const R:=preload("res://scripts/core/shared_roster.gd")
const L:=preload("res://scripts/core/save_store.gd")
const B:=preload("res://scripts/blades/blades_save.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var love:=L.new_save()
	var blades:=B.initial()
	love.campaigns["love_beyond"]={"opening_parts_completed":17,"arc1_story_flags":{"azazel_roster_unlocked":true,"azrael_roster_unlocked":true,"secret_michael":true,"secret_uriel":true,"bounty_devotee_recruited":true},"wyvern_companion":{"adopted":true,"feeds":14,"name":"Bramble"}}
	blades.checkpoint="chapter26_complete"
	blades.flags={"chapter26_complete":true,"blades_epilogue_seen":true}
	blades.tremor_binder={"recruited":true}
	var roster:=R.catalog(love,blades)
	var ids:Array=[]
	for r in R.unlocked_rows(roster):ids.append(r.id)
	check(ids.size()==27,"All roster entries available in fixture")
	var b:=X.new()
	check(b.configure(love,blades,["love/haniel","blades/clover_dragon","blades/calysta_jacket"]),"Mixed configure")
	check(b.fighters.size()==3,"Three fighters")
	var before:=var_to_str([love,blades])
	var n:=0
	for id in ids:
		check(b.configure(love,blades,[id]),"Configure "+id)
		for u in b.fighters.values():
			check(not u.moves.is_empty() and u.hp>0,"Valid combat sheet "+id)
	# A range of mixed teams and all modes; report the deterministic measured
	# win rate, not a claim humans and endgame variants have identical stats.
	var stats:Dictionary={}
	for mode in X.MODES:
		var wins:=0;var rounds:=0
		for i in ids.size():
			var team:Array=[ids[i],ids[(i+9)%ids.size()],ids[(i+18)%ids.size()]]
			for stage in X.STAGES.size():
				b=X.new()
				check(b.configure(love,blades,team,mode,stage),"Configure simulation")
				_autoplay(b)
				check(not b.outcome.is_empty(),"Finite encounter")
				if b.outcome=="victory":wins+=1
				n+=1;rounds+=b.round_number
		stats[mode]={"wins":wins,"total":ids.size()*X.STAGES.size(),"mean_rounds":float(rounds)/(ids.size()*X.STAGES.size())}
	# Level-6 comparison against the same encounter, with the same support anchors.
	var equal:Dictionary={}
	for id in ids:
		var team:Array=[id]
		for anchor in ["love/alric","love/haniel","blades/calysta_jacket"]:
			if anchor not in team and team.size()<3:team.append(anchor)
		b=X.new()
		check(b.configure(love,blades,team,"hard",1,true,true,6),"Equal level")
		_autoplay(b)
		var turns:=maxi(1,int(b.actions[id]))
		equal[id]={"outcome":b.outcome,"damage_per_turn":snappedf(float(b.damage_totals[id])/turns,.1),"healing":b.heal_totals[id],"damage_prevented":b.blocked_totals[id]}
	print("EQUAL LEVEL 6 HARD: ",JSON.stringify(equal))
	# Bond/guard/turn gating checks are independent from the battle AI.
	b=X.new();check(b.configure(love,blades,["love/asmodeus","love/haniel","blades/clover_dragon"],"normal",2),"Mixed Bond fixture")
	var bond:Dictionary=b.bonds[0];bond.gauge=100
	var first:=str(b.actor().key)
	check(first=="love/haniel" or first=="blades/clover_dragon","Speed ordering")
	if first=="blades/clover_dragon":b.perform("cross_guard")
	check(b.bond_ready(bond),"Exact two partners' turns available")
	var other:=str(bond.partners[0]) if b.actor().key==bond.partners[1] else str(bond.partners[1])
	check(b.perform("bond:"+str(bond.id),null),"Bond resolves against all foes")
	check(not b.ready.has(other) or b.round_number>1,"Both partner turns consumed")
	check(bond.used and int(bond.gauge)==0,"Once-per-battle Love Bond and gauge")
	b=X.new();check(b.configure(love,blades,["blades/clover_dragon","love/alric"],"normal",2),"Mode fixture")
	var who:Dictionary=b.fighters["blades/clover_dragon"]
	who.gauge=100
	check(b.can_activate() and b.perform("activate"),"Activate consumes turn")
	check(int(who.active)==2 and int(who.gauge)==0,"Two-turn mode")
	check(not b.perform("activate"),"Cannot activate a different actor")
	b.perform("cross_guard")
	check(int(who.active)==2,"Activation does not consume empowered duration")
	# Fully trained and bound companion fixtures, across every fighter who
	# receives a training tree. Source save data continues to be read-only.
	var veteran_love:=love.duplicate(true)
	var veteran_blades:=blades.duplicate(true)
	veteran_blades["training"]={}
	for who_id in T.PATHS:
		veteran_blades.training[who_id]={"learned":T.PATHS[who_id].map(func(m):return m.id),"points":0,"last_day":0}
	veteran_blades.tremor_binder.companion="tremor_manticore"
	veteran_love.campaigns.love_beyond["training"]={}
	for who_id in C.read_dictionary("res://data/training/love_beyond.json").get("paths",{}):
		var learned:Array=C.read_dictionary("res://data/training/love_beyond.json").paths[who_id].map(func(m):return m.id)
		veteran_love.campaigns.love_beyond.training[who_id]={"learned":learned}
	var veteran_before:=var_to_str([veteran_love,veteran_blades])
	var tested_moves:=0
	for id in ids:
		b=X.new()
		check(b.configure(veteran_love,veteran_blades,[id,"love/haniel"] if id!="love/haniel" else [id,"blades/clover_dragon"],"normal",2),"Veteran fixture")
		var u:Dictionary=b.fighters[id]
		var learned:Array=u.moves.duplicate(true)
		for m in learned:
			b=X.new()
			b.configure(veteran_love,veteran_blades,[id,"love/haniel"] if id!="love/haniel" else [id,"blades/clover_dragon"],"normal",2)
			u=b.fighters[id]
			b.ready.erase(id);b.ready.push_front(id)
			if m.form=="blade":u.active=2
			if m.kind=="heal":
				var friend:Variant=b.team[1];b.fighters[friend].hp-=20
			var target:Variant=b.team[1] if m.kind=="heal" else 0
			check(b.perform(str(m.id),target),"Execute "+id+" / "+str(m.id))
			tested_moves+=1
			if int(m.cooldown)>0:check(int(u.cooldowns.get(m.id,0))>b.round_number,"Cooldown set "+str(m.id))
	check(var_to_str([veteran_love,veteran_blades])==veteran_before,"Veteran data unchanged")
	print("EXECUTED ",tested_moves," individual learned/base moves.")
	var sprite_count:=0
	for id in ids:
		b=X.new();check(b.configure(love,blades,[id]),"Roster asset fixture")
		var u:Dictionary=b.fighters[id]
		check(ResourceLoader.exists(preload("res://scripts/core/cross_battle_roster.gd").sprite(u),"Texture2D"),"Sprite available "+id)
		sprite_count+=1
	check(sprite_count==27,"All roster assets checked")
	check(var_to_str([love,blades])==before,"Campaign input immutable")
	print("CROSS BATTLE ",n," configs ",stats," failures ",failures)
	quit(1 if failures else 0)

func _autoplay(b:X)->void:
	var steps:=0
	while b.outcome.is_empty() and steps<125:
		var actor:=b.actor()
		check(not actor.is_empty(),"Living actor ready")
		if actor.is_empty():break
		var taken:=false
		for bond in b.bonds:
			if b.bond_ready(bond):
				taken=b.perform("bond:"+str(bond.id),b.enemy_slots()[0]);break
		if not taken and b.can_activate():taken=b.perform("activate")
		if not taken:
			var best:Dictionary={};var score:=-1.0;var target:Variant=b.enemy_slots()[0]
			for m in b.moves():
				if not b.reason(m).is_empty():continue
				var kind:=str(m.kind)
				var s:=float(m.power)
				var t:Variant=b.enemy_slots()[0]
				if kind=="heal":
					t=b.living()[0]
					for k in b.living():
						if float(b.fighters[k].hp)/b.fighters[k].max_hp<float(b.fighters[t].hp)/b.fighters[t].max_hp:t=k
					s=mini(int(m.power),int(b.fighters[t].max_hp)-int(b.fighters[t].hp))*1.30
				elif kind=="guard":s=1.0
				elif kind in ["command","observe","ward"]:s=6.0
				else:
					if m.get("all_enemies",false):s*=b.enemy_slots().size()
					s+=float(m.get("scorch",0))+float(m.get("splash",0))*.5
					if actor.active>0 and m.has("active_power"):s=float(m.active_power)
				if s>score:best=m;score=s;target=t
			taken=b.perform(str(best.id),target)
		check(taken,"Legal action accepted")
		if not taken:break
		steps+=1
