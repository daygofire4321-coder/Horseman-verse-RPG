extends SceneTree
const T:=preload("res://scripts/blades/techniques.gd")
const FX:=preload("res://scripts/blades/combat_fx.gd")
const Stage:=preload("res://scripts/blades/practice_stage.gd")
const Trio:=preload("res://scripts/blades/trio_battle.gd")
const TrioStage:=preload("res://scripts/blades/trio_stage.gd")
var failures:=0
var total:=0
var view:SubViewport
func _initialize():run.call_deferred()
func check(ok:bool,msg:String):
	if not ok:failures+=1;push_error(msg)
func frame():
	await process_frame
	await process_frame
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	view=SubViewport.new();view.size=Vector2i(720,325)
	root.add_child(view)
	var actors:=["clover","calysta",T.DRAGON,T.JACKET,T.VYRDEN,T.CHAMP]+T.NATIVE_FORMS
	var classes:Dictionary={}
	var drill_cells:Dictionary={}
	for who in actors:
		var ids:=T.starters(who)
		for entry in T.PATHS.get(who,[]):ids.append(entry.id)
		for id in ids:
			var def:=T.definition(id)
			# Painted drill effects are individually authored in a separate atlas.
			if FX.DRILLS.has(id):
				var cell:int=FX.DRILLS[id][0]
				var atlas:=FX.drill_texture(id)
				check(not FX.STYLE.has(id) and cell>=0 and cell<12 and not drill_cells.has(cell),"Unique authored drill tile: "+id)
				check(atlas!=null and atlas.get_width()%4==0 and atlas.get_height()%3==0,"Valid painted drill atlas: "+id)
				drill_cells[cell]=id
			else:
				check(FX.STYLE.has(id),"Every named technique authored: "+id)
			classes[FX.style(who,id)]=true
			check(FX.contact_at(id)>.35 and FX.contact_at(id)<.80,"Readable contact phase "+id)
			var st:=Stage.new()
			st.setup(who,Color.WHITE,id,str(def.form)=="blade" or T.is_finale(who),true)
			st.display_damage=17
			if bool(def.get("all_enemies",false)):
				st.formation=[10,15,20];st.formation_max=[75,150,75];st.last_hits={0:15,1:15,2:15}
			view.add_child(st);st.set_process(false)
			for shape in [Vector2i(720,325),Vector2i(334,190),Vector2i(218,104)]:
				view.size=shape;st.size=Vector2(shape)
				for p in [.16,.39,.57,.72,.93]:
					st.elapsed=Stage._cue_length(id)*p
					st.queue_redraw();await frame()
				total+=1
			st.free()
	check(classes.size()>=20,"Distinct technique silhouettes")
	check(drill_cells.size()==FX.DRILLS.size(),"Every painted drill rendered by technique suite")
	for key in ["swarm","ward","whitefire","burst"]:
		var art:Texture2D=load("res://assets/blades/practice/vyrden_fx_"+key+".webp")
		check(art!=null and art.get_width()>100 and art.get_height()>100,"Generated Vyrden FX "+key)
	for id in Trio.PAIRS:
		var members:Array=Trio.PAIRS[id].members
		check(FX.bond_duration(id)>=3.6,"Bond allows staged impact "+id)
		for who in members:
			check(FX.bond_progress(.01,who,id)==0 and FX.bond_progress(.96,who,id)<.1,"Bond begins and returns home "+id)
	check(FX.bond_duration("trio")>FX.bond_duration("clover_vyrden"),"Tri-bond gets larger timeline")
	check(FX.is_ranged("half_dragon_inferno") and not FX.is_ranged("claw_rush"),"Ranged and melee presentation distinct")
	check(FX.recoil(.57,false,100)==Vector2.ZERO and FX.recoil(.57,true,100).x>0,"Only real damage produces recoil")
	# Reduced motion returns safely to existing behavior; no input or save writes.
	ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",true)
	var reduced:=Stage.new();reduced.setup(T.VYRDEN,Color.WHITE,"vyrden_white_tempest",true,true)
	view.add_child(reduced);reduced.size=Vector2(view.size);await frame()
	check(reduced.reduced and not reduced.is_processing(),"Reduced motion honored")
	view.free();await frame()
	print("BLADES MOVE POLISH: ",total," technique/layout cases, ",classes.size()," visual styles, ",Trio.PAIRS.size()," Bond timelines. Failures: ",failures)
	quit(int(failures>0))
