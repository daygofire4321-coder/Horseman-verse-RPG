extends Control
## Actual interactive mixed-party test arena, launched from Roster & Teams.
const X:=preload("res://scripts/core/cross_battle.gd")
const CR:=preload("res://scripts/core/cross_battle_roster.gd")
const BC:=preload("res://scripts/blades/bond_cinematic.gd")
const MoveFx:=preload("res://scripts/core/cross_move_fx.gd")
const Facing:=preload("res://scripts/core/sprite_facing.gd")
const Motion:=preload("res://scripts/core/enemy_sprite_motion.gd")
const Audio:=preload("res://scripts/core/combat_audio.gd")
const LC:=preload("res://scripts/core/bond_cinematic.gd")
const GOLD:=Color("#e8c18a")
const PAPER:=Color("#fff4df")
signal closed
var love:Dictionary
var blades:Dictionary
var members:Array
var love_valid:=true
var blades_valid:=true
var battle:X
var mode:="normal"
var stage:=0
var selected:=""
var page:=0
var pending:=false
var locked:=false
var pitch:=1.0
var shell:VBoxContainer
var note:Label
var field:BoxContainer
var sprites:Dictionary={}
var visual:Control

func _ready()->void:
	name="CrossBattleScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(_queue)
	_queue()

func _queue()->void:
	if pending:return
	pending=true
	_build.call_deferred()

func _h(parent:Node)->HBoxContainer:
	var r:=HBoxContainer.new();r.add_theme_constant_override("separation",roundi(4*pitch));parent.add_child(r);return r

func _label(parent:Node,value:String,pt:int,color:=PAPER)->Label:
	var l:=Label.new();l.text=value;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;l.add_theme_font_size_override("font_size",roundi(pt*pitch));l.add_theme_color_override("font_color",color)
	parent.add_child(l);return l

func _button(parent:Node,id:String,value:String,callback:Callable,h:=31)->Button:
	var b:=Button.new();b.name=id;b.text=value;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;b.custom_minimum_size.y=h*pitch
	b.add_theme_font_size_override("font_size",roundi(12*pitch))
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box:=StyleBoxFlat.new();box.bg_color=Color("#182840") if state=="normal" else (Color("#303d50") if state!="disabled" else Color("#101520"))
		box.border_color=GOLD if state in ["hover","focus","pressed"] else Color("#536782")
		box.set_border_width_all(maxi(1,roundi(pitch)));box.set_corner_radius_all(roundi(5*pitch));box.set_content_margin_all(2*pitch)
		b.add_theme_stylebox_override(state,box)
	b.pressed.connect(callback);parent.add_child(b);return b

func _tex(path:String)->Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path,"Texture2D") else null

func _start()->void:
	battle=X.new()
	if not battle.configure(love,blades,members,mode,stage,love_valid,blades_valid):battle=null;return
	selected="";page=0;_queue()

func _pick_mode(m:String)->void:
	mode=m;_queue()
func _pick_stage(i:int)->void:
	stage=i;_queue()
func _exit()->void:
	if locked:return
	closed.emit()

func _input(event:InputEvent)->void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if locked:return
		if not selected.is_empty():selected="";_queue()
		else:_exit()

func _select(id:String)->void:
	if locked or battle.actor().is_empty():return
	match id:
		"activate","cross_guard":
			_act(id,null)
		"cover":
			selected=id;_queue()
		_:
			if id.begins_with("bond:"):
				for b in battle.bonds:
					if b.id==id.substr(5) and b.get("target")=="all":_act(id,null);return
			var m:=battle.move(id)
			if str(m.get("kind","")) in ["guard","ward","observe","command"]:_act(id,null)
			elif m.get("all_enemies",false):_act(id,battle.enemy_slots()[0])
			else:selected=id;_queue()

