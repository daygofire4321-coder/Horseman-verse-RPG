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
	# Rasp is usable from a fresh blank, but it removes far less
	# material per stroke than a heavy chisel.
	lab._new_blank();lab._select_chisel(0);lab._pick_tool(0)
	var bulk_point:Vector2=lab.camera.unproject_position(Vector3(-.7,.5,1))
	var initial:int=lab.removed
	lab._stroke(bulk_point)
	var heavy_removed:int=lab.removed-initial
	lab._new_blank();await tap(v,lab.rack_buttons[1])
	check(lab.held_tool==2 and lab._tool_usable(),"Rasp can be picked up during carving")
	initial=lab.removed
	lab._stroke(bulk_point)
	var rasp_removed:int=lab.removed-initial
	check(heavy_removed>rasp_removed and rasp_removed>0,"Rasp actually shaves stock, slower than heavy chisel")
	print("Bulk stroke: heavy ",heavy_removed," vs rasp ",rasp_removed)
	# It can be used at any time, including to protect exposed skin
	# during repeated strokes. No pressure, scuffs, or target damage.
	exposed(lab);lab._pick_tool(2)
	var rasp_contact:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
	for j in 20:lab._stroke(rasp_contact)
	check(lab.damaged==0 and lab.quality_score()==100 and lab.outline_pressure.count(0)==lab.target.size(),"Repeated rasp passes cannot gouge or build pressure")
	var counts:Array[int]=[]
	for i in range(5):
		exposed(lab)
		lab._select_chisel(i);lab._pick_tool(0)
		# Hit the central body from the same angle using identical strokes.
		var point:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
		lab._stroke(point)
		check(lab.damaged==0 and lab.quality_score()==100,"First direct impact is protected for size "+str(i))
		for j in 11:lab._stroke(point)
		counts.append(lab.damaged)
		check(lab.damaged>0,"Every chisel can permanently damage real target volume, size "+str(i))
		check(lab.removed==lab.waste_count-1,"Target damage is not credited as removed waste")
		check(lab.quality_score()<100,"Overcut reduces quality")
		print("Chisel ",i,": lost ",lab.damaged," quality ",lab.quality_score())
	check(counts[0]>counts[1] and counts[1]>=counts[2] and counts[2]>counts[3] and counts[3]>=counts[4],"Size materially changes cutting volume")
	# Skimming the outline is safe even with a heavy tool.
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	var rightmost:=Vector2(-1e6,0)
	for i in lab.target.size():
		if lab.target[i]==0:continue
		var projected:Vector2=lab.camera.unproject_position(lab.positions[i])
		if projected.x>rightmost.x:rightmost=projected
	var outer:=rightmost+Vector2(.34*.84*lab.view.size.y/lab.camera.size,0)
	for j in 8:lab._stroke(outer)
	check(lab.damaged==0 and lab.quality_score()==100,"Heavy edge grazes are protected even when repeated")
	# Deliberately carve a real waste cell resting just in front of the
	# target. This is the tricky final shaping step, not empty-air grazing.
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	var front_id:=-1
	var front_value:=-1e9
	for i in lab.target.size():
		if lab.target[i]==0:continue
		var depth:float=lab.positions[i].dot(lab.camera.global_basis.z)
		if depth>front_value:front_id=i;front_value=depth
	var front_cell:Vector3i=lab._coord(front_id)
	var scrap:=-1
	for d:Vector3i in lab.DIRS:
		var n:=front_cell+d
		if Vector3(d).dot(lab.camera.global_basis.z)<=.1 or lab._at(n,lab.target):continue
		if n.x<0 or n.y<0 or n.z<0 or n.x>=lab.N or n.y>=lab.N or n.z>=lab.N:continue
		scrap=lab._idx(n.x,n.y,n.z);break
	check(scrap>=0,"Constructed real exposed waste adjacent to target")
	if scrap>=0:
		lab.present[scrap]=1;lab.removed-=1
		lab._stroke(lab.camera.unproject_position(lab.positions[scrap]))
		check(lab.present[scrap]==0 and lab.damaged==0 and lab.quality_score()==100,"Heavy chisel can trim actual neighboring waste without gouging")
		# Use the rasp on the same excess attached to the exposed form.
		exposed(lab);lab.present[scrap]=1;lab.removed-=1;lab._pick_tool(2)
		lab._stroke(lab.camera.unproject_position(lab.positions[scrap]))
		check(lab.present[scrap]==0 and lab.damaged==0 and lab.quality_score()==100,"Rasp safely shaves an attached scrap")

		lab._drop_loose_waste()
		check(lab.stage==1 and lab.damaged==0 and lab.quality_score()==100,"Careful shaping finishes an intact masterwork")
		# A nearly complete draft must not round up to 100% and strand
		# the player. Use real mouse events to remove its final stock.
		exposed(lab)
		lab.present[0]=0;lab.present[scrap]=1
		lab._select_chisel(0);lab._pick_tool(0);lab._update_labels()
		check(lab.progress.value==99 and lab.stage==0,"One remaining stock cell displays 99%, not 100%")
		var final_point:Vector2=lab.container.get_global_transform()*lab.camera.unproject_position(lab.positions[scrap])
		for pressed in [true,false]:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.global_position=final_point;e.position=final_point;e.pressed=pressed;v.push_input(e,true)
			await settle(2)
		check(lab.stage==1 and lab.removed==lab.waste_count and lab.progress.value==0,"Last actual cut immediately advances to sanding")
		check(lab.held_tool==-1 and lab.chisel_pick.disabled and "rasp" in lab.help.text,"Chisel returns to bench and next step is clear")
		check(lab.quality_score()==100 and lab.damaged==0,"Completion does not penalize an intact sculpture")
		var stale:Dictionary=lab.snapshot();stale.stage=0
		lab._restore_snapshot(stale)
		check(lab.stage==1 and lab.removed==lab.waste_count and lab.quality_score()==100,"Completed old carving draft advances on reload")
		# The same rounding problem must not happen in sanding or polishing.
		lab.done.fill(0)
		for cell in lab.surface:lab.done[cell]=1
		var last:int=lab.surface[0];lab.done[last]=0;lab.marked=lab.surface.size()-1
		lab._update_labels()
		check(lab.progress.value==99,"Last sanding cell displays 99%")
		lab._pick_tool(2);lab._stroke(lab.camera.unproject_position(lab.positions[last]))
		check(lab.stage==2 and lab.progress.value==0,"Final sanding stroke advances to polishing")
		for cell in lab.surface:lab.done[cell]=1
		lab.done[last]=0;lab.marked=lab.surface.size()-1;lab._update_labels()
		check(lab.progress.value==99,"Last polishing cell displays 99%")
		lab._pick_tool(3);lab._stroke(lab.camera.unproject_position(lab.positions[last]))
		check(lab.stage==3 and lab.progress.value==100,"Final polishing stroke completes sculpture")

	# Fine tools also allow the last exposed scrap behind the figure to
	# be cleaned up rather than making a masterwork physically impossible.
	exposed(lab);lab._select_chisel(4);lab._pick_tool(0)
	var back_id:=-1
	var back_value:=1e9
	for i in lab.target.size():
		if lab.target[i]==0:continue
		var depth:float=lab.positions[i].dot(lab.camera.global_basis.z)
		if depth<back_value:back_id=i;back_value=depth
	var back_cell:Vector3i=lab._coord(back_id)
	var hidden_scrap:=-1
	for d:Vector3i in lab.DIRS:
		var n:=back_cell+d
		if Vector3(d).dot(lab.camera.global_basis.z)>=-.1 or lab._at(n,lab.target):continue
		if n.x<0 or n.y<0 or n.z<0 or n.x>=lab.N or n.y>=lab.N or n.z>=lab.N:continue
		hidden_scrap=lab._idx(n.x,n.y,n.z);break
	check(hidden_scrap>=0,"Constructed final scrap behind intended figure")
	if hidden_scrap>=0:
		lab.present[hidden_scrap]=1;lab.removed-=1
		lab._stroke(lab.camera.unproject_position(lab.positions[hidden_scrap]))
		check(lab.present[hidden_scrap]==0 and lab.damaged==0,"Micro trim can clear the final concealed exposed scrap safely")
		# Hidden scraps can block progress well before 99%. Recreate a
		# 95%-carved draft, leaving real stock on a distant corner.
		exposed(lab);lab._select_chisel(4);lab._pick_tool(0)
		lab.present[hidden_scrap]=1;lab.removed-=1
		var keep_stock:=floori(lab.waste_count*.05)
		for i in lab.target.size():
			if lab.target[i]!=0 or lab.present[i]!=0:continue
			var projected:Vector2=lab.camera.unproject_position(lab.positions[i])
			if projected.distance_to(lab.camera.unproject_position(lab.positions[hidden_scrap]))<lab.view.size.y*.15:continue
			lab.present[i]=1;lab.removed-=1;keep_stock-=1
			if keep_stock<=0:break
		check(not lab._can_final_trim(),"Intermediate stock must still be removed manually")
		lab._stroke(lab.camera.unproject_position(lab.positions[hidden_scrap]))
		check(lab.present[hidden_scrap]==0 and lab.damaged==0,"Fine detailing reaches behind outline well before final 2%")

	# Overlap between travel samples in one drag is not a series of
	# hammer blows; leaving and returning to the same spot still is.
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	var center_point:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
	lab.holding=true
	lab._stroke(center_point)
	var first_pressure:PackedByteArray=lab.outline_pressure.duplicate()
	for j in 12:lab._stroke(center_point)
	check(lab.outline_pressure==first_pressure and lab.damaged==0,"Overlapping drag samples count as one impact")
	lab._stroke(Vector2(-1000,-1000));lab._stroke(center_point)
	check(lab.damaged>0,"Returning to the target during a continuous drag can still gouge it")
	lab.holding=false
	# Before the last 2% a final trim is not available, regardless of tool.
	lab._new_blank();lab._select_chisel(4);lab._pick_tool(0)
	check(not lab.final_trim_button.visible and not lab._can_final_trim(),"Early stock can't be skipped")
	lab._final_trim();check(lab.stage==0,"Called early, final trim does nothing")
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	for j in 6:lab._stroke(center_point)
	var chipped:int=lab.damaged
	var chipped_score:int=lab.quality_score()
	check(chipped>0 and lab.final_trim_button.visible and lab.final_trim_button.disabled,"Final trim requires selected fine tool")
	lab._final_trim();check(lab.stage==0,"Heavy chisel cannot use final trim")
	lab._select_chisel(4)
	check(not lab.final_trim_button.disabled,"Micro chisel enables final trim")
	await settle()
	await tap(v,lab.final_trim_button)
	check(lab.stage==1 and lab.removed==lab.waste_count and not lab.final_trim_button.visible,"Real trim button advances to sanding")
	check(lab.damaged>=chipped and lab.quality_score()<=chipped_score,"Final trim cannot repair damage or improve score")
	var trimmed:Dictionary=lab.snapshot()
	lab._restore_snapshot(trimmed)
	check(lab.stage==1 and lab.removed==lab.waste_count and lab.damaged>=chipped,"Trimmed draft reopens at sanding with damage intact")
	# Final trim accepts the rasp as well, and preserves any damage.
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	for j in 6:lab._stroke(center_point)
	var damaged_before_rasp:int=lab.damaged
	var score_before_rasp:int=lab.quality_score()
	lab._pick_tool(2)
	check(lab.final_trim_button.visible and not lab.final_trim_button.disabled,"Rasp enables final trim regardless of selected chisel")
	await settle()
	await tap(v,lab.final_trim_button)
	check(lab.stage==1 and lab.damaged>=damaged_before_rasp and lab.quality_score()<=score_before_rasp,"Rasp trim advances without restoring damage")
	# Intact work can still reach a perfect score.
	exposed(lab);lab._select_chisel(3);lab._pick_tool(0)
	await settle()
	await tap(v,lab.final_trim_button)
	check(lab.stage==1 and lab.quality_score()==100 and lab.damaged==0,"Clean final trim preserves masterwork")
	# Resistance is saved and does not reset merely by reopening the draft.
	exposed(lab);lab._select_chisel(0);lab._pick_tool(0)
	var contact:Vector2=lab.camera.unproject_position(Vector3(0,-.15,0))
	lab._stroke(contact)
	var pressured:PackedByteArray=lab.outline_pressure.duplicate()
	check(pressured.count(3)>0 and lab.damaged==0,"Exposed direct impact accumulates pressure")
	var guard_draft:Dictionary=lab.snapshot()
	lab._restore_snapshot(guard_draft)
	check(lab.outline_pressure==pressured,"Pressure persists across save/reload")
	lab._pick_tool(0);lab._stroke(contact)
	check(lab.damaged>0,"Second direct heavy impact can break protection")
	# A legacy draft has no pressure field, but existing damage stays.
	var legacy_draft:Dictionary=lab.snapshot()
	legacy_draft.erase("outline_pressure")
	var old_damage:int=lab.damaged
	lab._restore_snapshot(legacy_draft)
	check(lab.damaged==old_damage and lab.outline_pressure.count(0)==lab.target.size(),"Old drafts keep permanent damage with fresh resistance")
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
