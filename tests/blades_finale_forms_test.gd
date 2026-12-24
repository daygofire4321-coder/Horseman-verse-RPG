extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const P:=preload("res://scripts/blades/weapon_practice.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const Stage:=preload("res://scripts/blades/practice_stage.gd")
const WAVE:="excalibur_radiance"
const TEMPEST:="fafnirs_tempest"
const NATURE:="magics_true_nature"
var game:Control
var view:SubViewport
var opener:Control
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func settle(n:=4):
	for i in n:await process_frame
func button(id:String)->Button:return game.find_child(id,true,false) as Button
func click(id:String):
	var b:=button(id)
	check(b!=null and not b.disabled,"Button "+id)
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func all_fit():
	for b in opener.find_children("*","Button",true,false):
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+str(b.name)+" "+str(view.size)+" "+str(b.get_global_rect())+" "+str(opener.practice.fighter if opener.practice!=null else ""))
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var data:=Save.initial()
	data.checkpoint="chapter21_complete"
	for who in T.FINALE_FORMS:
		check(not T.actor_unlocked(data,who) and not T.can_train(data,who) and not T.finale_preview_unlocked(data),"Earlier saves cannot access finale variants")
		check(not who in Trio.TEAM,"No finale form in Bond team")
		for pair in Trio.PAIRS.values():check(not who in pair.members,"No finale Bond Ultimate")
		var earlier:String={T.CORRUPTED:T.DRAGON,T.EXCALIBUR:T.JACKET,T.STAFFLESS:T.VYRDEN}[who]
		check(T.basic_damage(who,false)>T.basic_damage(earlier,true),"Native attack exceeds earlier empowered form")
		var p:=P.new(who)
		check(p.known_moves.size()==(4 if who==T.EXCALIBUR else 5) and p.level==8 and p.target_hp==300,"Native moves and Lv8 target")
		check(p.act("activate")=="" and not p.can_activate(),"No transformation")
		for id in p.known_moves:
			var fresh:=P.new(who);var d:=T.definition(id)
			check(d.form=="any" and d.charge==0 and fresh.can_use(id),"Native skill available "+id)
			check(not fresh.act(id).is_empty() and fresh.gauge==0 and fresh.active_turns==0 and fresh.target_hp<300,"Native skill works "+id)
			check(not fresh.can_use(id) and fresh.cooldowns[id]==d.cooldown,"Cooldown enforced "+id)
		for difficulty in B.MODES:
			var b:=B.new()
			check(b.configure({"id":"finale_test","fighter":who,"enemy":"Test target","enemy_hp":300,"enemy_attack":24,"outcome":"win","initial_blade":true,"always_blade":true},difficulty),"Story engine supports "+who)
			check(not b.allow_blade and not b.can_activate() and b.active_turns==0 and b.known_moves==p.known_moves,"No activation in story battles")
			var turn:=0
			while not b.finished() and turn<20:
				var selected:="strike"
				for id in b.known_moves:
					if b.can_use(id):selected=id;break
				b.act(selected)
				check(b.gauge==0 and b.active_turns==0,"Gauge remains absent")
				turn+=1
			check(b.success(),"Native form wins test target "+who+" "+difficulty)
	# Actual 20% adjacency, including edge, empty slot, overkill, invalid
	# primary, and no accidental splash on ordinary techniques.
	check(T.impact_damage(WAVE,100,[100,100,100,100,100],2)=={1:20,2:100,3:20},"Only immediate neighbors")
	check(T.impact_damage(WAVE,100,[100,100,100],0)=={0:100,1:20},"Edge target")
	check(T.impact_damage(WAVE,100,[100,0,5,100,100],2)=={2:5,3:20},"No jumping dead slots; splash uses outgoing hit")
	check(T.impact_damage(WAVE,100,[100,0,100],1).is_empty(),"A dead primary is invalid")
	check(T.impact_damage(WAVE,100,[100],-1).is_empty(),"Negative target is invalid")
	check(T.impact_damage("strike",100,[100,100,100],1)=={1:100},"Ordinary strikes are single target")
	check(T.impact_damage(WAVE,71,[100],0)=={0:71},"Boss gets full single-target damage")
	for step in range(1,20):
		check(absf(float(Stage.beat(T.EXCALIBUR,WAVE,1.80*step/20.0,false).step))<.07,"Golden Horizon remains ranged")
	var wave:=P.new(T.EXCALIBUR)
	check(wave.formation==[75,150,75] and wave.selected_target==1,"Default central target in real formation")
	var note:=wave.act(WAVE)
	check(wave.formation==[61,79,61] and wave.target_hp==201 and wave.last_hits=={0:14,1:71,2:14},"Integrated 71 primary and 14 per neighboring dummy")
	check(note.contains("Center 71") and note.contains("Left 14") and note.contains("Right 14"),"Damage report lists each target")
	check(wave.cooldowns[WAVE]==3 and wave.act(WAVE)=="","AoE respects three-turn cooldown")
	var edge:=P.new(T.EXCALIBUR)
	check(edge.select_target(0) and edge.turn==0,"Target selection does not consume turn")
	edge.act(WAVE)
	check(edge.formation==[4,136,75],"Far target untouched")
	edge.act("strike")
	check(edge.formation[0]==0 and edge.selected_target==1 and not edge.select_target(0),"KO remains in slot, selects nearest living target")
	check(not edge.finished() and edge.target_hp==211,"Defeating one enemy does not end battle")
	var direct:=P.new(T.EXCALIBUR)
	direct.act("excalibur_phoenix")
	check(direct.formation==[75,90,75],"Other techniques do not gain splash")
	# Pure AoE is independent of selected target, includes distant living
	# slots and never revives or hits dead targets.
	check(T.impact_damage(TEMPEST,51,[100,0,7,99,100],-1)=={0:51,2:7,3:51,4:51},"Every living foe, no primary requirement")
	check(T.impact_damage(TEMPEST,51,[0,0],99).is_empty(),"No dead targets")
	check(T.impact_damage(TEMPEST,0,[100,100],0).is_empty(),"Zero damage never hits")
	check(T.impact_damage(TEMPEST,51,[100],0)=={0:51},"Single boss gets same damage")
	for index in range(3):
		var tempest:=P.new(T.CORRUPTED)
		check(tempest.select_target(index),"Clover selects a dummy")
		var result:=tempest.act(TEMPEST)
		check(tempest.formation==[24,99,24] and tempest.target_hp==147 and tempest.last_hits=={0:51,1:51,2:51},"Identical 51 AoE regardless of selection")
		check(result.contains("Left 51") and result.contains("Center 51") and result.contains("Right 51"),"All hits reported")
		check(tempest.cooldowns[TEMPEST]==3 and tempest.act(TEMPEST)=="","Tempest cooldown enforced")
		tempest.select_target(0);tempest.act("strike")
		check(tempest.formation==[0,99,24],"Other moves remain single target")
		tempest.act("guard");tempest.act("guard")
		tempest.act(TEMPEST)
		check(tempest.formation==[0,48,0] and tempest.last_hits=={1:51,2:24},"Dead foes excluded, splash cannot overkill")
		var boss:=B.new()
		check(boss.configure({"id":"tempest_boss","fighter":T.CORRUPTED,"enemy":"Boss","enemy_hp":300,"enemy_attack":24,"outcome":"win"},"normal"),"Native boss battle")
		boss.act(TEMPEST)
		check(boss.last_damage==51,"Expected damage to lone story boss")
	for step in range(1,20):
		check(absf(float(Stage.beat(T.CORRUPTED,TEMPEST,1.84*step/20.0,false).step))<.07,"Tempest remains ranged")
	# Vyrden specializes in a concentrated single-target blast, not splash.
	check(T.impact_damage(NATURE,107,[150,150,150],1)=={1:107},"No damage to adjacent enemies")
	check(T.impact_damage(NATURE,107,[150,0,150],1).is_empty(),"Cannot hit defeated target")
	check(T.impact_damage(NATURE,107,[20,150,150],0)=={0:20},"No overflow damage on KO")
	check(not T.actor_has(T.VYRDEN,NATURE) and T.actor_has(T.STAFFLESS,NATURE),"Only native staffless Vyrden can use finisher")
	var nature:=P.new(T.STAFFLESS)
	var blast_note:=nature.act(NATURE)
	check(nature.formation==[75,43,75] and nature.last_hits=={1:107},"107 focused damage")
	check(blast_note.contains("Center 107") and not blast_note.contains("Left") and not blast_note.contains("Right"),"Only selected target reported")
	check(nature.cooldowns[NATURE]==4 and nature.act(NATURE)=="","Long cooldown prevents repeated nuking")
	check(nature.hp==nature.max_hp-20,"No defensive reduction")
	var side_blast:=P.new(T.STAFFLESS)
	side_blast.select_target(2);side_blast.act(NATURE)
	check(side_blast.formation==[75,150,0] and side_blast.selected_target==1 and side_blast.last_hits=={2:75},"Edge KO stays in slot; other enemies unharmed")
	for step in range(1,20):
		check(absf(float(Stage.beat(T.STAFFLESS,NATURE,2.06*step/20.0,false).step))<.07,"Finisher casts from range")
	data.checkpoint="chapter26_complete"
	for who in T.FINALE_FORMS:
		check(T.actor_unlocked(data,who) and T.known(data,who)==T.starters(who),"Native kit ready on actual finale clear")
	data.checkpoint="chapter22_complete"
	data.flags={"chapter22_complete":true,"ch18_trio_unlocked":true}
	check(Save.write(data),"Write legacy save")
	var before:=FileAccess.get_file_as_string(Save.PATH)
	view=SubViewport.new();view.size=Vector2i(1280,720);root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(8)
	opener=game.find_child("BladesOpening",true,false)
	await click("BladesPractice")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(650,320)]:
		view.size=shape;await settle();all_fit()
		await click("BladesFinalePreview");all_fit()
		for who in T.FINALE_FORMS:
			await click("BladesFinale_"+who);all_fit()
			check(button("BladesActivate")==null and opener.find_child("BladesGauge",true,false)==null,"Gauge and activation absent from visible UI")
			var stage=opener.find_child("BladesPracticeStage",true,false)
			check(stage!=null and stage.sprite!=null and stage.sprite.resource_path.ends_with(who+".png") and stage.actions!=null and stage.actions.get_width()>=1024,"Dedicated native visual assets "+who)
			check(stage.active and stage.empowered and stage.sprite==stage.blade_sprite,"Permanent visual form")
			if who==T.EXCALIBUR:
				check(button("BladesPracticeTarget1").disabled and not button("BladesPracticeTarget0").disabled,"Center initially selected")
				await click("BladesPracticeTarget0");all_fit()
				check(opener.practice.selected_target==0 and opener.practice.turn==0,"UI selects edge target without consuming a turn")
			await click("BladesMoves");all_fit()
			await click("BladesTechnique_"+T.starters(who)[0]);all_fit()
			if who==T.STAFFLESS:
				check(opener.practice.formation==[75,43,75],"UI concentrated spell leaves neighbors alone")
				var after=opener.find_child("BladesPracticeStage",true,false)
				check(after.formation==[75,43,75] and after.last_hits=={1:107},"Finisher stage receives only selected hit")
				check(Stage.TRUE_NATURE_ORB!=null and Stage.TRUE_NATURE_IMPACT!=null,"Generated white flame assets installed")
			if who==T.CORRUPTED:
				check(opener.practice.formation==[24,99,24],"UI Tempest hits whole enemy side")
				var after=opener.find_child("BladesPracticeStage",true,false)
				check(after.formation==[24,99,24] and after.last_hits=={0:51,1:51,2:51},"Tempest stage receives every hit")
				check(Stage.TEMPEST_FLAMES!=null and Stage.TEMPEST_IGNITION!=null,"Generated inferno installed")
			if who==T.EXCALIBUR:
				check(opener.practice.formation==[4,136,75],"UI ranged attack applies neighbor splash")
				var after=opener.find_child("BladesPracticeStage",true,false)
				check(after.formation==[4,136,75] and after.last_hits=={0:71,1:14},"Stage receives actual target hit map")
				check(Stage.GOLDEN_HORIZON_WAVE!=null and Stage.GOLDEN_HORIZON_IMPACT!=null,"Generated golden wave and burst installed")
				await click("BladesStrike");all_fit()
				check(button("BladesPracticeTarget0").disabled and opener.practice.selected_target==1,"KO target is no longer selectable")
			check(opener.practice.gauge==0 and opener.practice.active_turns==0,"No gauge after UI attack")
			await click("BladesPracticeBack")
		await click("BladesFinaleBack")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Spoiler practice never alters save")
	view.free();await settle(12)
	print("BLADES FINALE: 3 actors, 14 techniques, 12 difficulty paths, desktop/mobile UI. Failures: ",failures)
	quit(int(failures>0))
