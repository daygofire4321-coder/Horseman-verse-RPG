extends SceneTree
const N:=preload("res://scripts/blades/folklore_nurikabe.gd")
var failures:=0
var dispatched:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1;push_error(msg)
func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	call_deferred("_run")
func _run()->void:
	var st:=N.initial()
	check(N.valid(st) and st.visited==[N.START] and st.walls.is_empty(),"start: no hidden walls discovered")
	var snapshot:=st.duplicate(true)
	check(not N.apply(st,"south") and not N.apply(st,"west") and not N.apply(st,"invalid") and st==snapshot,"off-grid/invalid commands ignored")
	check(N.apply(st,"east") and st.position==21 and st.visited.size()==2,"valid move reveals tile")
	check(N.apply(st,"north") and st.position==21 and st.bumps==1 and st.walls==["16:21"],"bump discovers exactly one wall")
	check(N.apply(st,"north") and st.walls.size()==1 and st.bumps==2,"repeat bump no duplicate wall")
	check(N.apply(st,"hint") and st.hints==1 and st.last_event=="hint" and st.visited.size()==2,"hints don't teleport or expose walls")
	var json:Variant=JSON.parse_string(JSON.stringify(st))
	check(json is Dictionary and N.valid(json),"JSON roundtrip")
	st=json
	check(N.apply(st,"west") and N.apply(st,"east") and st.visited.size()==2 and N.valid(st),"Revisit mapped JSON float IDs without duplicate cells")
	var bad:=st.duplicate(true);bad.walls.append("20:21")
	check(not N.valid(bad),"reject known open edge")
	bad=st.duplicate(true);bad.walls.append("0:1")
	check(not N.valid(bad),"reject unexplored wall")
	bad=st.duplicate(true);bad.visited.append(4)
	check(not N.valid(bad),"reject false completion")
	bad=st.duplicate(true);bad.visited.append(21)
	check(not N.valid(bad),"reject duplicate visited")
	bad=st.duplicate(true);bad.position=23
	check(not N.valid(bad),"reject position outside mapped ground")
	for i in 50:
		if st.route!="":break
		var dir:=N.next_hint(int(st.position))
		check(dir!="" and N.apply(st,dir) and st.last_event!="bump" and N.valid(st),"hint gives legal next step to exit")
	check(st.route=="peace" and st.position==N.EXIT,"maze can be completed using incremental hints")
	snapshot=st.duplicate(true)
	check(not N.apply(st,"hint") and not N.apply(st,"north") and st==snapshot,"solved state immutable")
	for start in range(25):
		var pos:=start
		for i in range(25):
			if pos==N.EXIT:break
			var d:=N.next_hint(pos)
			check(d!="","each cell can reach exit")
			if d=="":break
			var target:=N._neighbor(pos,d)
			check(N.OPEN.has(N._edge(pos,target)),"hint never crosses wall")
			pos=target
		check(pos==N.EXIT,"exit reachable from %d"%start)
	# Own view entrypoint: exercise actual dispatched button signal and check
	# compact sizing without assuming a physical display exists in CI.
	for config in [[818,320,true,true],[390,700,true,false],[1280,720,false,false]]:
		var vp:=SubViewport.new();vp.size=Vector2i(config[0],config[1]);root.add_child(vp)
		var panel:=VBoxContainer.new();panel.size=Vector2(config[0]-36,config[1]-100);vp.add_child(panel)
		dispatched.clear()
		N.build(panel,N.initial(),func(action:String):dispatched.append(action),config[2],config[3])
		await process_frame
		await process_frame
		var bounds:=panel.get_combined_minimum_size()
		check(bounds.x<=config[0]-36 and bounds.y<=config[1]-100,"puzzle fits %s: %s"%[str(config),str(bounds)])
		var e:Button=panel.find_child("Nurikabe_east",true,false)
		var n:Button=panel.find_child("Nurikabe_north",true,false)
		var s:Button=panel.find_child("Nurikabe_south",true,false)
		var h:Button=panel.find_child("NurikabeHint",true,false)
		check(e!=null and n!=null and s!=null and h!=null,"direction/hint inputs exist")
		if e!=null and n!=null and s!=null and h!=null:
			check(not n.disabled and not e.disabled and s.disabled,"directions accurately reflect map bounds")
			e.pressed.emit();h.pressed.emit()
			check(dispatched==["east","hint"],"touch/click path emits saveable actions")
		vp.queue_free()
		await process_frame
	print("NURIKABE: state, incremental walls, all 25 escape routes, JSON, mobile/desktop buttons; failures ",failures)
	quit(int(failures>0))
