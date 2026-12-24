extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const P:=preload("res://scripts/blades/weapon_practice.gd")
const B:=preload("res://scripts/blades/story_battle.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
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
		if b.is_visible_in_tree():check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(b.get_global_rect()),"Button fits "+str(b.name)+" "+str(view.size))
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
		check(p.known_moves.size()==4 and p.level==8 and p.target_hp==300,"Four native moves and Lv8 target")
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
			await click("BladesMoves");all_fit()
			await click("BladesTechnique_"+T.starters(who)[0]);all_fit()
			check(opener.practice.gauge==0 and opener.practice.active_turns==0,"No gauge after UI attack")
			await click("BladesPracticeBack")
		await click("BladesFinaleBack")
	check(FileAccess.get_file_as_string(Save.PATH)==before,"Spoiler practice never alters save")
	view.free();await settle(12)
	print("BLADES FINALE: 3 actors, 12 techniques, 12 difficulty paths, desktop/mobile UI. Failures: ",failures)
	quit(int(failures>0))
