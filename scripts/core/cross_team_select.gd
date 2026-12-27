extends Control
## Full-screen shared roster/preset editor. It is usable before either campaign
## starts and cannot grant unlocks or modify campaign progress.
const BattleScreen:=preload("res://scripts/core/cross_battle_screen.gd")
const R:=preload("res://scripts/core/shared_roster.gd")
const P:=preload("res://scripts/core/cross_team_presets.gd")
const Love:=preload("res://scripts/core/save_store.gd")
const Blades:=preload("res://scripts/blades/blades_save.gd")
const GOLD:=Color("#e6c38a")
const PAPER:=Color("#fff6e5")
const QUIET:=Color("#bec7d7")
signal closed
var entries:Array[Dictionary]=[]
var members:Array[String]=[]
var love:Dictionary={}
var blades:Dictionary={}
var filter:="All"
var page:=0
var current_preset:=0
var custom_name:=""
var feedback:=""
var grid:GridContainer
var shell:VBoxContainer
var pitch:=1.0
var card_height:=80.0
var cols:=4
var per_page:=8
var layout_pending:=false
var practice:Control

func _ready()->void:
	name="CrossTeamSelect"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	love=Love.load_save()
	blades=Blades.read()
	entries=R.read_profile()
	_load_preset(0)
	resized.connect(_queue)
	_queue()

func _queue()->void:
	if layout_pending:return
	layout_pending=true
	_build.call_deferred()

func _label(parent:Node,words:String,pt:int,tint:=PAPER)->Label:
	var l:=Label.new()
	l.text=words
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",roundi(pt*pitch))
	l.add_theme_color_override("font_color",tint)
	parent.add_child(l)
	return l

func _button(parent:Node,id:String,words:String,callback:Callable,height:=34)->Button:
	var b:=Button.new()
	b.name=id;b.text=words
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y=height*pitch
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",roundi(13*pitch))
	b.add_theme_color_override("font_color",PAPER)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box:=StyleBoxFlat.new()
		box.bg_color=Color("#18263c") if state=="normal" else (Color("#2b3850") if state!="disabled" else Color("#101522"))
		box.border_color=GOLD if state in ["hover","pressed","focus"] else Color("#596880")
		box.set_border_width_all(maxi(1,roundi(pitch)))
		box.set_corner_radius_all(roundi(5*pitch))
		box.set_content_margin_all(3*pitch)
		b.add_theme_stylebox_override(state,box)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _h(parent:Node)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",roundi(5*pitch))
	parent.add_child(row)
	return row

func _load_preset(index:int)->void:
	current_preset=clampi(index,0,P.COUNT-1)
	var slot:Dictionary=P.read().presets[current_preset]
	members=R.safe_team(entries,slot.members)
	custom_name=str(slot.name)
	feedback="A saved fighter is no longer unlocked." if members.size()!=slot.members.size() else ""
	page=0
	_queue()

func _set_filter(value:String)->void:
	filter=value;page=0;_queue()

func _step(amount:int)->void:
	page+=amount;_queue()

func _choose(id:String)->void:
	if not bool(R.entry(entries,id).get("unlocked",false)):return
	if id in members:members.erase(id)
	elif members.size()<3:members.append(id)
	else:
		feedback="Tap a filled team slot to remove a fighter."
		_queue();return
	feedback="";_queue()

func _remove(index:int)->void:
	if index<members.size():
		members.remove_at(index)
		feedback="";_queue()

func _save()->void:
	var name_text:=custom_name.strip_edges()
	if P.save_preset(current_preset,name_text,members,entries):feedback="Preset %d saved." % (current_preset+1)
	else:feedback="Cannot save this team. Select unlocked fighters; check the preset file."
	_queue()

func _input(event:InputEvent)->void:
	if is_instance_valid(practice):return
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		closed.emit()

