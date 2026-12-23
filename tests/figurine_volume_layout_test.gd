extends SceneTree
const Game:=preload("res://scenes/prototype_story_v29.tscn")
const Save:=preload("res://scripts/core/save_store.gd")
const F:=preload("res://scripts/core/figurines.gd")
func _initialize()->void:run.call_deferred()
func settle(n:int=8):
	for i in n:await process_frame
func run():
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1":quit(1);return
	for resolution in [Vector2i(1280,720),Vector2i(740,380),Vector2i(360,640)]:
		var d:=Save.new_save()
		d.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":100},"home_projects":{"stage":5},"interludes":{"homestead_asmodeus":{"gardening_sessions":3},"homestead_haniel":{"woodwork_sessions":24}}}
		assert(Save.write_save(F.build(d)))
		var vp:=SubViewport.new();vp.size=resolution;root.add_child(vp)
		var g=Game.instantiate();vp.add_child(g);g.selected_campaign="love_beyond";g._enter_homestead("haniel");await settle()
		g._figure_volume_open();await settle(12)
		var lab=g._volume_lab
		if resolution.x<resolution.y:
			assert(lab.scale.x>=.49 and lab.size.y>lab.size.x)
		for control in lab.find_children("*","Control",true,false):
			if control is Button or control is LineEdit or control is OptionButton:
				if not control.is_visible_in_tree():continue
				var rect:=Rect2(control.get_global_transform()*Vector2.ZERO,control.size*lab.scale)
				assert(Rect2(Vector2.ZERO,Vector2(resolution)).grow(3).encloses(rect),"Control outside physical viewport: "+str(control.name)+" "+str(rect))
		for btn in lab.rack_buttons:
			var rect:Rect2=Rect2(btn.get_global_transform()*Vector2.ZERO,btn.size*lab.scale)
			assert(Rect2(Vector2.ZERO,Vector2(resolution)).grow(3).encloses(rect))
		var pick:Button=lab.rack_buttons[0]
		var point:Vector2=pick.get_global_transform()*(pick.size*.5)
		for pressed in [true,false]:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.global_position=point;e.position=point;e.pressed=pressed;vp.push_input(e,true);await settle(2)
		assert(lab.held_tool==0)
		var p:Vector2=lab.container.get_global_transform()*lab.camera.unproject_position(Vector3(-.7,.5,1))
		for pressed in [true,false]:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.global_position=p;e.position=p;e.pressed=pressed;vp.push_input(e,true);await settle(2)
		assert(lab.removed>0)
		print("Actual tool pick and stroke fit ",resolution," scale ",lab.scale," removed ",lab.removed)
		vp.free()
	print("PASS volume layout")
	quit()
