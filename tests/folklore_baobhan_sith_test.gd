extends SceneTree
const Q:=preload("res://scripts/blades/folklore_baobhan_sith.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:failures+=1;push_error(msg)
func _initialize()->void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	call_deferred("_run")
func _run()->void:
	for mode in Q.MODES:
		for route in ["peace","fight"]:
			var s:=Q.initial()
			check(Q.valid(s) and not Q.apply(s,"peace"),"initial valid and gated")
			check(Q.apply(s,"start:"+mode) and not Q.apply(s,"start:slow"),"mode chosen once")
			for i in Q.TOTAL:
				var action:="beat:%d:%s" % [i,"hit" if i<6 else "miss"]
				check(Q.apply(s,action) and not Q.apply(s,action),"persist indexed beats without double counting")
				check(Q.valid(s),"valid every beat")
				s=JSON.parse_string(JSON.stringify(s))
				check(Q.valid(s),"JSON resume every beat")
			check(s.hits==6 and Q.apply(s,route) and not Q.apply(s,"retry"),"successful route can't change")
			check(Q.valid(s),"route valid")
	var failed:=Q.initial();Q.apply(failed,"start:standard")
	for i in Q.TOTAL:Q.apply(failed,"beat:%d:miss" % i)
	check(not Q.apply(failed,"fight") and not Q.apply(failed,"peace"),"missed dance cannot claim")
	check(Q.apply(failed,"retry") and failed==Q.initial(),"retry clean")
	var invalid:=Q.initial();invalid.route="fight"
	check(not Q.valid(invalid),"reject premature route")
	invalid=Q.initial();invalid.hits=6
	check(not Q.valid(invalid),"reject forged count")
	# UI exercises actual untimed click and timed hit/timeout (no external audio).
	var panel:=VBoxContainer.new();root.add_child(panel)
	var state:=Q.initial()
	var actions:Array=[]
	var dispatch:=func(action:String):actions.append(action)
	Q.build(panel,state,dispatch,true,true)
	panel.find_child("DanceStartUntimed",true,false).pressed.emit()
	check(actions==["start:untimed"],"mode button wired")
	panel.free();panel=VBoxContainer.new();root.add_child(panel)
	Q.apply(state,"start:untimed")
	Q.build(panel,state,dispatch,true,true)
	panel.find_child("DanceArrow0",true,false).pressed.emit()
	panel.find_child("DanceArrow0",true,false).pressed.emit()
	check(actions==["start:untimed","beat:0:hit"],"one tap per current beat")
	panel.free();panel=VBoxContainer.new();root.add_child(panel)
	state=Q.initial();Q.apply(state,"start:standard")
	Q.build(panel,state,dispatch,true,true)
	var cue_deadline:=Time.get_ticks_msec()+1500
	while not panel.get_node("DanceTiming").text.begins_with("NOW") and Time.get_ticks_msec()<cue_deadline:
		await process_frame
	check(panel.get_node("DanceTiming").text.begins_with("NOW"),"timed cue opens before deadline")
	panel.find_child("DanceArrow0",true,false).pressed.emit()
	check(actions[-1]=="beat:0:hit","timed beat hit")
	panel.free();panel=VBoxContainer.new();root.add_child(panel)
	Q.build(panel,state,dispatch,true,true)
	var count_before_timeout:=actions.size()
	var timeout_deadline:=Time.get_ticks_msec()+3000
	while actions.size()==count_before_timeout and Time.get_ticks_msec()<timeout_deadline:
		await process_frame
	check(actions.size()==count_before_timeout+1 and actions[-1]=="beat:0:miss","timer auto misses")
	panel.free()
	# Match the live case's panel margins, title and back control in all supported shapes.
	for shape in [Vector2i(818,320),Vector2i(390,700),Vector2i(1280,720)]:
		var short:bool=shape.y<395
		var compact:bool=shape.x<745 or shape.y<510
		var view:=SubViewport.new();view.size=shape;root.add_child(view)
		var bounds:=MarginContainer.new();view.add_child(bounds);bounds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for edge in ["left","right","top","bottom"]:bounds.add_theme_constant_override("margin_"+edge,10 if compact else 26)
		var stack:=VBoxContainer.new();bounds.add_child(stack)
		for phase in range(5):
			for child in stack.get_children():child.free()
			var pc:=PanelContainer.new();stack.add_child(pc)
			var style:=StyleBoxFlat.new();style.set_content_margin_all(9 if compact else 17)
			pc.add_theme_stylebox_override("panel",style)
			panel=VBoxContainer.new();pc.add_child(panel)
			panel.add_theme_constant_override("separation",3 if short else 6)
			var heading:=Label.new();heading.text="THE LAST DANCE";heading.add_theme_font_size_override("font_size",16 if short else 25);panel.add_child(heading)
			state=Q.initial()
			if phase>0:
				Q.apply(state,"start:"+("untimed" if phase==2 else "slow"))
				if phase>=3:
					for i in Q.TOTAL:Q.apply(state,"beat:%d:%s"%[i,"hit" if phase==4 else "miss"])
			Q.build(panel,state,dispatch,compact,short)
			var back:=Button.new();back.text="Return to cases";back.custom_minimum_size.y=28 if short else 45;panel.add_child(back)
			for i in 3:await process_frame
			var rect:=Rect2(Vector2.ZERO,Vector2(shape)).grow(2)
			for button in panel.find_children("*","Button",true,false):
				check(rect.encloses(button.get_global_rect()),"layout %s phase %d %s %s" % [shape,phase,button.name,button.get_global_rect()])
		view.free()
	print("BAOBHAN SITH: rhythm state, three access modes, retry, two routes, real timers/clicks; failures ",failures)
	quit(int(failures>0))
