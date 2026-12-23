extends SceneTree
const Game := preload("res://scenes/prototype_story_v29.tscn")
const Slots := preload("res://scripts/core/save_slots.gd")
const Save := preload("res://scripts/core/save_store.gd")
const Blades := preload("res://scripts/blades/blades_save.gd")
const Archive := preload("res://scripts/core/vn_archive.gd")
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool,note: String) -> void:
	if not ok:
		failures+=1
		push_error(note)
func _frames() -> void:
	for i in 6: await process_frame
func _node(game: Node,id: String) -> Control:
	return game.find_child(id,true,false) as Control
func _tap(view: SubViewport,button: Control) -> void:
	_check(button != null and button.is_visible_in_tree(),"Clickable target")
	if button==null or not button.is_visible_in_tree(): return
	_check(Rect2(Vector2.ZERO,Vector2(view.size)).grow(2).encloses(button.get_global_rect()),"Fits %s: %s" % [button.name,button.get_global_rect()])
	var point:=button.get_global_rect().get_center()
	for down in [true,false]:
		var input:=InputEventMouseButton.new()
		input.button_index=MOUSE_BUTTON_LEFT
		input.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		input.position=point
		input.global_position=point
		input.pressed=down
		view.push_input(input,true)
	await _frames()
func _advance_line(view: SubViewport,game: Node) -> void:
	for i in 8:
		var next:=_node(game,"DialogueNextPage") as Button
		if next==null or not next.is_visible_in_tree() or next.disabled: break
		await _tap(view,next)
	await _tap(view,game.action_row.get_child(0))
func _advance_blades(view: SubViewport,game: Node) -> void:
	for i in 7:
		var next:=_node(game,"BladesTextNext") as Button
		if next==null or not next.is_visible_in_tree() or next.disabled: break
		await _tap(view,next)
	await _tap(view,_node(game,"BladesAdvance"))

