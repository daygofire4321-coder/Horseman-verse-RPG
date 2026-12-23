extends SceneTree
const Lab:=preload("res://sculpt_lab/lab.tscn")
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,note:String)->void:
	if not ok:failures+=1;push_error(note)
func settle(n:int=5):
	for i in n:await process_frame
func tap(v:SubViewport,node:Control)->void:
	var point:Vector2=node.get_global_transform()* (node.size*.5)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.global_position=point;e.position=point;e.pressed=pressed;v.push_input(e,true)
		await settle(2)
func exposed(lab:Control)->void:
	lab._new_blank()
	# Simulate the late-carving board: all but a single detached corner of
	# waste have been cut. All target material is still present.
	lab.present=lab.target.duplicate()
	lab.present[0]=1
	lab.removed=lab.waste_count-1
	lab.damaged=0
func run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(2);return
	var v:=SubViewport.new();v.size=Vector2i(1280,720);root.add_child(v)
	var lab:=Lab.instantiate();lab.model=0;v.add_child(lab)
	await settle(10)
	check(lab.chisel_pick.item_count==5,"Five user-selectable chisel sizes")
	check(lab.quality_score()==100,"Brand new undamaged block has full quality")
	var counts:Array[int]=[]
	for i in range(5):
		exposed(lab)
		lab._select_chisel(i);lab._pick_tool(0)
		# Hit the central body from the same angle using identical strokes.
		var point:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
		for j in 4:lab._stroke(point)
		counts.append(lab.damaged)
		check(lab.damaged>0,"Every chisel can permanently damage real target volume, size "+str(i))
		check(lab.removed==lab.waste_count-1,"Target damage is not credited as removed waste")
		check(lab.quality_score()<100,"Overcut reduces quality")
		print("Chisel ",i,": lost ",lab.damaged," quality ",lab.quality_score())
	check(counts[0]>counts[1] and counts[1]>counts[2] and counts[2]>counts[3] and counts[3]>counts[4],"Size materially changes cutting volume")
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	var point:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
	for i in 12:lab._stroke(point)
	var damaged:int=lab.damaged;var score:int=lab.quality_score();var carved:PackedByteArray=lab.present.duplicate()
	check(score<85 and damaged>0,"Large chisel spam cannot produce a masterwork")
	lab._drop_loose_waste()
	check(lab.stage==1 and lab.damaged>=damaged,"Finished carving retains target damage")
	check(lab.smooth_model.mesh.get_surface_count()>0,"Damaged piece uses a real final mesh")
	for i in carved.size():
		if lab.target[i]!=0 and carved[i]==0:check(lab.present[i]==0,"Missing sculptural cells never grow back")
	var before:int=lab.damaged
	lab._pick_tool(2)
	# Sand real exposed surface marks. Damage is never repaired.
	for i in lab.surface:
		if lab.scuffs[i]==1:
			lab._stroke(lab.camera.unproject_position(lab.positions[i]))
			if lab.stage!=1:break
	check(lab.damaged==before and lab.quality_score()<95,"Sanding cannot restore removed material")
	# Zoom changes camera, not carving state. Pan and reset are reversible.
	var old_present:PackedByteArray=lab.present.duplicate()
	await tap(v,lab.zoom_plus)
	check(lab.zoom_level==1 and lab.camera.size<4.2,"Actual zoom-in button changes camera")
	lab._toggle_rotate();lab._toggle_rotate()
	check(lab.pan_mode,"Pan mode is selectable")
	lab._pan(Vector2(80,40))
	check(lab.pan_offset.length()>0 and lab.present==old_present,"Pan cannot carve or modify piece")
	var draft:Dictionary=lab.snapshot()
	var old_score:int=lab.quality_score()
	lab._restore_snapshot(draft)
	check(lab.present==old_present and lab.damaged==before and lab.quality_score()==old_score and lab.zoom_level==1 and lab.pan_offset.length()>0,"Reload preserves damaged geometry, score, chisel size and zoom")
	await tap(v,lab.zoom_label)
	check(lab.zoom_level==0 and lab.pan_offset==Vector2.ZERO and is_equal_approx(lab.camera.size,4.2),"Reset zoom recenters the camera")
	# Entirely ruined block is finishable as a failed piece rather than a
	# stuck sanding screen; no invisible sculpture can be collected.
	exposed(lab)
	for i in lab.target.size():
		if lab.target[i]!=0:lab._damage_cell(i)
	lab._drop_loose_waste()
	check(lab.stage==3 and lab.surface.is_empty() and lab.quality_score()==0,"Destroyed figure can restart with zero quality")
	lab._new_blank();check(lab.damaged==0 and lab.quality_score()==100 and lab.stage==0,"Fresh blank resets damage")
	lab.model=2;lab._new_blank()
	check(lab.sealed_voids.size()>0,"Sprout reference contains tiny enclosed cavities")
	for i in lab.sealed_voids:
		check(lab.present[i]==0 and lab.target[i]==0,"Inaccessible waste does not block a clean sculpture")
	check(lab.quality_score()==100,"Internal negative space is not damage")
	v.free()
	print("FIGURINE PRECISION ","PASS" if failures==0 else "FAIL"," · cuts by size ",counts)
	quit(int(failures>0))
