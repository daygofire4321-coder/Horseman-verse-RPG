extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/blades/blades_save.gd")
const T:=preload("res://scripts/blades/techniques.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
var failures:=0
var layouts:=0
var view:SubViewport
var game:Control
var opener:Control
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func settle(n:=4)->void:
	for i in n:await process_frame
func button(id:String)->Button:return opener.find_child(id,true,false) as Button
func click(id:String)->void:
	var b:=button(id)
	check(b!=null and not b.disabled and b.is_visible_in_tree(),"Available "+id+" ("+opener.mode+")")
	if b!=null and not b.disabled:b.pressed.emit();await settle()
func open_game(shape:Vector2i)->void:
	if is_instance_valid(view):view.free();await settle()
	view=SubViewport.new();view.size=shape;root.add_child(view)
	game=Game.instantiate();view.add_child(game);game.call("_open_campaign","blades");await settle(6)
	opener=game.find_child("BladesOpening",true,false)
	game.save_data.settings.difficulty="story"
func fit()->void:
	layouts+=1
	var bounds:=Rect2(Vector2.ZERO,Vector2(view.size)).grow(2)
	for c in opener.find_children("*","Control",true,false):
		if c.is_visible_in_tree() and (c is Button or c is Label):
			check(bounds.encloses(c.get_global_rect()),"Layout "+str(c.name)+" "+str(c.get_global_rect())+" / "+str(view.size)+" mode "+opener.mode)
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var d:=Save.initial();d.checkpoint="chapter26_complete";d.flags={"grocery_store_resolved":true,"chapter26_complete":true};d.day=34
	check(Save.write(d),"Completed save without epilogue")
	await open_game(Vector2i(818,370));opener._begin_trio(Trio.camelot_bond_record(Trio.CAMELOT_BONDS[0]),true)
	check(opener.mode=="menu","Early access rejected")
	d.flags.blades_epilogue_seen=true;check(Save.write(d),"Epilogue save")
	var bytes:=FileAccess.get_file_as_string(Save.PATH)
	for i in Trio.CAMELOT_BONDS.size():
		var id:String=Trio.CAMELOT_BONDS[i]
		await open_game([Vector2i(818,370),Vector2i(390,700),Vector2i(1280,720)][i%3])
		await click("BladesPractice");await click("BladesFinalePreview");await click("BladesCamelotLegends");fit()
		await click("BladesCamelotBonds");fit();await click("BladesCamelotBond_"+id);fit()
		check(opener.mode=="trio_battle" and opener.trio_battle.party==Trio.PAIRS[id].members,"Exact pair "+id)
		var b:Trio=opener.trio_battle
		check(b!=null and b.bonds.size()==1 and b.bonds.has(id),"Only selected Bond")
		if b==null:quit(1);return
		check(not b.can_bond(id),"Must charge gauge")
		for n in 24:
			if b.finished() or b.can_bond(id):break
			if not b.can_activate() and T.is_finale(b.actor()):check(button("BladesTrioActivate")==null,"Native fighter no transform")
			await click("BladesTrioStrike")
			fit()
		check(b.can_bond(id),"Earned Bond through combat "+id)
		if not b.can_bond(id):quit(1);return
		await click("BladesTrioBonds");fit()
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",false)
		var hp:=b.enemy_hp
		await click("BladesTrioBond_"+id)
		check(b.enemy_hp<hp and b.bonds[id]==0 and b.last_members==Trio.PAIRS[id].members,"Bond damage, reset and actual participants")
		var overlay:=opener.find_child("BladesTrioBondCutin",true,false)
		check(overlay!=null and overlay.frames.size()==4,"Actual new four-frame cut-in")
		if overlay!=null:
			var skip:=overlay.find_child("BladesSkipBondArt",true,false) as Button
			check(skip!=null,"Skip available")
			if skip!=null:skip.pressed.emit()
			await settle()
			check(not is_instance_valid(overlay),"Skip dismisses art")
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
		if i==0:
			# Skip only dismisses art; the original battle timing gate remains.
			var round_before:=b.round_number
			var ready_before:=b.ready.duplicate();var hp_before:=b.enemy_hp
			opener._trio_act("strike")
			check(b.round_number==round_before and b.ready==ready_before and b.enemy_hp==hp_before,"Cannot act while Bond animation is locked")
			while Time.get_ticks_msec()<opener.trio_cinematic_until:await create_timer(.1).timeout
			for n in 30:
				if b.finished():break
				await click("BladesTrioStrike")
			check(b.success(),"Live pair victory")
			if b.success():await click("BladesTrioContinue")
			else:await click("BladesTrioLeave")
		else:await click("BladesTrioLeave")
		check(opener.mode=="camelot_bonds","Return to pair picker")
		check(FileAccess.get_file_as_string(Save.PATH)==bytes,"Practice leaves save byte-identical")
	print("CAMELOT BOND UI: five real earned Bonds, all animations, ",layouts," layout checks, replay isolation; failures ",failures)
	view.free();await settle();quit(0 if failures==0 else 1)
