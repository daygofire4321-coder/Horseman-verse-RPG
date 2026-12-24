extends Control
## Compact modal: either a read-only three-slot inspector, or a one-time
## recovery choice with an explicit confirmation. Never modifies a save.
signal closed
signal chosen(who:String,id:String)
const A:=preload("res://scripts/core/love_abilities.gd")
var mode:=""
var rows:Array=[]
var selection:=0
var lead:=""
var picked:=""
var notice:=""
var recent:=""
var _inner:Control

func _ready()->void:
	hide()
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_resize)

func _resize()->void:
	if visible:_render()

func inspect(entries:Array,selected:=0,feedback:="")->void:
	if entries.is_empty():return
	mode="inspect";rows=entries.duplicate(true);selection=clampi(selected,0,rows.size()-1);recent=feedback
	show();_render()

func offer(who:String)->void:
	if who not in A.LEADS:return
	mode="choose";lead=who;picked="";notice="";show();_render()

func fail(message:String)->void:
	notice=message
	if visible:_render()

func dismiss()->void:
	hide();mode="";rows.clear();picked=""
	closed.emit()

func _select(index:int)->void:
	selection=clampi(index,0,maxi(0,rows.size()-1));_render()

func _pick(id:String)->void:
	picked=id;notice="";_render()

func _confirm()->void:
	if mode=="choose" and not picked.is_empty():chosen.emit(lead,picked)

func _text(parent:Node,text_:String,points:int,tint:Color=Color("#f6e9d5"))->Label:
	var label:=Label.new()
	label.text=text_;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label);return label

func _button(parent:Node,title:String,action:Callable,height:int)->Button:
	var b:=Button.new();b.text=title;b.custom_minimum_size.y=height;b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size",14 if height<40 else 16)
	b.pressed.connect(action);parent.add_child(b);return b

func _render()->void:
	if is_instance_valid(_inner):
		remove_child(_inner);_inner.queue_free()
	var dims:=get_viewport_rect().size
	var short:=dims.y<435
	var compact:=dims.x<745 or short
	var veil:=ColorRect.new();veil.color=Color("#151926ef");veil.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(veil);veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_inner=veil
	var center:=CenterContainer.new();veil.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new();panel.custom_minimum_size.x=minf(700,dims.x-20)
	var style:=StyleBoxFlat.new();style.bg_color=Color("#20273b");style.border_color=Color("#a98d61")
	style.set_content_margin_all(8 if short else 14);style.set_border_width_all(2);style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel",style);center.add_child(panel)
	var body:=VBoxContainer.new();body.add_theme_constant_override("separation",4 if short else 8);panel.add_child(body)
	var gold:=Color("#f6ce8e")
	var quiet:=Color("#c5d5e5")
	if mode=="choose":
		_text(body,lead.capitalize()+"  •  A FRAGMENT OF POWER",18 if compact else 25,gold).name="LoveInheritanceTitle"
		_text(body,"Level 2: recover one of your three original abilities. Weakened form; this choice is permanent.",12 if short else 15,quiet)
		for a in A.full_options(lead):
			var id:=str(a.id)
			var choice:=_button(body,("✓  " if picked==id else "")+str(a.name)+"\n"+str(a.description),_pick.bind(id),43 if short else 62)
			choice.name="LoveInheritedOption_"+id
			if picked==id:choice.add_theme_color_override("font_color",gold)
		if not notice.is_empty():_text(body,notice,12,Color("#ffbdaf"))
		var footer:=HBoxContainer.new();body.add_child(footer)
		var confirm:=_button(footer,"Keep this power",_confirm,31 if short else 44);confirm.name="LoveConfirmInheritance";confirm.disabled=picked.is_empty();confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var later:=_button(footer,"Later",dismiss,31 if short else 44);later.name="LoveDeferInheritance";later.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		_text(body,"INNATE ABILITIES  •  3 SLOTS",18 if compact else 24,gold).name="LoveAbilityTitle"
		var picker:=OptionButton.new();picker.name="LoveAbilityCombatant";picker.fit_to_longest_item=false
		picker.custom_minimum_size.y=30 if short else 40
		for i in rows.size():picker.add_item(str(rows[i].name),i)
		picker.select(selection);picker.item_selected.connect(_select);body.add_child(picker)
		var record:Dictionary=rows[selection]
		var slots:=A.slots(record.unit,bool(record.get("enemy",false)))
		for i in A.SLOT_COUNT:
			var card:=PanelContainer.new();card.name="LoveAbilitySlot_"+str(i);body.add_child(card)
			var bg:=StyleBoxFlat.new();bg.bg_color=Color("#303b52") if not slots[i].is_empty() else Color("#272f42")
			bg.set_corner_radius_all(3);bg.set_content_margin_all(5 if short else 8);card.add_theme_stylebox_override("panel",bg)
			var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",1);card.add_child(stack)
			if slots[i].is_empty():_text(stack,"%d  •  EMPTY" % (i+1),13,quiet)
			else:
				_text(stack,"%d  •  %s" % [i+1,str(slots[i].name)],14 if compact else 18,gold)
				_text(stack,str(slots[i].description),12 if short else 15,quiet)
		if not recent.is_empty():
			var log:=_text(body,recent,11 if short else 13,gold);log.tooltip_text=recent;log.max_lines_visible=1 if short else 2;log.clip_text=true
		var done:=_button(body,"Close",dismiss,30 if short else 44);done.name="LoveAbilityClose"