func _act(id:String,target:Variant)->void:
	if locked:return
	var actor:=str(battle.actor().get("key",""))
	var actor_before:Dictionary=battle.actor().duplicate(true)
	var previous:Dictionary={}
	var foe_before:Dictionary={}
	for key in battle.team:previous[key]=int(battle.fighters[key].hp)
	for i in battle.foes.size():foe_before[i]=int(battle.foes[i].hp)
	if not battle.perform(id,target):return
	selected="";page=0
	var bond:Dictionary=battle.last.get("bond",{})
	var reduced:=bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false))
	if not bond.is_empty():
		locked=true
		if bond.native_source=="blades":
			visual=BC.show_on(self,str(bond.id),3.6,reduced)
			await get_tree().create_timer(2.1 if not reduced else 1.1).timeout
		else:
			var cut:=LC.new()
			add_child(cut)
			visual=cut
			var definition:=bond.duplicate(true)
			definition.partners=bond.partners.map(func(k):return battle.fighters[k].id)
			var lead:=_tex(CR.sprite(battle.fighters[bond.partners[0]]))
			var partner:=_tex(CR.sprite(battle.fighters[bond.partners[1]]))
			var enemy_deltas:Dictionary={}
			var ally_deltas:Dictionary={}
			var enemy_labels:Array=[]
			var ally_labels:Array=[]
			for i in battle.foes.size():
				enemy_deltas[i]=int(battle.foes[i].hp)-int(foe_before[i]);enemy_labels.append(battle.foes[i].name)
			for i in battle.team.size():
				var k:Variant=battle.team[i]
				ally_deltas[i]=int(battle.fighters[k].hp)-int(previous[k]);ally_labels.append(battle.fighters[k].name)
			cut.show_bond(definition,{"lead":lead,"partner":partner},{"enemy_deltas":enemy_deltas,"ally_deltas":ally_deltas,"enemy_labels":enemy_labels,"ally_labels":ally_labels})
			await cut.closed
		if not is_inside_tree():return
		if is_instance_valid(visual):visual.queue_free()
		locked=false
	else:
		var sound:="guard" if id in ["cross_guard","cover","activate"] else ("heal" if target is String else "impact")
		Audio.play_named(self,sound,"impact")
	if bond.is_empty() and not reduced and sprites.has(actor) and is_instance_valid(sprites[actor]):
		locked=true
		var sprite:TextureRect=sprites[actor]
		var start:=sprite.get_global_rect().get_center()-get_global_rect().position
		var hit_points:Array[Vector2]=[]
		var damage:=0
		for i in battle.foes.size():
			var delta:=int(foe_before[i])-int(battle.foes[i].hp)
			if delta>0 and sprites.has(i):
				hit_points.append(sprites[i].get_global_rect().get_center()-get_global_rect().position);damage+=delta
		if hit_points.is_empty() and target is String and sprites.has(target):hit_points.append(sprites[target].get_global_rect().get_center()-get_global_rect().position)
		MoveFx.play(self,actor_before,id,start,hit_points,pitch,damage)
		var base:=sprite.position
		var tween:=create_tween()
		tween.tween_property(sprite,"position",base+Vector2(16*pitch,0),.09)
		tween.tween_property(sprite,"position",base,.15)
		tween.tween_interval(.27)
		await tween.finished
		locked=false
	_queue()

func _target(key:Variant)->void:
	if selected.is_empty() or locked:return
	_act(selected,key)

func _turn_page(step:int)->void:
	page+=step;_queue()

