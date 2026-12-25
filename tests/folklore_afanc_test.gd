extends SceneTree
const A:=preload("res://scripts/blades/folklore_afanc.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		push_error(msg)
func ready_state()->Dictionary:
	var st:=A.initial()
	for i in 3:
		check(A.apply(st,"clue:"+str(i)),"collect clue")
	return st
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	var st:=A.initial()
	check(A.valid(st) and not A.apply(st,"peace") and not A.apply(st,"fight") and not A.apply(st,"lake"),"new quest no skipping clues")
	check(not A.apply(st,"clue:00") and not A.apply(st,"clue:-1"),"invalid clues")
	for i in 3:
		check(A.apply(st,"clue:"+str(i)) and not A.apply(st,"clue:"+str(i)),"clues one time")
		st=JSON.parse_string(JSON.stringify(st))
		check(A.valid(st) and not A.apply(st,"clue:"+str(i)),"reload cannot duplicate clues")
	check(A.flow(st).street==5 and A.flow(st).lake==1,"initial flooding")
	for i in 8:
		var path:=ready_state()
		if i&1:check(A.apply(path,"inlet"),"inlet toggle")
		if i&2:check(A.apply(path,"town"),"town toggle")
		if i&4:check(A.apply(path,"lake"),"lake toggle")
		check(A.valid(path),"every gate arrangement is valid")
		var f:=A.flow(path)
		check(f.street+f.lake==f.incoming and f.street>=0 and f.lake>=0,"water conservation")
		check(bool(f.solved)==(i==7),"unique safe arrangement")
		var copy:Dictionary=JSON.parse_string(JSON.stringify(path))
		check(A.valid(copy) and copy.route==path.route and copy.clues.size()==path.clues.size() and int(copy.clues[0])==int(path.clues[0]) and int(copy.clues[1])==int(path.clues[1]) and int(copy.clues[2])==int(path.clues[2]) and A.flow(copy)==f,"gate positions save roundtrip")
		check(A.apply(path,"peace")==bool(i==7),"peace gated by solution")
		if i!=7:
			check(A.apply(path,"fight") and A.valid(path),"boss bypass from every unsolved arrangement")
		else:
			check(A.valid(path) and not A.apply(path,"inlet") and not A.apply(path,"fight"),"resolved route immutable")
			check(A.apply(copy,"fight"),"boss optional even after gates solved")
	var invalid:=ready_state(); invalid.clues=[0,0,2]
	check(not A.valid(invalid),"duplicate clues rejected")
	invalid=ready_state(); invalid.route="peace"
	check(not A.valid(invalid),"forged peace rejected")
	invalid=A.initial();invalid.lake_open=true
	check(not A.valid(invalid),"premature gate rejected")
	invalid=ready_state();invalid.inlet_full=1
	check(not A.valid(invalid),"nonboolean gate rejected")
	st=ready_state();A.apply(st,"lake");A.apply(st,"town")
	check(A.apply(st,"reset") and A.flow(st).street==5 and st.clues.size()==3,"reset retains clues")
	# Test the real generated puzzle controls at the common landscape/portrait sizes.
	for viewport_size in [Vector2i(818,320),Vector2i(390,700),Vector2i(1280,720)]:
		var sub:=SubViewport.new()
		sub.size=viewport_size
		root.add_child(sub)
		for stage in [0,2,3,4]:
			var puzzle:=A.initial()
			for i in mini(stage,3):A.apply(puzzle,"clue:"+str(i))
			if stage==4:
				A.apply(puzzle,"inlet");A.apply(puzzle,"town");A.apply(puzzle,"lake")
			var box:=VBoxContainer.new()
			box.size=Vector2(viewport_size.x-36,viewport_size.y-36)
			box.position=Vector2(18,18)
			box.add_theme_constant_override("separation",4)
			sub.add_child(box)
			var heading:=Label.new();heading.text="DAM TROUBLE";box.add_child(heading)
			var events:Array=[]
			A.build(box,puzzle,func(action:String):events.append(action),viewport_size.x<1000,viewport_size.y<395)
			var back:=Button.new();back.text="Back";back.custom_minimum_size.y=42;box.add_child(back)
			await process_frame
			await process_frame
			check(box.get_combined_minimum_size().x<=viewport_size.x-36 and box.get_combined_minimum_size().y<=viewport_size.y-36,"layout "+str(viewport_size)+" stage "+str(stage)+" fit "+str(box.get_combined_minimum_size()))
			var button_key:="BladesAfancClue_"+str(stage) if stage<3 else ("BladesAfancPeace" if stage==4 else "BladesAfancInlet")
			var button:=box.find_child(button_key,true,false) as Button
			check(button!=null and not button.disabled,"real puzzle control "+button_key)
			if button!=null:button.pressed.emit()
			check(events.size()==1,"dispatch via actual control")
			box.free()
		sub.free()
	print("AFANC: unique hydraulic solution, all eight gate combinations, clue gating, peaceful and combat routes, save validation; failures ",failures)
	quit(int(failures>0))