func _build()->void:
	layout_pending=false
	if not is_inside_tree() or size.x<1 or size.y<1 or is_instance_valid(practice):return
	for child in get_children():
		remove_child(child);child.queue_free()
	var window:=get_viewport() as Window
	pitch=1.0
	if window!=null:pitch=1.0/clampf(minf(window.size.x/size.x,window.size.y/size.y),.2,1.0)
	var physical:=size/pitch
	var short:=physical.y<430
	var portrait:=physical.x<physical.y*1.22
	var inset:=7.0 if short else 14.0
	var bg:=ColorRect.new();bg.color=Color("#0d1525");add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var margin:=MarginContainer.new();add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,roundi(inset*pitch))
	shell=VBoxContainer.new();shell.add_theme_constant_override("separation",roundi((3 if short else 7)*pitch));margin.add_child(shell)
	_label(shell,"CUSTOM TEAMS",16 if short else 26,GOLD)
	var title:=R.team_name(entries,members)
	var heading:=_label(shell,custom_name if not custom_name.is_empty() else title,13 if short else 19);heading.name="CrossTeamName"
	var slots:=_h(shell)
	for i in 3:
		var selection:=R.entry(entries,members[i]) if i<members.size() else {}
		var btn:=_button(slots,"CrossSlot%d" % i, str(selection.name) if not selection.is_empty() else "+ Slot %d" % (i+1),_remove.bind(i),34 if short else 48)
		if not selection.is_empty():btn.tooltip_text="Tap to remove "+str(selection.name)
	var filters:=_h(shell)
	for value in ["All","Love Beyond","Blades"]:
		var b:=_button(filters,"CrossFilter"+value.replace(" ",""),value,_set_filter.bind(value),29 if short else 37)
		b.disabled=filter==value
	var display:Array=[]
	for row in entries:
		if filter=="All" or row.campaign==filter:display.append(row)
	cols=3 if portrait else (5 if short else 6)
	var rows:=1 if short and not portrait else (2 if short or portrait else 3)
	per_page=cols*rows
	card_height=(60.0 if short else (96.0 if portrait else 110.0))*pitch
	var total:=maxi(1,ceili(float(display.size())/per_page))
	page=clampi(page,0,total-1)
	grid=GridContainer.new();grid.name="CrossRosterGrid";grid.columns=cols
	grid.add_theme_constant_override("h_separation",roundi(5*pitch));grid.add_theme_constant_override("v_separation",roundi(4*pitch))
	shell.add_child(grid)
	for i in range(page*per_page,mini(display.size(),(page+1)*per_page)):
		var row:Dictionary=display[i]
		var available:=bool(row.unlocked)
		var caption:=str(row.name)+"\nLv %d" % int(row.level) if available else "?"
		var card:=_button(grid,"CrossCard_"+str(row.id).replace("/","_"),caption,_choose.bind(str(row.id)),roundi(card_height/pitch))
		card.disabled=not available
		card.tooltip_text=str(row.name)+" · "+str(row.role) if available else "Not unlocked"
		# No silhouette spoilers: locked tiles use the same generic question mark.
		if available and ResourceLoader.exists(row.portrait,"Texture2D"):
			card.icon=load(row.portrait) as Texture2D
			card.expand_icon=true
			card.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
			card.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
			card.add_theme_constant_override("icon_max_width",roundi((35 if short else 68)*pitch))
		if row.id in members:card.text="✓ "+card.text
		card.custom_minimum_size.x=maxf(1,(physical.x-inset*2-5*(cols-1))/cols)*pitch
	var nav:=_h(shell)
	var prev:=_button(nav,"CrossPrev","‹",_step.bind(-1),29 if short else 36);prev.disabled=page==0
	var counter:=_label(nav,"%d / %d" % [page+1,total],13,QUIET);counter.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var next:=_button(nav,"CrossNext","›",_step.bind(1),29 if short else 36);next.disabled=page>=total-1
	var bonds:=R.compatible_bonds(love,blades,entries,members)
	var hint:=feedback if not feedback.is_empty() else ("Bonds: "+", ".join(bonds) if not bonds.is_empty() else "Select up to three unlocked fighters.")
	var note:=_label(shell,hint,11 if short else 14,QUIET);note.name="CrossBondPreview"
	# Full move names remain inspectable on hover/focus, without shrinking
	# the touch controls on short phone viewports.
	note.max_lines_visible=1 if short else 2;note.clip_text=true;note.tooltip_text=hint
	var row:=_h(shell)
	var select:=OptionButton.new();select.name="CrossPresetSelect"
	select.custom_minimum_size.y=(29 if short else 36)*pitch
	for i in P.COUNT:select.add_item("Preset %d" % (i+1),i)
	select.select(current_preset);select.item_selected.connect(_load_preset);row.add_child(select)
	var edit:=LineEdit.new();edit.name="CrossTeamNameInput";edit.placeholder_text=title;edit.text=custom_name;edit.max_length=32;edit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(value:String):custom_name=value)
	row.add_child(edit)
	var save:=_button(row,"CrossSavePreset","Save",_save,29 if short else 36);save.disabled=members.is_empty() or P.blocked()
	var back:=_button(row,"TitleBack","Back",func():closed.emit(),29 if short else 36)
	var training:=_button(row,"CrossPractice","Practice",_practice,29 if short else 36)
	training.disabled=not R.validate_team(entries,members)

func _practice()->void:
	if is_instance_valid(practice) or not R.validate_team(entries,members):return
	for child in get_children():child.hide()
	var screen:=BattleScreen.new()
	screen.love=Love.load_save();screen.blades=Blades.read();screen.members=members.duplicate()
	screen.love_valid=Love.save_block_reason().is_empty();screen.blades_valid=not Blades.is_blocked()
	practice=screen
	screen.closed.connect(func():
		remove_child(screen);screen.queue_free();practice=null;_queue())
	add_child(screen)