func _run() -> void:
	if OS.get_environment("PALEVERSE_ISOLATED_TEST")!="1" or OS.get_environment("XDG_DATA_HOME").is_empty():
		quit(1)
		return
	Slots.select(1)
	var first:=Save.new_save()
	first.campaigns["love_beyond"]={"opening_parts_completed":9,"economy":{"gold":81}}
	_check(Save.write_save(first),"Seed legacy save slot")
	var original:=FileAccess.get_file_as_string(Save.SAVE_PATH)
	var b:=Blades.initial()
	b.checkpoint="before_the_bakery"
	_check(Blades.write(b),"Seed independent legacy Blades")
	var original_blades:=FileAccess.get_file_as_string(Blades.PATH)
	Slots.select(2)
	var second:=Save.new_save()
	second.campaigns["love_beyond"]={"opening_parts_completed":4,"economy":{"gold":17}}
	_check(Save.write_save(second),"Save slot 2 separately")
	_check(Blades.write(Blades.initial()),"Independent Blades slot 2")
	Archive.note("love_beyond","s2","Narrator","Slot two memory")
	Slots.select(1)
	_check(Archive.history("love_beyond").is_empty(),"Slot 1 VN archive independent")
	var bad:=FileAccess.open(Slots.file_path(Save.SAVE_PATH,3),FileAccess.WRITE)
	bad.store_string("{bad")
	bad.close()
	var view:=SubViewport.new()
	view.size=Vector2i(1280,720)
	root.add_child(view)
	var game=Game.instantiate()
	view.add_child(game)
	await _frames()
	await _tap(view,_node(game,"TitleSaveSlots"))
	await _tap(view,_node(game,"TitleSlot2"))
	_check(Slots.active==2 and game.save_data.campaigns.love_beyond.economy.gold==17,"Actual slot 2 selection loads its data")
	_check(Blades.read().checkpoint=="","Blades stays in same selected profile")
	await _tap(view,_node(game,"TitleSaveSlots"))
	_check("Protected" in (_node(game,"TitleSlot3") as Button).text,"Corrupt slot labeled protected")
	await _tap(view,_node(game,"TitleSlot3"))
	_check(Save.save_block_reason()!="" and not Save.write_save(Save.new_save()),"Corrupt slot cannot be overwritten")
	await _tap(view,_node(game,"TitleSaveSlots"))
	await _tap(view,_node(game,"TitleSlot1"))
	_check(FileAccess.get_file_as_string(Save.SAVE_PATH)==original and FileAccess.get_file_as_string(Blades.PATH)==original_blades,"Slot switching preserves both legacy files")
	# Actual story entry and acknowledgment of first two lines; read skip must
	# stop at the third unread line, even if it wraps into several pages.
	game.selected_campaign="love_beyond"
	game._start_story_at_title("PART FIVE")
	await _frames()
	await _advance_line(view,game)
	var first_index:int=game.event_index
	var first_key:String=game._vn_current_key
	_check(not Archive.was_read("love_beyond",first_key),"Newly displayed line not marked read")
	await _advance_line(view,game)
	_check(Archive.was_read("love_beyond",first_key),"Acknowledged text marked read")
	await _advance_line(view,game)
	var unread_index:int=game.event_index
	game._start_story_at_title("PART FIVE")
	await _frames()
	await _advance_line(view,game)
	_check(game.event_index==first_index,"Returned to same line")
	await _tap(view,_node(game,"VNSkipRead"))
	_check(game.event_index==unread_index,"Skip Read stops at first unread line")
	for shape in [Vector2i(1280,720),Vector2i(360,640),Vector2i(818,360),Vector2i(320,420)]:
		view.size=shape
		await _frames()
		var before:int=game.event_index
		await _tap(view,_node(game,"VNHistory"))
		_check(_node(game,"VNHistoryText")!=null,"History is actual viewed text")
		await _tap(view,_node(game,"VNArchiveBack"))
		_check(game.event_index==before,"History never advances story")
	# Auto manually ticked through the same callback used by its timer.
	view.size=Vector2i(1280,720)
	await _frames()
	for i in 8:
		var next:=_node(game,"DialogueNextPage") as Button
		if next==null or not next.is_visible_in_tree() or next.disabled: break
		await _tap(view,next)
	var auto_before:int=game.event_index
	await _tap(view,_node(game,"VNAuto"))
	await _tap(view,_node(game,"VNAuto"))
	await _tap(view,_node(game,"VNAuto"))
	await create_timer(1.25).timeout
	_check(game.event_index==auto_before+1,"Real one-second auto timer advances ordinary dialogue")
	game._vn_cancel_auto()
	var events:Array=game.story_events
	for i in range(events.size()-1):
		if events[i].get("kind")=="line" and not game._secret_anchor(events[i+1]).is_empty():
			game.event_index=i
			game._show_event()
			await _frames()
			game._vn_speed=3
			game._vn_tick()
			_check(game.event_index==i and game._vn_speed==0,"Auto stops before secret choice")
			break
	# Deliberate foreground artwork only, not ordinary backgrounds.
	_check(Archive.gallery("love_beyond").is_empty(),"Ordinary story backgrounds aren't discoveries")
	for i in range(events.size()):
		var beat:Dictionary=events[i]
		if beat.get("kind")=="line" and bool(beat.get("visual_clean_plate",false)):
			game.event_index=i
			game._show_event()
			await _frames()
			var art:=Archive.gallery("love_beyond")
			if not art.is_empty():
				_check(art.size()==1 and art[0].path.contains("curated_chapters"),"Only viewed authored art appears")
				game._vn_open_archive("love_beyond",true)
				await _frames()
				_check(_node(game,"VNDiscoveredImage")!=null,"Gallery renders viewed texture")
				await _tap(view,_node(game,"VNArchiveBack"))
				break
	_check(not Archive.gallery("love_beyond").is_empty(),"A real story illustration was discovered")
	game._show_menu()
	game._show_title_home()
	game._open_campaign("blades")
	await _frames()
	var blades=game._blades_opening
	blades._open_story()
	await _frames()
	_check(not Archive.history("blades").is_empty(),"Blades has independent viewed dialogue")
	await _tap(view,_node(game,"BladesVNHistory"))
	_check(_node(game,"VNHistoryText")!=null,"Blades history works")
	await _tap(view,_node(game,"VNArchiveBack"))
	_check(Archive.history("love_beyond").size()>0 and Archive.history("blades").size()>0,"Both archives remain separate")
	# A normal dialogue stretch in the authored Calysta opening.
	blades.page_index=1
	blades._render()
	await _frames()
	await _advance_blades(view,game)
	await _advance_blades(view,game)
	var blade_unread:int=blades.page_index
	blades.page_index=1
	blades._render()
	await _frames()
	await _tap(view,_node(game,"BladesVNSkipRead"))
	_check(blades.page_index==blade_unread,"Blades Skip Read stops on first unread line")
	var auto_start:int=blades.page_index
	await _tap(view,_node(game,"BladesVNAuto"))
	blades._vn_tick(blades._vn_token,blades.generation)
	_check(blades.page_index==auto_start+1,"Blades auto callback advances dialogue")
	blades.page_index=4 # Next beat is a bespoke gameplay/action choice.
	blades._render()
	await _frames()
	blades._vn_speed=3
	blades._vn_schedule()
	_check(blades._vn_speed==0,"Blades auto stops before custom action")
	print("VN essentials: %d failures"%failures)
	quit(1 if failures else 0)
