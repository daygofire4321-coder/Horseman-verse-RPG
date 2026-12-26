extends SceneTree
const Cine := preload("res://scripts/blades/bond_cinematic.gd")
const FX := preload("res://scripts/blades/combat_fx.gd")
const Game := preload("res://scenes/prototype_story_v29.tscn")
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func run() -> void:
	var view := SubViewport.new()
	root.add_child(view)
	var actor := Control.new()
	view.add_child(actor)
	actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for viewport_size in [Vector2i(1280,720), Vector2i(818,370), Vector2i(390,844)]:
		view.size = viewport_size
		await process_frame
		for id in Cine.ORIGINALS:
			var duration := 3.65 if id=="hydra" else FX.bond_duration(id)
			var art = Cine.show_on(actor, id, duration, false)
			await process_frame
			check(art!=null and art.frames.size()==4, "%s has four imported illustrations" % id)
			if art == null: continue
			art.set_process(false)
			check(art.presentation_time < duration*.73, "Art ends before gameplay impact")
			var unique: Array[String] = []
			for i in range(4):
				art.elapsed = art.presentation_time * (float(i) + .1) / 4.0
				art._process(0.0)
				check(art.current_frame==i and art.plate.texture==art.frames[i],"Sequential frame %d for %s" % [i,id])
				unique.append(art.frames[i].resource_path)
			check(unique.size()==4 and unique[0]!=unique[1] and unique[1]!=unique[2] and unique[2]!=unique[3], "Four distinct paths")
			var skip := art.find_child("BladesSkipBondArt",true,false) as Button
			check(skip!=null and Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(skip.get_global_rect()), "Skip fits %s" % viewport_size)
			skip.pressed.emit()
			await process_frame
			check(not is_instance_valid(art),"Skip removes overlay")
			var still = Cine.show_on(actor,id,duration,true)
			await process_frame
			check(still.frames.size()==1 and still.reduced,"Reduced motion uses one stationary image")
			if str(Cine.ORIGINALS[id]).is_empty():
				check(still.frames[0].resource_path==Cine.frame_paths(id)[0],"New bond still uses frame one")
			still.set_process(false)
			still._process(still.presentation_time+.1)
			await process_frame
			check(not is_instance_valid(still),"Auto dismissal works")
	# Real integration endpoints and real Skip button from the campaign screen.
	view.size = Vector2i(818,370)
	var game := Game.instantiate()
	view.add_child(game)
	game.call("_open_campaign", "blades")
	for i in 8: await process_frame
	var opener := game.find_child("BladesOpening",true,false)
	check(opener != null,"Actual Blades campaign opens")
	if opener != null:
		var old_motion = ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)
		for reduced_mode in [false,true]:
			ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",reduced_mode)
			for id in ["trio","arthur_mordred","morgan_mordred","morgan_berserker","arthur_merlin","merlin_vyrden"]:
				opener._trio_cinematic(id)
				await process_frame
				var overlay = opener.find_child("BladesTrioBondCutin",true,false)
				check(overlay != null and overlay.frames.size()==(1 if reduced_mode else 4),"Real Trio cinematic entry, reduced=%s for %s" % [reduced_mode,id])
				if overlay != null:
					var skip := overlay.find_child("BladesSkipBondArt",true,false) as Button
					check(skip != null and not skip.disabled,"Real Skip button")
					if skip != null: skip.pressed.emit()
					await process_frame
					check(not is_instance_valid(overlay),"Actual Skip dismisses images")
		ProjectSettings.set_setting("paleverse/accessibility/reduced_motion",old_motion)
		opener._hydra_cinematic_overlay()
		await process_frame
		var hydra = opener.find_child("BladesHydraBondCutin",true,false)
		check(hydra!=null and hydra.frames.size()==4,"Real Hydra cinematic entry point")
		if hydra != null:
			hydra.find_child("BladesSkipBondArt",true,false).pressed.emit()
			await process_frame
			check(not is_instance_valid(hydra),"Hydra Skip dismisses overlay")
	view.queue_free()
	await process_frame
	print("Blades Bond cinematic test: 11 sequences × 3 viewport sizes, ",failures," failures")
	quit(1 if failures else 0)
