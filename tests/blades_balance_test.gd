extends SceneTree
const A:=preload("res://scripts/blades/adventures.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const O:=preload("res://scripts/blades/blades_opening.gd")
const P:=preload("res://scripts/blades/weapon_practice.gd")
const Save:=preload("res://scripts/blades/blades_save.gd")
const Solver:=preload("res://tests/blades_balance_solver.gd")
const PATHS:=["res://data/blades/opening.json","res://data/blades/chapters_04_06.json","res://data/blades/chapters_07_09.json","res://data/blades/chapters_10_12.json","res://data/blades/chapters_13_14.json","res://data/blades/chapters_15_17.json","res://data/blades/chapters_18.json","res://data/blades/chapter_19.json","res://data/blades/chapter_20.json","res://data/blades/chapter_21.json","res://data/blades/chapter_22.json"]
var failures:=0
func check(ok:bool,note:String):
	if not ok:failures+=1;push_error(note)
func _initialize():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var story_paths:=0;var solo_paths:=0;var trio_paths:=0;var spam_losses:=0;var trio_spam_losses:=0
	# A spent first-hit trigger, low-health damage threshold, and periodic
	# counter are all future-relevant. A replay after restore must be exact.
	var probe:=B.new()
	check(probe.configure({"fighter":"clover","enemy":"Black Knight","enemy_sprite":"ch08_black_knight","enemy_hp":200,"enemy_attack":10}),"State-key probe configures")
	var initial:=Solver.snapshot(probe);var period:=Solver.period_for(probe)
	check(period==3,"Black Knight periodic phase retained")
	probe.act("strike")
	var after:=Solver.snapshot(probe)
	check(not after.spent.is_empty(),"First-hit triggers spent")
	var alternate:=after.duplicate(true);alternate.spent.clear()
	check(Solver.state_key(after,period)!=Solver.state_key(alternate,period),"Spent trigger distinguishes otherwise-identical branches")
	alternate=after.duplicate(true);alternate.hp-=1
	check(Solver.state_key(after,period)!=Solver.state_key(alternate,period),"Exact HP distinguishes low-health passive branches")
	alternate=after.duplicate(true);alternate.turn+=1
	check(Solver.state_key(after,period)!=Solver.state_key(alternate,period),"Periodic phase distinguishes future counters")
	alternate.turn+=period-1
	check(Solver.state_key(after,period)==Solver.state_key(alternate,period),"Equivalent repeating phases merge")
	Solver.restore(probe,initial);probe.act("strike")
	check(Solver.snapshot(probe)==after,"Restore reproduces actions and one-use passives exactly")
	# Derived milestone levels don't double-award XP or damage old saved XP.
	var data:=Save.initial()
	var milestones:Dictionary={"opening_complete":1,"ch07_story":2,"ch09_story":3,"chapter12_complete":4}
	for key in milestones:
		data.checkpoint=key
		check(A.level(data,"clover")==milestones[key] and A.level(data,"calysta")==milestones[key],"No-grind level at "+key)
		check(A.xp(data,"clover")==0 and A.xp(data,"calysta")==0,"No false daily XP")
	data.adventures={"clover":8,"calysta":8}
	check(A.level(data,"clover")==6 and A.level(data,"calysta")==6 and A.xp(data,"clover")==200,"Legacy daily EXP remains additive")
	check(A.level(data,T.DRAGON)==4 and A.level(data,T.JACKET)==4,"Separate current variants fixed join level")
	# Unarmed/empowered strike damage must be consistent in every simulator.
	for who in ["calysta","clover",T.DRAGON,T.JACKET,T.VYRDEN]:
		check(T.basic_damage(who,true)>T.basic_damage(who,false),"Every empowered state improves "+who)
		var p:=P.new(who,[],1);p.active_turns=2
		var old:=p.target_hp;p.act("strike")
		var active_bonus:=1 if who in [T.DRAGON,T.JACKET] else 0
		check(old-p.target_hp==T.basic_damage(who,true)+active_bonus,"Practice matches authored strike with powered innate passives "+who)
		var s:=B.new();s.configure({"fighter":who,"enemy":"Training dummy","enemy_hp":200,"enemy_attack":1,"initial_blade":true})
		s.act("strike");check(s.last_damage==T.basic_damage(who,true)+active_bonus,"Solo matches same strike with powered innate passives "+who)
	for path in PATHS:
		var story:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for section in story.sections:
			for page in section.pages:
				if not page.has("battle"):continue
				var spec:Dictionary=page.battle.duplicate(true)
				var legacy:=Save.initial();legacy.checkpoint=str(page.id)
				spec.player_level=A.level(legacy,spec.fighter)
				if spec.get("initial_blade",false):spec.always_blade=true
				if spec.get("hydra_duet",false):
					spec.ally_fighter=T.JACKET;spec.ally_level=4;spec.known_moves=T.starters(T.DRAGON);spec.ally_moves=T.starters(T.JACKET)
				for mode in B.MODES:
					var b:=B.new();check(b.configure(spec,mode),"Authored encounter configures")
					if b.is_hydra():
						for turn in 50:
							if b.finished():break
							if b.can_bond_finish():b.act("bond")
							elif b.hydra_round%3==0 and b.hydra_actor==T.JACKET:b.act("guard")
							elif b.can_use("half_dragon_inferno"):b.act("half_dragon_inferno")
							elif b.can_use("jacket_golden_slash"):b.act("jacket_golden_slash")
							else:b.act("strike")
					elif spec.outcome=="scripted_loss":
						for i in 20:
							if b.finished():break
							b.act("strike")
						check(b.result=="story_defeat","Canonical loss preserved")
					elif b.is_morgan_duel():
						for i in 6:
							if b.finished():break
							b.act("guard" if i % 2 == 1 else "strike")
						check(b.result=="survived" and b.hp>0 and b.target_hp>0,"Holdout is winnable without killing Morgan")
					else:
						# Every compulsory fight must be passable at its exact
						# no-grind story level without requiring optional training.
						var best:=Solver.best_route(spec,mode)
						check(not best.is_empty(),"Legal no-grind tactical route "+str(spec.id)+" "+mode)
						for action in best.get("path",[]):
							check(not b.act(action).is_empty(),"Authored solver produced legal action")
						if not best.is_empty():
							check(b.hp==int(best.hp) and b.turn==int(best.turns),"Authored solver replay reproduces HP and turn count")
					check(b.success(),"No-grind "+str(spec.id)+" "+mode);story_paths+=1
	for who in ["calysta","clover"]:
		for e in A.catalog(who):
			if e.kind!="combat":continue
			for lv in [1,4,8]:
				for mode in B.MODES:
					var spec:Dictionary=e.battle.duplicate(true);spec.fighter=who;spec.daily_adventure=true;spec.player_level=lv
					var best:=Solver.best_route(spec,mode)
					check(not best.is_empty(),"Legal winning route "+str(e.id)+" "+mode+" Lv"+str(lv))
					var b:=B.new();b.configure(spec,mode)
					for action in best.get("path",[]):b.act(action)
					check(b.success() and b.hp>0 and b.hp==int(best.get("hp",-1)) and b.turn==int(best.get("turns",-1)),"Replay optimal route through actual engine "+str(e.id)+" "+mode+" Lv"+str(lv))
					solo_paths+=1
					if mode=="nightmare" and lv==1:
						b.configure(spec,mode)
						for i in 40:
							if b.finished():break
							b.act("strike")
						if not b.success():spam_losses+=1
	check(spam_losses>=4,"Nightmare solo must punish strike spam for dangerous outings")
	var foes:Array=[]
	for e in A.catalog("tremors"):
		if e.has("battle"):foes.append(e.battle)
	foes.append(O.TARASQUE)
	# Higher levels should improve the same enemy's margin and/or time;
	# track a fixed strategy across all encounter templates and modes.
	var improvement4:=0.0;var improvement8:=0.0;var turns4:=0;var turns8:=0
	for spec in foes:
		for lv in [4,6,8]:
			for mode in Trio.MODES:
				for trained in [false,true]:
					var current:=Save.initial();current.checkpoint="chapter18_complete";current.adventures={"tremors":4*(lv-4)}
					if trained:
						current.day=20;current.training={}
						for who in Trio.TEAM:
							var learned:Array=[]
							for move in T.PATHS[who]:learned.append(move.id)
							current.training[who]={"points":0,"last_day":1,"learned":learned}
					var b:=Trio.new();check(b.configure(spec,current,mode),"Trio config")
					smart_trio(b)
					check(b.success(),str(spec.enemy)+" "+mode+" Lv"+str(lv)+" trained="+str(trained))
					trio_paths+=1
					if mode=="nightmare" and not trained and lv in [4,8]:
						var hp:=0;var mx:=0
						for who in Trio.TEAM:hp+=int(b.members[who].hp);mx+=int(b.members[who].max_hp)
						var fraction:=100.0*hp/mx
						if lv==4:improvement4+=fraction;turns4+=b.round_number
						else:improvement8+=fraction;turns8+=b.round_number
						if lv==4:
							b.configure(spec,current,mode)
							for i in 90:
								if b.finished():break
								b.act("strike")
							if not b.success():trio_spam_losses+=1
	check(trio_spam_losses>=12,"Nightmare trio shouldn't be won by basic strike spam")
	check(improvement8>improvement4+80 and turns8<=turns4,"Level gains improve average Nightmare HP at least 5 percentage points and time to victory")
	print("BLADES BALANCE: ",story_paths," canon paths, ",solo_paths," solo variants, ",trio_paths," trio variants, Nightmare Lv1 solo spam losses ",spam_losses,", Lv4 trio spam losses ",trio_spam_losses,", Lv4→8 mean HP ",roundi(improvement4/foes.size()),"→",roundi(improvement8/foes.size()),"%, failures ",failures)
	quit(int(failures>0))
func smart_trio(b:Trio)->void:
	for i in 150:
		if b.finished():break
		if not b.invasion or b.round_number%3!=2:
			if b.can_bond("trio"):b.act("bond:trio");continue
			var used:=false
			for key in ["clover_calysta","clover_vyrden","calysta_vyrden"]:
				if b.can_bond(key):b.act("bond:"+key);used=true;break
			if used:continue
		if b.can_activate() and not (b.invasion and b.round_number%3==0):b.act("activate");continue
		var who:=b.actor();var info:Dictionary=b.members[who]
		if b.invasion and b.round_number%3==2:
			if b.can_cover(b.planned_target):b.act("cover:"+b.planned_target);continue
			if who==b.planned_target:b.act("guard");continue
		if b.invasion:
			# In the exposed-belly and targeted rounds, a stronger attack is
			# not always a better one. Price the actual counter risk when
			# evaluating newly learned offensive/defensive alternatives.
			var risk:=b.round_number%3==0 or who==b.planned_target
			var protection:=float(b.enemy_attack)*.35 if risk else 0.0
			var chosen:="strike"
			var score:float=T.basic_damage(who,int(info.active)>0)-protection
			for move in info.moves:
				var d:=T.definition(move)
				var value:float=d.damage-protection*float(d.counter)
				if b.unavailable(move).is_empty() and value>score:chosen=move;score=value
			b.act(chosen)
			continue
		var best:="";var damage:=0
		for move in info.moves:
			var d:=T.definition(move)
			if b.unavailable(move).is_empty() and int(d.damage)>damage:best=move;damage=int(d.damage)
		b.act(best if damage>17 else "strike")