func _card(parent:Node,u:Dictionary,key:Variant,enemy:bool,compact:bool)->void:
	var wrap:=VBoxContainer.new();wrap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation",1);parent.add_child(wrap)
	var title:=str(u.name)
	if not enemy and battle.actor().get("key")==key:title="▶ "+title
	var head:=_label(wrap,title,10 if compact else 14,GOLD if not enemy and battle.actor().get("key")==key else PAPER)
	head.max_lines_visible=1;head.clip_text=true;head.tooltip_text=title
	if not enemy:
		var abilities:=battle.blade_passives.slots(str(key)) if u.source=="blades" else preload("res://scripts/core/love_abilities.gd").slots(u)
		for ability in abilities:
			if not ability.is_empty():head.tooltip_text+="\n"+str(ability.name)+": "+str(ability.description)
	var hp:=ProgressBar.new();hp.min_value=0;hp.max_value=float(u.max_hp);hp.value=float(u.hp);hp.show_percentage=false;hp.custom_minimum_size.y=6*pitch
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("#c65563") if enemy else Color("#6cba99")
	hp.add_theme_stylebox_override("fill",fill);wrap.add_child(hp)
	var status:="%d/%d" % [int(u.hp),int(u.max_hp)]
	if not enemy and not str(u.get("mode","")).is_empty():status+=" · %s" % ("Mode %d" % int(u.active) if int(u.active)>0 else "%d%%" % int(u.gauge))
	if enemy and int(u.hp)>0 and battle.marks.has(key):status+=" → "+str(battle.fighters[battle.marks[key]].name).split(" ")[0]
	var status_label:=_label(wrap,status,10 if compact else 12);status_label.max_lines_visible=1;status_label.clip_text=true
	var art:=TextureRect.new();art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical=Control.SIZE_EXPAND_FILL;art.custom_minimum_size.y=(40 if compact else 80)*pitch
	var path:="res://assets/blades/practice/%s.png" % u.id if enemy and u.source=="blades" else ("res://assets/love_beyond/pixel_battles/%s.png" % ("bandit_knife" if u.id=="bandit_dagger" else u.id) if enemy else CR.sprite(u))
	if enemy and u.id=="bandit_shield":path="res://assets/love_beyond/pixel_battles/variants/explore_bandit_sword_shield.png"
	art.texture=_tex(path);art.visible=int(u.hp)>0;wrap.add_child(art);sprites[key]=art
	if u.source=="love":Facing.set_direction(art,-1.0 if enemy else 1.0)
	if not bool(ProjectSettings.get_setting("paleverse/accessibility/reduced_motion",false)):
		Motion.configure(art,str(u.id),0,-1.0 if enemy else 1.0,false)
		# Blades' enemy art is authored leftward; the native player art faces right.
		if u.source=="blades":art.flip_h=false
	var available:=false
	if not selected.is_empty() and not battle.actor().is_empty() and int(u.hp)>0:
		if selected=="cover":available=not enemy and key!=battle.actor().key
		elif selected.begins_with("bond:"):available=enemy
		else:available=(str(battle.move(selected).get("kind",""))=="heal")!=enemy
	var b:=_button(wrap,"CrossTarget_"+str(key).replace("/","_"),"Target" if available else ("KO" if int(u.hp)<=0 else ("Enemy" if enemy else "Ally")),_target.bind(key),24 if compact else 30)
	b.disabled=not available

func _build()->void:
	pending=false
	if not is_inside_tree() or size.x<1 or size.y<1 or locked:return
	for child in get_children():
		if child is AudioStreamPlayer:continue
		remove_child(child);child.queue_free()
	sprites.clear()
	var win:=get_viewport() as Window
	pitch=1.0 if win==null else 1.0/clampf(minf(win.size.x/size.x,win.size.y/size.y),.2,1.0)
	var physical:=size/pitch
	var compact:=physical.y<440 or physical.x<460
	var bg:=ColorRect.new();bg.color=Color("#101a2a");add_child(bg);bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var margin:=MarginContainer.new();add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,roundi((5 if compact else 12)*pitch))
	shell=VBoxContainer.new();shell.add_theme_constant_override("separation",roundi((2 if compact else 6)*pitch));margin.add_child(shell)
	var top:=_h(shell)
	_label(top,"CUSTOM TEAM • PRACTICE",15 if compact else 22,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(top,"CrossBattleBack","Back",_exit,27 if compact else 36)
	if battle==null:
		_label(shell,"Choose a practice encounter. All fighters use their earned moves; no campaign rewards or injuries.",12 if compact else 17)
		for i in X.STAGES.size():
			var b:=_button(shell,"CrossStage%d"%i,X.STAGES[i],_pick_stage.bind(i));b.disabled=i==stage
		var modes:=_h(shell)
		for m in X.MODES:
			var b:=_button(modes,"CrossMode_"+m,m.capitalize(),_pick_mode.bind(m));b.disabled=m==mode
		_button(shell,"CrossStartBattle","Start",_start,34 if compact else 45)
		return
	var header:="%s • %s • Round %d" % [X.STAGES[stage],mode.capitalize(),battle.round_number]
	if stage==2:header+=" • "+["", "Gathering strength","Armored shell","Exposed • sweep"][1+(battle.round_number-1)%3]
	_label(shell,header,11 if compact else 16)
	if physical.x<460 and physical.y>=500:
		field=VBoxContainer.new();shell.add_child(field)
	else:field=_h(shell)
	field.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var bgtex:=_tex("res://assets/love_beyond/pixel_battles/forest_clearing.png")
	if bgtex!=null:
		var back:=TextureRect.new();back.texture=bgtex;back.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;back.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(back);move_child(back,1);back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);back.modulate=Color(0.4,0.46,0.56,.75);back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var ally_side:=_h(field);ally_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ally_side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for k in battle.team:_card(ally_side,battle.fighters[k],k,false,compact)
	var foe_side:=_h(field);foe_side.size_flags_horizontal=Control.SIZE_EXPAND_FILL;foe_side.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for i in battle.foes.size():_card(foe_side,battle.foes[i],i,true,compact)
	note=_label(shell,battle.log_text.replace("\n"," • "),11 if compact else 15);note.max_lines_visible=2;note.clip_text=true;note.tooltip_text=battle.log_text
	if not battle.outcome.is_empty():
		_label(shell,battle.outcome.to_upper()+" • Practice complete",15 if compact else 24,GOLD)
		_button(shell,"CrossRematch","Rematch",_start)
		return
	var actor:=battle.actor()
	var status_line:="Choose target" if not selected.is_empty() else "%s's turn" % actor.name
	var caption:=_label(shell,status_line,11 if compact else 16,GOLD);caption.max_lines_visible=1;caption.clip_text=true
	if not selected.is_empty():
		_button(shell,"CrossCancelTarget","Cancel target",func():selected="";_queue(),28)
		return
	var options:Array=[]
	for m in battle.moves():
		var reason:=battle.reason(m)
		options.append({"id":m.id,"name":m.name,"reason":reason})
	options.append({"id":"cover","name":"Guard Ally","reason":"No ally" if battle.living().size()<2 else ""})
	if not str(actor.mode).is_empty():options.append({"id":"activate","name":actor.mode+" (%d%%)" % int(actor.gauge),"reason":"" if battle.can_activate() else "Not charged"})
	for b in battle.bonds:
		if actor.key in b.partners:options.append({"id":"bond:"+str(b.id),"name":str(b.name)+" %d%%"%int(b.gauge),"reason":"" if battle.bond_ready(b) else "Not ready"})
	var per_page:=6 if compact else 8
	var max_page:=maxi(0,ceili(float(options.size())/per_page)-1)
	page=clampi(page,0,max_page)
	var grid:=GridContainer.new();grid.columns=3 if compact else 4;grid.add_theme_constant_override("h_separation",roundi(3*pitch));grid.add_theme_constant_override("v_separation",roundi(3*pitch));shell.add_child(grid)
	for i in range(page*per_page,mini(options.size(),(page+1)*per_page)):
		var o:Dictionary=options[i]
		var label:=str(o.name)
		if not str(o.reason).is_empty():label+="\n"+str(o.reason)
		var b:=_button(grid,"CrossAction_"+str(o.id).replace(":","_"),label,_select.bind(str(o.id)),30 if compact else 40)
		b.disabled=not str(o.reason).is_empty()
		var move:=battle.move(str(o.id))
		if not move.is_empty():
			b.tooltip_text="%s • Base %d • Cooldown %d" % [move.name,int(move.power),int(move.cooldown)]
		b.custom_minimum_size.x=maxf(1,(physical.x-28-3*(grid.columns-1))/grid.columns)*pitch
	var nav:=_h(shell)
	_button(nav,"CrossActionPrev","‹",_turn_page.bind(-1),25).disabled=page==0
	_label(nav,"%d / %d" % [page+1,max_page+1],11).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(nav,"CrossActionNext","›",_turn_page.bind(1),25).disabled=page==max_page
