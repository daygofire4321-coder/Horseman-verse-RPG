extends Control
const WorkAudio:=preload("res://scripts/core/combat_audio.gd")
var _contact_sound_ms:=-1000
signal save_requested(payload:Dictionary)
signal exit_requested(snapshot:Dictionary)
signal checkpoint_requested(snapshot:Dictionary)
var in_game:=false
var practice_fixture:=false
var allowed_materials:Array[bool]=[true,true,true]
var allowed_parts:Array=[]
var material_costs:Array[String]=["1 timber","4 gold","8 gold"]
var initial_snapshot:Dictionary={}
var collect_button:Button
var name_input:LineEdit
var feedback_label:Label
var capture_busy:=false
var saved_message:=""

const N:=28
const CHUNK:=7
const CHUNKS:=4
const H:=.1
const HALF:=1.4
const BITE_SPACING:=13.0
# Five distinct cutting profiles. All can cut into the actual sculpture.
const CHISEL_NAMES:=["Heavy","Rough","Medium","Fine","Micro"]
const CHISEL_RADII:=[.34,.27,.21,.15,.105]
const CHISEL_DEPTHS:=[.42,.34,.24,.15,.085]
# The gold outline acts as a light guide/resistance, not invulnerability.
# Only repeated direct impacts on exposed material can break through it.
const OUTLINE_RESISTANCE:=6
const CHISEL_FORCE:=[3,2,2,1,1]
const CHISEL_CORE:=[.62,.62,.66,.72,.78]
const FINAL_TRIM_FRACTION:=.02
const DETAIL_REACH_FRACTION:=.15
const RASP_CARVE_RADIUS:=.17
const RASP_CARVE_DEPTH:=.055
const ZOOM_LEVELS:=[1.0,1.25,1.5,1.75,2.0]
const CAMERA_SIZE:=4.2
const RACK_IDS:=[0,2,3]
const MODELS:=["rabbit","fox","sprout"]
const NAMES:=["Woodland Rabbit","Curled Fox","Winged Sprout","Custom creature"]
const Catalog=preload("res://sculpt_lab/modular_catalog.gd")
const TOOLS:=["CARVE","SAND","POLISH","COMPLETE"]
const TOOL_NAMES:=["Chisel","Detail chisel","Rasp","Polishing cloth"]
const TOOL_ICONS:=[preload("res://sculpt_lab/icons/rough.svg"),preload("res://sculpt_lab/icons/detail.svg"),preload("res://sculpt_lab/icons/rasp.svg"),preload("res://sculpt_lab/icons/cloth.svg")]
const DIRS:=[Vector3i(1,0,0),Vector3i(-1,0,0),Vector3i(0,1,0),Vector3i(0,-1,0),Vector3i(0,0,1),Vector3i(0,0,-1)]
# Cube corners and edges for a watertight surface-net mesh. Each chunk
# owns its crossing edges and computes identical boundary vertices.
const NET_CORNERS:=[Vector3i(0,0,0),Vector3i(0,0,1),Vector3i(0,1,0),Vector3i(0,1,1),Vector3i(1,0,0),Vector3i(1,0,1),Vector3i(1,1,0),Vector3i(1,1,1)]
const NET_EDGES:=[[0,1],[0,2],[0,4],[1,3],[1,5],[2,3],[2,6],[3,7],[4,5],[4,6],[5,7],[6,7]]
const POS_AXES:=[Vector3i(1,0,0),Vector3i(0,1,0),Vector3i(0,0,1)]
var scuffs:=PackedByteArray()
var outline_pressure:=PackedByteArray()
var ongoing_contact:Dictionary={}
var final_trim_button:Button
var carve_hint:=""
var scuffed:=0
var sanded_scuffs:=0
var damaged:=0
var target_count:=0
var original_surface_count:=0
var chisel_size:=1
var chisel_pick:OptionButton
var zoom_level:=0
var zoom_label:Button
var zoom_minus:Button
var zoom_plus:Button
var pan_mode:=false
var pan_offset:=Vector2.ZERO
var quality_label:Label
var catalog:=Catalog.new()
var custom_picks:Array[int]=[0,0,0,-1,-1]
var draft_picks:Array[int]=[]
var design_panel:VBoxContainer
var design_options:Array[OptionButton]=[]
var editing_design:=false
var custom_mesh:Mesh
var custom_mask:=PackedByteArray()
var preview_mesh:Mesh
var stored_mesh:Mesh
var stored_finish:=0.0
var stored_yaw:=0.0
var stored_yaw_target:=0.0
var stored_voxel:=true
var stored_smooth:=false
var stored_guide:=true
var draft_label:Label
var finish_arrays:Array=[]
var finish_cell_map:Array=[]
var finish_dirty:=false
var target:=PackedByteArray()
var sealed_voids:=PackedInt32Array()
var present:=PackedByteArray()
var surface:=PackedInt32Array()
var done:=PackedByteArray()
var positions:=PackedVector3Array()
var waste_count:=0
var removed:=0
var marked:=0
var stage:=0
var model:=2
var medium:=0
var yaw:=.30
var yaw_target:=.30
var holding:=false
var last_pos:=Vector2.ZERO
var stroke_remainder:=0.0
var input_kind:=0
var carve_bites:=0
var held_tool:=-1
var rack_buttons:Array[Button]=[]
var rack_label:Label
var rotation_mode:=false
var guide_visible:=true
var container:SubViewportContainer
var view:SubViewport
var camera:Camera3D
var voxel:MeshInstance3D
var smooth_model:MeshInstance3D
var guide:MeshInstance3D
var brush:MeshInstance3D
var tool_root:Node3D
var tools_3d:Array[Node3D]=[]
var sculpt_mat:ShaderMaterial
var progress:ProgressBar
var headline:Label
var help:Label
var counter:Label
var title_label:Label
var turn_btn:Button
var guide_btn:Button
var chip_nodes:Array[MeshInstance3D]=[]
var chip_velocity:Array[Vector3]=[]
var chip_life:=PackedFloat32Array()
var dirty:=false
var chunk_meshes:Array[MeshInstance3D]=[]
var dirty_chunks:Dictionary={}
var orientation:=Label.new()
var model_pick:OptionButton
var material_pick:OptionButton
var content:BoxContainer
var cards:VBoxContainer
var brand_label:Label
var workshop_label:Label
var nook_art:TextureRect
var is_compact:=false
var scene_view:Node3D
var last_chip:=Vector3.ZERO
var tap_count:=0

func _ready()->void:
	for x in N:
		for y in N:
			for z in N:positions.append(Vector3(x+.5,y+.5,z+.5)*H-Vector3.ONE*HALF)
	_style()
	_build_ui()
	_build_3d()
	_new_blank()
	if in_game and not initial_snapshot.is_empty():_restore_snapshot(initial_snapshot)
	resized.connect(_responsive)
	_responsive()

func _style()->void:
	var t:=Theme.new()
	t.default_font_size=18
	var base:=StyleBoxFlat.new()
	base.bg_color=Color("#222938");base.border_color=Color("#8e7958")
	base.set_border_width_all(1);base.set_corner_radius_all(9)
	base.content_margin_left=14;base.content_margin_right=14
	base.content_margin_top=8;base.content_margin_bottom=8
	for cls in ["Button","OptionButton"]:
		t.set_stylebox("normal",cls,base)
		var hover:=base.duplicate() as StyleBoxFlat;hover.bg_color=Color("#374154");hover.border_color=Color("#e8c27d");t.set_stylebox("hover",cls,hover)
		var pressed:=base.duplicate() as StyleBoxFlat;pressed.bg_color=Color("#735338");t.set_stylebox("pressed",cls,pressed)
		t.set_color("font_color",cls,Color("#f4e8d3"))
		t.set_font_size("font_size",cls,18)
	t.set_color("font_color","Label",Color("#f4e8d3"))
	var back:=base.duplicate() as StyleBoxFlat;back.bg_color=Color("#141b28")
	t.set_stylebox("background","ProgressBar",back)
	var fill:=base.duplicate() as StyleBoxFlat;fill.bg_color=Color("#d6a45e");fill.border_color=Color("#fee2a3")
	t.set_stylebox("fill","ProgressBar",fill)
	theme=t

func _label(parent:Node,words:String,sz:int=18)->Label:
	var l:=Label.new();l.text=words;l.add_theme_font_size_override("font_size",sz)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(l);return l
func _button(parent:Node,words:String,callback:Callable)->Button:
	var b:=Button.new();b.text=words;b.custom_minimum_size.y=44;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(b);b.pressed.connect(callback);return b
func _build_ui()->void:
	var bg:=ColorRect.new();bg.color=Color("#111622");bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(bg)
	var outer:=MarginContainer.new();outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:outer.add_theme_constant_override("margin_"+side,16)
	add_child(outer)
	var all:=VBoxContainer.new();all.add_theme_constant_override("separation",10);outer.add_child(all)
	var top:=HBoxContainer.new();all.add_child(top)
	brand_label=_label(top,"LOVE BEYOND  /  SCULPTING LAB",24);brand_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	workshop_label=_label(top,"TEMPORARY TEST • NO SAVE CHANGES" if practice_fixture else ("HANIEL’S WORKSHOP" if in_game else "PROTOTYPE • NO SAVE CHANGES"),14);workshop_label.modulate=Color("#e5bf7b")
	if in_game:
		var exit_button:=_button(top,"Back to homestead",_ask_exit)
		exit_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	content=BoxContainer.new();content.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",14);all.add_child(content)
	var left:=VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;left.size_flags_vertical=Control.SIZE_EXPAND_FILL;content.add_child(left)
	var panel:=PanelContainer.new();panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var style:=StyleBoxFlat.new();style.bg_color=Color("#292014");style.border_color=Color("#b99660");style.set_border_width_all(2);style.set_corner_radius_all(10);panel.add_theme_stylebox_override("panel",style);left.add_child(panel)
	if in_game and ResourceLoader.exists("res://assets/love_beyond/minigames/sculpting_nook.webp","Texture2D"):
		nook_art=TextureRect.new();nook_art.texture=load("res://assets/love_beyond/minigames/sculpting_nook.webp")
		nook_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;nook_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;nook_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		panel.add_child(nook_art)
	container=SubViewportContainer.new();container.stretch=true;container.mouse_filter=Control.MOUSE_FILTER_STOP;container.size_flags_vertical=Control.SIZE_EXPAND_FILL;panel.add_child(container)
	view=SubViewport.new();view.transparent_bg=is_instance_valid(nook_art);view.size=Vector2i(800,560);view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;container.add_child(view)
	container.gui_input.connect(_surface_input)
	_build_rack(left)
	var bar:=HBoxContainer.new();left.add_child(bar)
	_button(bar,"◀ Rotate",func():rotate_by(-PI/4))
	turn_btn=_button(bar,"Drag: TOOL",_toggle_rotate)
	_button(bar,"Rotate ▶",func():rotate_by(PI/4))
	zoom_minus=_button(bar,"−",_change_zoom.bind(-1));zoom_minus.name="SculptZoomOut";zoom_minus.tooltip_text="Zoom out"
	zoom_label=_button(bar,"100%",_reset_zoom);zoom_label.name="SculptZoomReset";zoom_label.tooltip_text="Reset zoom and framing"
	zoom_plus=_button(bar,"+",_change_zoom.bind(1));zoom_plus.name="SculptZoomIn";zoom_plus.tooltip_text="Zoom in"
	orientation.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;left.add_child(orientation)
	cards=VBoxContainer.new();cards.custom_minimum_size.x=340;cards.add_theme_constant_override("separation",10);content.add_child(cards)
	title_label=_label(cards,"Winged Sprout",25);title_label.modulate=Color("#f5ce8c")
	var selects:=HBoxContainer.new();cards.add_child(selects)
	model_pick=OptionButton.new();model_pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for s in NAMES:model_pick.add_item(s)
	model_pick.select(model);selects.add_child(model_pick);model_pick.item_selected.connect(_on_model_selected)
	material_pick=OptionButton.new();material_pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in 3:
		material_pick.add_item(["Wood","Stone","Bronze"][i]+(" · "+material_costs[i] if in_game else ""))
		if in_game:material_pick.set_item_disabled(i,not allowed_materials[i])
	selects.add_child(material_pick);material_pick.item_selected.connect(_select_material)
	headline=_label(cards,"1 / 3    CHISEL",24)
	progress=ProgressBar.new();progress.custom_minimum_size.y=30;progress.show_percentage=true;cards.add_child(progress)
	help=_label(cards,"",19);help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;help.size_flags_vertical=Control.SIZE_EXPAND_FILL
	counter=_label(cards,"",16);counter.modulate=Color("#d6ba90")
	quality_label=_label(cards,"",17);quality_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;quality_label.modulate=Color("#eac688")
	var guide_row:=HBoxContainer.new();cards.add_child(guide_row)
	guide_btn=_button(guide_row,"Golden outline: ON",_toggle_guide)
	final_trim_button=_button(guide_row,"Final trim",_final_trim)
	final_trim_button.name="FinalDetailTrim"
	final_trim_button.tooltip_text="Use the rasp or a fine/micro chisel to clean the last tiny scraps. Existing mistakes remain."
	final_trim_button.hide()
	_button(cards,"Mix 60 parts",_open_design)
	_button(cards,"Start a fresh block",_reset_work)
	if in_game:
		name_input=LineEdit.new();name_input.placeholder_text="Name your sculpture";name_input.max_length=30;name_input.custom_minimum_size.y=38;cards.add_child(name_input)
		collect_button=_button(cards,"Keep in figurine inventory",_collect_finished)
		feedback_label=_label(cards,"",14);feedback_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_build_designer()
	var footer:=_label(all,"Pick up a tool, then drag or tap the material. Rotate to inspect the real volume. Use the rasp near the outline. Zoom or pan to inspect detailed areas.",15);footer.modulate=Color("#d6ba90");footer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if in_game:footer.hide()

func _select_material(id:int)->void:
	if capture_busy or (in_game and not allowed_materials[id]):
		material_pick.select(medium);return
	medium=id;_reset_work()

func _on_model_selected(id:int)->void:
	if capture_busy:model_pick.select(model);return
	if id==3:
		model_pick.select(model)
		_open_design()
	else:
		model=id;_reset_work()

func _build_designer()->void:
	design_panel=VBoxContainer.new();design_panel.custom_minimum_size.x=340
	design_panel.add_theme_constant_override("separation",8);content.add_child(design_panel)
	var heading:=_label(design_panel,"DESIGN YOUR CREATURE",21);heading.modulate=Color("#f5ce8c")
	draft_label=_label(design_panel,"",15);draft_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for i in Catalog.KEYS.size():
		var line:=HBoxContainer.new();design_panel.add_child(line)
		var name_label:=_label(line,Catalog.LABELS[i],15);name_label.custom_minimum_size.x=95
		var opt:=OptionButton.new();opt.size_flags_horizontal=Control.SIZE_EXPAND_FILL;opt.custom_minimum_size.y=42
		if i>=2:opt.add_item("None",-1)
		for j in catalog.names[Catalog.KEYS[i]].size():
			var unlocked:bool=not in_game or allowed_parts.is_empty() or bool(allowed_parts[i][j])
			opt.add_item(str(catalog.names[Catalog.KEYS[i]][j])+(" · Locked" if not unlocked else ""),j+1)
			opt.set_item_disabled(opt.item_count-1,not unlocked)
		line.add_child(opt);design_options.append(opt);opt.item_selected.connect(_change_draft.bind(i))
	var notes:=_label(design_panel,"Rotate the solid preview. Choose a head, body, and optional extras. Your current carving is safe until you confirm.",16)
	notes.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	notes.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_button(design_panel,"Begin carving this design",_apply_design)
	_button(design_panel,"Cancel / keep current block",_cancel_design)
	design_panel.hide()

func _open_design()->void:
	if editing_design or capture_busy:return
	editing_design=true;holding=false;input_kind=0;stroke_remainder=0.0;_set_brush(false)
	stored_mesh=smooth_model.mesh;stored_finish=float(sculpt_mat.get_shader_parameter("finish"))
	stored_yaw=yaw;stored_yaw_target=yaw_target;yaw=-.65;yaw_target=yaw;_update_camera()
	stored_voxel=voxel.visible;stored_smooth=smooth_model.visible;stored_guide=guide.visible
	draft_picks=custom_picks.duplicate()
	for i in design_options.size():design_options[i].select(draft_picks[i]+1 if i>=2 else draft_picks[i])
	for b in rack_buttons:b.disabled=true
	chisel_pick.disabled=true
	cards.hide();design_panel.show();voxel.hide();smooth_model.show();guide.hide()
	turn_btn.text="Drag: ROTATE"
	_update_draft()

func _change_draft(index:int,category:int)->void:
	if not editing_design or design_options[category].is_item_disabled(index):return
	draft_picks[category]=index-1 if category>=2 else index
	_update_draft()

func _update_draft()->void:
	preview_mesh=catalog.mesh_for(draft_picks)
	smooth_model.mesh=preview_mesh
	sculpt_mat.set_shader_parameter("finish",.35)
	draft_label.text="20 heads · 18 bodies · 22 extras\n204,120 possible combinations."

func _close_designer()->void:
	editing_design=false;holding=false;input_kind=0;stroke_remainder=0
	design_panel.hide();cards.show()
	for b in rack_buttons:b.disabled=false
	_update_drag_label();_update_rack()

func _cancel_design()->void:
	if not editing_design:return
	_close_designer()
	smooth_model.mesh=stored_mesh;voxel.visible=stored_voxel;smooth_model.visible=stored_smooth;guide.visible=stored_guide
	sculpt_mat.set_shader_parameter("finish",stored_finish)
	yaw=stored_yaw;yaw_target=stored_yaw_target;_update_camera()
	model_pick.select(model)

func _apply_design()->void:
	if not editing_design:return
	custom_picks=draft_picks.duplicate()
	custom_mesh=preview_mesh;custom_mask=catalog.mask(custom_picks)
	_close_designer()
	model=3;_reset_work()

func _build_rack(parent:VBoxContainer)->void:
	var tray:=PanelContainer.new()
	var style:=StyleBoxFlat.new();style.bg_color=Color("#3b2a20");style.border_color=Color("#94714b")
	style.set_corner_radius_all(7);style.set_border_width_all(2)
	style.content_margin_left=8;style.content_margin_right=8;style.content_margin_top=4;style.content_margin_bottom=6
	tray.add_theme_stylebox_override("panel",style);parent.add_child(tray)
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",3);tray.add_child(stack)
	rack_label=_label(stack,"TOOLS ON THE BENCH · tap to pick one up",15);rack_label.modulate=Color("#f0cb8c")
	var slots:=HBoxContainer.new();slots.add_theme_constant_override("separation",6);stack.add_child(slots)
	for i in RACK_IDS:
		var b:=Button.new();b.name="ToolRack"+str(i);b.text=TOOL_NAMES[i];b.icon=TOOL_ICONS[i]
		b.expand_icon=true;b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT;b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.y=54;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.toggle_mode=true;b.add_theme_font_size_override("font_size",15)
		b.add_theme_constant_override("icon_max_width",50)
		var bg:=StyleBoxFlat.new();bg.bg_color=Color("#251e1b");bg.border_color=Color("#8e7150");bg.set_border_width_all(1);bg.set_corner_radius_all(6)
		bg.content_margin_left=8;bg.content_margin_right=8;bg.content_margin_top=4;bg.content_margin_bottom=4
		b.add_theme_stylebox_override("normal",bg)
		var pressed:=bg.duplicate() as StyleBoxFlat;pressed.bg_color=Color("#6f4d31");pressed.border_color=Color("#f9d387");b.add_theme_stylebox_override("pressed",pressed)
		b.tooltip_text=["Pick up your selected chisel. Cutting inside the gold outline removes actual material.","","Safely shave stock during carving, then smooth the carved surface during sanding.","Polish the smoothed sculpture to a shine."][i]
		slots.add_child(b);rack_buttons.append(b);b.pressed.connect(_pick_tool.bind(i))
		if i==0:
			chisel_pick=OptionButton.new()
			chisel_pick.name="ChiselSizeDropdown"
			chisel_pick.custom_minimum_size.y=54
			chisel_pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			chisel_pick.add_theme_font_size_override("font_size",15)
			for name in CHISEL_NAMES:chisel_pick.add_item(name)
			chisel_pick.select(chisel_size)
			chisel_pick.tooltip_text="Chisel size: heavy removes stock fastest; micro gives finest control."
			slots.add_child(chisel_pick)
			chisel_pick.item_selected.connect(_select_chisel)

func _select_chisel(id:int)->void:
	if editing_design or capture_busy or id<0 or id>=CHISEL_NAMES.size():return
	chisel_size=id
	carve_hint=""
	chisel_pick.select(id)
	holding=false;input_kind=0;stroke_remainder=0
	_set_brush(false)
	_update_rack();_update_labels()
	if in_game:checkpoint_requested.emit(snapshot())
func _pick_tool(id:int)->void:
	if editing_design or id<0 or id>=TOOL_NAMES.size():return
	if id==1:
		_select_chisel(3)
		id=0
	held_tool=-1 if held_tool==id else id
	carve_hint=""
	if held_tool>=0:
		rotation_mode=false;pan_mode=false;_update_drag_label()
	holding=false;input_kind=0;stroke_remainder=0.0
	_set_brush(false)
	_update_rack();_update_labels()
func _held_name()->String:
	if held_tool==0:return CHISEL_NAMES[chisel_size]+" chisel"
	return TOOL_NAMES[held_tool] if held_tool>=0 else ""

func _update_rack()->void:
	if not is_instance_valid(rack_label):return
	rack_label.text="TOOLS ON THE BENCH · choose a size and pick up a tool" if held_tool<0 else "IN HAND: "+_held_name().to_upper()
	for j in rack_buttons.size():
		var id:int=RACK_IDS[j]
		var b:=rack_buttons[j]
		b.set_pressed_no_signal(id==held_tool)
		b.icon=null if id==held_tool else TOOL_ICONS[id]
		b.text=("In hand" if id==held_tool else TOOL_NAMES[id])
	if is_instance_valid(chisel_pick):
		chisel_pick.disabled=editing_design or stage!=0
		chisel_pick.select(chisel_size)

func _tool_usable()->bool:
	return (stage==0 and held_tool in [0,2]) or (stage==1 and held_tool==2) or (stage==2 and held_tool==3)

func _responsive()->void:
	is_compact=size.y>size.x
	if is_instance_valid(brand_label):brand_label.text=("TEST · SCULPT" if practice_fixture else "LOVE BEYOND · SCULPT") if is_compact else "LOVE BEYOND  /  SCULPTING LAB"
	if is_instance_valid(workshop_label):workshop_label.visible=not is_compact
	content.vertical=is_compact
	cards.custom_minimum_size.x=0 if is_compact else 340
	if is_instance_valid(design_panel):design_panel.custom_minimum_size.x=0 if is_compact else 340
	orientation.visible=not is_compact and not in_game
	help.custom_minimum_size.y=50 if is_compact else 0
	container.custom_minimum_size.y=210 if is_compact else 120

func _build_3d()->void:
	scene_view=Node3D.new();view.add_child(scene_view)
	var env:=WorldEnvironment.new();var e:=Environment.new()
	e.background_mode=Environment.BG_CLEAR_COLOR if is_instance_valid(nook_art) else Environment.BG_COLOR;e.background_color=Color("#24201c")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#d9c6b3");e.ambient_light_energy=.56
	env.environment=e;scene_view.add_child(env)
	var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-42,-38,0);key.light_color=Color("#fff1d4");key.light_energy=.82;key.shadow_enabled=true;scene_view.add_child(key)
	var rim:=DirectionalLight3D.new();rim.rotation_degrees=Vector3(-20,125,0);rim.light_color=Color("#efbc73");rim.light_energy=.42;scene_view.add_child(rim)
	camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=4.2;camera.current=true;scene_view.add_child(camera)
	var stand:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=2.1;cylinder.bottom_radius=2.15;cylinder.height=.18;stand.mesh=cylinder
	stand.position=Vector3(0,-1.51,0)
	var standmat:=StandardMaterial3D.new();standmat.albedo_color=Color("#473225");standmat.roughness=.7;stand.material_override=standmat;scene_view.add_child(stand)
	var trim:=MeshInstance3D.new();var torus:=TorusMesh.new();torus.inner_radius=2.01;torus.outer_radius=2.035;trim.mesh=torus;trim.position.y=-1.416
	var tm:=StandardMaterial3D.new();tm.albedo_color=Color("#a78448");tm.metallic=.5;trim.material_override=tm;scene_view.add_child(trim)
	sculpt_mat=ShaderMaterial.new();sculpt_mat.shader=preload("res://sculpt_lab/material.gdshader")
	voxel=MeshInstance3D.new();scene_view.add_child(voxel)
	for i in CHUNKS*CHUNKS*CHUNKS:
		var piece:=MeshInstance3D.new();piece.material_override=sculpt_mat;voxel.add_child(piece);chunk_meshes.append(piece)
	smooth_model=MeshInstance3D.new();smooth_model.material_override=sculpt_mat;scene_view.add_child(smooth_model)
	guide=MeshInstance3D.new();var gm:=ShaderMaterial.new();gm.shader=preload("res://sculpt_lab/guide.gdshader");gm.render_priority=10;guide.material_override=gm;guide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;scene_view.add_child(guide)
	brush=MeshInstance3D.new();var sp:=SphereMesh.new();sp.radius=.29;sp.height=.58;brush.mesh=sp
	var bm:=StandardMaterial3D.new();bm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;bm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;bm.albedo_color=Color(1,.86,.40,.13);brush.material_override=bm;_set_brush(false);scene_view.add_child(brush)
	_build_tools()
	var chipmat:=StandardMaterial3D.new();chipmat.albedo_color=Color("#e2b372");chipmat.roughness=1
	for i in 28:
		var c:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3(.045,.035,.06);c.mesh=b;c.material_override=chipmat;c.visible=false;scene_view.add_child(c);chip_nodes.append(c);chip_velocity.append(Vector3.ZERO);chip_life.append(0.0)
	_update_camera()

func _build_tools()->void:
	tool_root=Node3D.new();scene_view.add_child(tool_root);tool_root.visible=false
	var wood:=StandardMaterial3D.new();wood.albedo_color=Color("#78502a");wood.roughness=.8
	var steel:=StandardMaterial3D.new();steel.albedo_color=Color("#cdd2d4");steel.metallic=.62;steel.roughness=.35
	var fabric:=StandardMaterial3D.new();fabric.albedo_color=Color("#e5d8b6");fabric.roughness=.92
	for i in 4:
		var t:=Node3D.new();tool_root.add_child(t);tools_3d.append(t)
		if i<3:
			var tip:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3([.16,.075,.24][i],.36,.055);tip.mesh=b
			tip.position=Vector3(.16,.14,.24);tip.rotation_degrees.z=-43;tip.material_override=steel;t.add_child(tip)
			var handle:=MeshInstance3D.new();var cy:=CylinderMesh.new();cy.top_radius=.075;cy.bottom_radius=.08;cy.height=.32;handle.mesh=cy
			handle.position=Vector3(.40,.38,.26);handle.rotation_degrees.z=-43;handle.material_override=wood;t.add_child(handle)
		else:
			var cloth:=MeshInstance3D.new();var b:=BoxMesh.new();b.size=Vector3(.34,.28,.08);cloth.mesh=b
			cloth.position=Vector3(.12,.10,.24);cloth.rotation_degrees.z=-28;cloth.material_override=fabric;t.add_child(cloth)
func _set_brush(on:bool)->void:
	if is_instance_valid(brush):brush.visible=on
	if is_instance_valid(tool_root):
		tool_root.visible=on and _tool_usable()
		for i in tools_3d.size():tools_3d[i].visible=i==held_tool
func _stroke_between(a:Vector2,b:Vector2)->void:
	var old_stage:=stage
	var distance:=a.distance_to(b)
	if distance<.001:return
	# Sample by actual distance travelled, not device event rate. Resting
	# a finger against a block does not repeatedly drill through it.
	var spacing:float=(18.0 if held_tool==2 else BITE_SPACING) if stage==0 else 18.0
	var offset:=spacing-stroke_remainder
	while offset<=distance:
		if stage!=old_stage:break
		_stroke(a.lerp(b,offset/distance))
		offset+=spacing
	stroke_remainder=fposmod(stroke_remainder+distance,spacing) if stage==old_stage else 0.0

func _idx(x:int,y:int,z:int)->int:return (x*N+y)*N+z
func _coord(i:int)->Vector3i:return Vector3i(i/(N*N),i/N%N,i%N)
func _at(c:Vector3i,data:PackedByteArray)->bool:
	if c.x<0 or c.x>=N or c.y<0 or c.y>=N or c.z<0 or c.z>=N:return false
	return data[_idx(c.x,c.y,c.z)]!=0
func _reset_work()->void:
	if capture_busy:return
	_new_blank()
	if in_game:checkpoint_requested.emit(snapshot())

func _new_blank()->void:
	if not is_instance_valid(voxel):return
	target=custom_mask.duplicate() if model==3 else FileAccess.get_file_as_bytes("res://sculpt_lab/models/"+MODELS[model]+".mask")
	assert(target.size()==positions.size())
	present.resize(target.size());present.fill(1)
	done.resize(target.size());done.fill(0)
	scuffs.resize(target.size());scuffs.fill(0);scuffed=0;sanded_scuffs=0
	outline_pressure.resize(target.size());outline_pressure.fill(0);ongoing_contact.clear();carve_hint=""
	finish_arrays.clear();finish_cell_map.clear();finish_dirty=false
	surface.clear();waste_count=0;removed=0;marked=0;stage=0;tap_count=0;carve_bites=0;stroke_remainder=0.0;holding=false;input_kind=0;held_tool=-1;damaged=0;target_count=0
	pan_mode=false;rotation_mode=false;zoom_level=0;pan_offset=Vector2.ZERO;_update_drag_label()
	for i in target.size():
		if target[i]==0:waste_count+=1
		else:
			target_count+=1
			var c:=_coord(i)
			for d:Vector3i in DIRS:
				if not _at(c+d,target):surface.append(i);break
	original_surface_count=surface.size()
	# A few shapes contain enclosed sub-voxel cavities. They are part of
	# the intended negative space, not inaccessible "waste" the player
	# must destroy the outer sculpture to reach.
	_find_sealed_voids()
	for i in sealed_voids:
		present[i]=0;removed+=1
	var mesh:Mesh=custom_mesh if model==3 else load("res://sculpt_lab/models/"+MODELS[model]+".obj");smooth_model.mesh=mesh;guide.mesh=mesh
	guide_visible=true;guide_btn.text="Golden outline: ON";guide.visible=true;voxel.visible=true;smooth_model.visible=false
	title_label.text=NAMES[model] if model!=3 else catalog.names["head"][custom_picks[0]]+" / "+catalog.names["body"][custom_picks[1]]
	title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	model_pick.select(model);material_pick.select(medium)
	yaw=.30;yaw_target=.30;_update_camera()
	for c in chip_nodes:c.visible=false
	chip_life.fill(0.0)
	_set_brush(false)
	sculpt_mat.set_shader_parameter("base_color",[Color("#a06e3b"),Color("#7f8990"),Color("#a66b42")][medium])
	sculpt_mat.set_shader_parameter("medium",medium);sculpt_mat.set_shader_parameter("finish",0.0)
	for i in chunk_meshes.size():dirty_chunks[i]=true
	_rebuild_voxel();_update_rack();_update_labels()

func _find_sealed_voids()->void:
	sealed_voids.clear()
	var outside:=PackedByteArray();outside.resize(target.size())
	var queue:=PackedInt32Array()
	for i in target.size():
		if target[i]!=0:continue
		var c:=_coord(i)
		if c.x==0 or c.x==N-1 or c.y==0 or c.y==N-1 or c.z==0 or c.z==N-1:
			outside[i]=1;queue.append(i)
	var cursor:=0
	while cursor<queue.size():
		var c:=_coord(queue[cursor]);cursor+=1
		for d:Vector3i in DIRS:
			var n:=c+d
			if n.x<0 or n.x>=N or n.y<0 or n.y>=N or n.z<0 or n.z>=N:continue
			var j:=_idx(n.x,n.y,n.z)
			if target[j]!=0 or outside[j]!=0:continue
			outside[j]=1;queue.append(j)
	for i in target.size():
		if target[i]==0 and outside[i]==0:sealed_voids.append(i)

func _chunk_id(c:Vector3i)->int:
	return (c.x/CHUNK*CHUNKS+c.y/CHUNK)*CHUNKS+c.z/CHUNK
func _mark_dirty(i:int)->void:
	var c:=_coord(i)
	# Surface-net vertices read a one-cell halo, including diagonals.
	for x in range(maxi(c.x-2,0)/CHUNK,mini(c.x+2,N-1)/CHUNK+1):
		for y in range(maxi(c.y-2,0)/CHUNK,mini(c.y+2,N-1)/CHUNK+1):
			for z in range(maxi(c.z-2,0)/CHUNK,mini(c.z+2,N-1)/CHUNK+1):
				dirty_chunks[(x*CHUNKS+y)*CHUNKS+z]=true

func _net_vertex(c:Vector3i,cache:Dictionary)->Array:
	if cache.has(c):return cache[c]
	var values:Array[bool]=[]
	var mark:=0.0;var solid:=0
	for o:Vector3i in NET_CORNERS:
		var v:=c+o
		var inside:=_at(v,present)
		values.append(inside)
		if inside:
			solid+=1
			var i:=_idx(v.x,v.y,v.z)
			if scuffs[i]!=0:mark+=.45 if scuffs[i]==2 else 1.0
	var point:=Vector3.ZERO;var normal:=Vector3.ZERO;var count:=0
	for edge in NET_EDGES:
		var a:int=edge[0];var b:int=edge[1]
		if values[a]==values[b]:continue
		var pa:=Vector3(NET_CORNERS[a]);var pb:=Vector3(NET_CORNERS[b])
		point+=(pa+pb)*.5
		normal+=pb-pa if values[a] else pa-pb
		count+=1
	# Only called for a cube touching a sign-changing edge.
	assert(count>0)
	var data:Array=[(Vector3(c)+Vector3.ONE*.5+point/count)*H-Vector3.ONE*HALF,normal.normalized(),Color(mark/maxi(1,solid),0,0,1)]
	cache[c]=data
	return data

func _rebuild_voxel()->void:
	for id:int in dirty_chunks:
		var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
		var cache:Dictionary={}
		var origin:=Vector3i(id/(CHUNKS*CHUNKS),id/CHUNKS%CHUNKS,id%CHUNKS)*CHUNK
		# Include negative outer edges only in the outermost chunk.
		for x in range(-1 if origin.x==0 else origin.x,origin.x+CHUNK):
			for y in range(-1 if origin.y==0 else origin.y,origin.y+CHUNK):
				for z in range(-1 if origin.z==0 else origin.z,origin.z+CHUNK):
					var c:=Vector3i(x,y,z)
					var inside:=_at(c,present)
					for axis in 3:
						var d:Vector3i=POS_AXES[axis]
						if inside==_at(c+d,present):continue
						var u:Vector3i=POS_AXES[(axis+1)%3];var v:Vector3i=POS_AXES[(axis+2)%3]
						var quad:Array=[_net_vertex(c,cache),_net_vertex(c-u,cache),_net_vertex(c-u-v,cache),_net_vertex(c-v,cache)]
						# Godot front faces are clockwise.
						var order:Array=[0,2,1,0,3,2] if inside else [0,1,2,0,2,3]
						for k in order:
							vertices.append(quad[k][0]);normals.append(quad[k][1]);colors.append(quad[k][2])
		var arr:=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=vertices;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_COLOR]=colors
		var m:=ArrayMesh.new()
		if not vertices.is_empty():m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		chunk_meshes[id].mesh=m
	dirty_chunks.clear();dirty=false

func quality_score()->int:
	# Removing sculptural volume is permanent. Sanding only reduces
	# superficial scuffs; a severed ear never grows back during polishing.
	var missing_cost:=100.0*float(damaged)/maxf(1.0,target_count*.26)
	var marks_cost:=100.0*(float(scuffed)-float(sanded_scuffs)*.45)/maxf(1.0,original_surface_count*.45)
	return clampi(roundi(100.0-missing_cost-marks_cost),0,99 if damaged>0 else 100)

func _actual_surface()->void:
	surface.clear()
	for i in present.size():
		if present[i]==0 or target[i]==0:continue
		var c:=_coord(i)
		for d:Vector3i in DIRS:
			if not _at(c+d,present):surface.append(i);break

func _damage_cell(i:int)->void:
	if target[i]!=0:
		damaged+=1
		outline_pressure[i]=0
	else:removed+=1
	present[i]=0
	_mark_dirty(i)
	dirty=true

func _discard_detached_targets()->void:
	# If a player cuts through a limb, disconnected chips cannot float
	# next to the finished sculpture. Keep its largest solid component.
	if damaged==0:return
	var seen:=PackedByteArray();seen.resize(present.size())
	var biggest:=PackedInt32Array()
	for i in present.size():
		if present[i]==0 or target[i]==0 or seen[i]!=0:continue
		var q:=PackedInt32Array([i]);seen[i]=1;var cursor:=0
		while cursor<q.size():
			var c:=_coord(q[cursor]);cursor+=1
			for d:Vector3i in DIRS:
				var n:=c+d
				if not _at(n,present):continue
				var j:=_idx(n.x,n.y,n.z)
				if target[j]==0 or seen[j]!=0:continue
				seen[j]=1;q.append(j)
		if q.size()>biggest.size():biggest=q
	var keep:=PackedByteArray();keep.resize(present.size())
	for i in biggest:keep[i]=1
	for i in present.size():
		if present[i]!=0 and target[i]!=0 and keep[i]==0:_damage_cell(i)

func _carved_mesh()->ArrayMesh:
	# Build the final sculpture from the actual carved volume instead of
	# replacing a damaged piece with the pristine reference OBJ.
	for i in chunk_meshes.size():dirty_chunks[i]=true
	_rebuild_voxel()
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
	for chunk in chunk_meshes:
		if chunk.mesh==null or chunk.mesh.get_surface_count()==0:continue
		var a:Array=chunk.mesh.surface_get_arrays(0)
		vertices.append_array(a[Mesh.ARRAY_VERTEX]);normals.append_array(a[Mesh.ARRAY_NORMAL]);colors.append_array(a[Mesh.ARRAY_COLOR])
	var m:=ArrayMesh.new()
	if not vertices.is_empty():
		var a:=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=vertices;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_COLOR]=colors
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return m

func _grade()->String:
	var q:=quality_score()
	return "MASTERWORK" if q>=95 else "FINE" if q>=80 else "GOOD" if q>=60 else "ROUGH" if q>=40 else "AMATEUR"

func _finish_carving()->void:
	stage=1;guide.visible=false;done.fill(0);marked=0;_set_brush(false)
	# Return the chisel to the bench; the player still chooses the next tool.
	held_tool=-1;carve_hint="";_update_rack()
	_discard_detached_targets()
	_actual_surface()
	if surface.is_empty():stage=3
	# Keep the untouched high-resolution shape only when it is truly intact.
	_prepare_finish_mesh()
	voxel.visible=false;smooth_model.visible=true
	_refresh_finish_mesh()

func _prepare_finish_mesh()->void:
	var source:Mesh=_carved_mesh() if damaged>0 else (custom_mesh if model==3 else load("res://sculpt_lab/models/"+MODELS[model]+".obj"))
	var skin:=PackedByteArray()
	skin.resize(target.size())
	for i in surface:skin[i]=1
	finish_arrays.clear();finish_cell_map.clear()
	for k in source.get_surface_count():
		var a:Array=source.surface_get_arrays(k)
		finish_arrays.append(a)
		var ids:=PackedInt32Array()
		for p:Vector3 in a[Mesh.ARRAY_VERTEX]:
			var c:=Vector3i((p+Vector3.ONE*HALF)/H)
			var closest:=-1;var dd:=999.0
			for x in range(maxi(0,c.x-2),mini(N,c.x+3)):
				for y in range(maxi(0,c.y-2),mini(N,c.y+3)):
					for z in range(maxi(0,c.z-2),mini(N,c.z+3)):
						var id:=_idx(x,y,z)
						if skin[id]==0:continue
						var distance:=p.distance_squared_to(positions[id])
						if distance<dd:dd=distance;closest=id
			ids.append(closest)
		finish_cell_map.append(ids)

func _refresh_finish_mesh()->void:
	var mesh:=ArrayMesh.new()
	for k in finish_arrays.size():
		var a:Array=finish_arrays[k].duplicate()
		var colors:=PackedColorArray()
		for i:int in finish_cell_map[k]:
			var mark:=0.0
			if i>=0 and scuffs[i]!=0:mark=.45 if scuffs[i]==2 else 1.0
			colors.append(Color(mark,0,0,1))
		a[Mesh.ARRAY_COLOR]=colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	smooth_model.mesh=mesh;finish_dirty=false

func rotate_by(v:float)->void:yaw_target+=v
func _update_drag_label()->void:
	if is_instance_valid(turn_btn):
		turn_btn.text="Drag: PAN" if pan_mode else ("Drag: ROTATE" if rotation_mode else "Drag: TOOL")

func _toggle_rotate()->void:
	if editing_design:return
	if not rotation_mode and not pan_mode:rotation_mode=true
	elif rotation_mode:rotation_mode=false;pan_mode=true
	else:pan_mode=false
	holding=false;input_kind=0;stroke_remainder=0.0
	_update_drag_label();_set_brush(false)

func _change_zoom(delta:int)->void:
	zoom_level=clampi(zoom_level+delta,0,ZOOM_LEVELS.size()-1)
	if zoom_level==0:pan_offset=Vector2.ZERO
	holding=false;input_kind=0;stroke_remainder=0.0
	_update_camera();_set_brush(false)
	if in_game and not editing_design:checkpoint_requested.emit(snapshot())

func _reset_zoom()->void:
	zoom_level=0;pan_offset=Vector2.ZERO
	holding=false;input_kind=0;stroke_remainder=0.0
	_update_camera();_set_brush(false)
	if in_game and not editing_design:checkpoint_requested.emit(snapshot())

func _pan(relative:Vector2)->void:
	if zoom_level==0:return
	var scale_factor:=camera.size/maxf(1.0,view.size.y)
	pan_offset+=Vector2(-relative.x,relative.y)*scale_factor
	pan_offset=pan_offset.clamp(Vector2(-1.5,-1.5),Vector2(1.5,1.5))
	_update_camera()

func _toggle_guide()->void:
	guide_visible=not guide_visible;guide_btn.text="Golden outline: ON" if guide_visible else "Golden outline: OFF";guide.visible=stage==0 and guide_visible
func _update_camera()->void:
	camera.position=Vector3(sin(yaw)*6.7,2.1,cos(yaw)*6.7)
	camera.look_at(Vector3(0,-.12,0))
	camera.size=CAMERA_SIZE/float(ZOOM_LEVELS[zoom_level])
	camera.position+=camera.global_basis.x*pan_offset.x+camera.global_basis.y*pan_offset.y
	if is_instance_valid(zoom_label):
		zoom_label.text="%d%%" % roundi(100.0*float(ZOOM_LEVELS[zoom_level]))
		zoom_minus.disabled=zoom_level==0;zoom_plus.disabled=zoom_level==ZOOM_LEVELS.size()-1
	orientation.text="ANGLE  %03d°  ·  Free rotation" % posmod(roundi(rad_to_deg(yaw)),360)
func _process(delta:float)->void:
	if not is_instance_valid(camera):return
	if absf(yaw-yaw_target)>.001:
		yaw=lerpf(yaw,yaw_target,minf(delta*9,1));_update_camera()
	if dirty and stage==0:_rebuild_voxel()
	if finish_dirty and stage>0 and not editing_design:_refresh_finish_mesh()
	for i in chip_nodes.size():
		if chip_life[i]<=0:continue
		chip_life[i]-=delta
		var c:=chip_nodes[i];c.position+=chip_velocity[i]*delta;chip_velocity[i].y-=2.9*delta;c.rotate_x(delta*5)
		if chip_life[i]<=0:c.visible=false

func _spawn_chips(p:Vector3)->void:
	for i in 5:
		var k:=(tap_count*5+i)%chip_nodes.size();var c:=chip_nodes[k];c.position=p
		chip_velocity[k]=Vector3(randf_range(-1,1),randf_range(.3,1.6),randf_range(-1,1));chip_life[k]=.6;c.visible=true

func _surface_input(event:InputEvent)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_change_zoom(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		container.accept_event();return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and holding:return
		if not event.pressed and input_kind!=1:return
		holding=event.pressed;input_kind=1 if holding else 0;last_pos=event.position;stroke_remainder=0.0;ongoing_contact.clear()
		if holding and not rotation_mode and not pan_mode and not editing_design:_stroke(event.position)
		elif not holding:
			_set_brush(false)
			if stage==0 and not rotation_mode and not pan_mode and not editing_design:_drop_loose_waste()
		if not holding and in_game and not editing_design:checkpoint_requested.emit(snapshot())
		container.accept_event()
	elif event is InputEventMouseMotion:
		if holding and input_kind==1:
			if rotation_mode or editing_design:rotate_by(-event.relative.x*.012)
			elif pan_mode:_pan(event.relative)
			else:_stroke_between(last_pos,event.position)
			last_pos=event.position
		container.accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed and holding:return
		if not event.pressed and input_kind!=2:return
		holding=event.pressed;input_kind=2 if holding else 0;last_pos=event.position;stroke_remainder=0.0;ongoing_contact.clear()
		if holding and not rotation_mode and not pan_mode and not editing_design:_stroke(event.position)
		elif not holding:
			_set_brush(false)
			if stage==0 and not rotation_mode and not pan_mode and not editing_design:_drop_loose_waste()
		if not holding and in_game and not editing_design:checkpoint_requested.emit(snapshot())
		container.accept_event()
	elif event is InputEventScreenDrag and holding and input_kind==2:
		if rotation_mode or editing_design:rotate_by(-event.relative.x*.012)
		elif pan_mode:_pan(event.relative)
		else:_stroke_between(last_pos,event.position)
		last_pos=event.position;container.accept_event()

func _drop_loose_waste()->void:
	# Any offcut without a solid connection to the protected sculpture
	# should fall away, not hang motionless in midair. Do it on release
	# rather than every cursor event to keep the drag responsive.
	if stage!=0:return
	var connected:=PackedByteArray()
	connected.resize(target.size())
	var queue:=PackedInt32Array()
	for i in target.size():
		if target[i]!=0 and present[i]!=0:
			connected[i]=1;queue.append(i)
	var cursor:=0
	while cursor<queue.size():
		var c:=_coord(queue[cursor]);cursor+=1
		for d:Vector3i in DIRS:
			var n:=c+d
			if n.x<0 or n.y<0 or n.z<0 or n.x>=N or n.y>=N or n.z>=N:continue
			var id:=_idx(n.x,n.y,n.z)
			if present[id]==0 or connected[id]!=0:continue
			connected[id]=1;queue.append(id)
	var loose:=0;var center:=Vector3.ZERO
	for i in present.size():
		if present[i]!=0 and connected[i]==0 and target[i]==0:
			present[i]=0;_mark_dirty(i);loose+=1;center+=positions[i]
	if loose==0:return
	removed+=loose;dirty=true;tap_count+=1;_spawn_chips(center/loose)
	if removed>=waste_count:
		_finish_carving()
	_update_labels()

func _can_final_trim()->bool:
	# The final 2% is detailing rather than a search for invisible stock.
	return stage==0 and waste_count>0 and removed<waste_count and waste_count-removed<=floori(waste_count*FINAL_TRIM_FRACTION)

func _trim_tool_ready()->bool:
	return held_tool==2 or (held_tool==0 and chisel_size>=3)

func _final_trim()->void:
	if not _can_final_trim() or not _trim_tool_ready() or editing_design or capture_busy:return
	# Remove only remaining excess. Never replace missing target cells,
	# erase scuffs, or raise a damaged sculpture's craftsmanship.
	var center:=Vector3.ZERO;var count:=0
	for i in present.size():
		if target[i]!=0 or present[i]==0:continue
		center+=positions[i];count+=1;_damage_cell(i)
	if count==0:return
	tap_count+=1;carve_bites+=1;_spawn_chips(center/count)
	_tool_contact_audio(false)
	holding=false;input_kind=0;stroke_remainder=0.0;ongoing_contact.clear()
	_finish_carving();_update_labels()
	if in_game:checkpoint_requested.emit(snapshot())

func _stroke(p:Vector2)->void:
	if stage>=3 or editing_design or capture_busy:return
	if not _tool_usable():
		_update_labels();return
	var start:=camera.project_ray_origin(p)
	var dir:=camera.project_ray_normal(p).normalized()
	var rasping:=stage==0 and held_tool==2
	var detail:=rasping or chisel_size>=3
	var radius:float=(RASP_CARVE_RADIUS if rasping else float(CHISEL_RADII[chisel_size])) if stage==0 else .31
	var rr:=radius*radius
	var hits:=0;var nearest:=999.0;var contact:=Vector3.ZERO
	if stage==0:
		# Cut waste up to the outline. A shallow edge graze or a cut
		# with waste in front is safe. Persist direct pressure only on
		# the exposed outer layer; a single tap cannot gouge a figure.
		carve_hint=""
		var candidates:=PackedInt32Array()
		var depths:=PackedFloat32Array()
		var cut_depths:=PackedFloat32Array()
		var column_ids:=PackedInt32Array()
		var core_hits:=PackedByteArray()
		var fronts:Dictionary={}
		var target_fronts:Dictionary={}
		var front_is_target:Dictionary={}
		var right:=camera.global_basis.x
		var up:=camera.global_basis.y
		var core_sq:float=float(CHISEL_CORE[chisel_size])*float(CHISEL_CORE[chisel_size])
		for i in present.size():
			if present[i]==0:continue
			var rel:=positions[i]-start;var depth:=rel.dot(dir)
			var lateral:float=(rel-dir*depth).length_squared()/rr
			if lateral>1.0:continue
			var column:=floori((rel.dot(right)+radius)/.12)*32+floori((rel.dot(up)+radius)/.12)
			candidates.append(i);depths.append(depth);column_ids.append(column)
			core_hits.append(1 if lateral<=core_sq else 0)
			cut_depths.append(lerpf(.015 if rasping else .025,RASP_CARVE_DEPTH if rasping else float(CHISEL_DEPTHS[chisel_size]),sqrt(maxf(0.0,1.0-lateral))))
			if target[i]!=0:
				target_fronts[column]=minf(float(target_fronts.get(column,999.0)),depth)
			if depth<float(fronts.get(column,999.0)):
				fronts[column]=depth
				front_is_target[column]=target[i]!=0
			if depth<nearest:nearest=depth;contact=positions[i]
		# Remaining scraps beneath the sculpture may be
		# occluded by the model at every allowed camera angle. Fine/micro
		# chisels can reach an exposed scrap along the guide in that final
		# cleanup, without forcing the player to punch through the model.
		var detail_fronts:Dictionary={}
		if rasping or (detail and waste_count-removed<=maxi(64,roundi(waste_count*DETAIL_REACH_FRACTION))):
			for j in candidates.size():
				var i:=candidates[j]
				var column:int=column_ids[j]
				if target[i]!=0 or not bool(front_is_target[column]):continue
				if depths[j]<=float(target_fronts.get(column,999.0))+H*.30:continue
				var c:=_coord(i)
				var exposed:=false
				for d:Vector3i in DIRS:
					if not _at(c+d,present):
						exposed=true;break
				if exposed:detail_fronts[column]=minf(float(detail_fronts.get(column,999.0)),depths[j])
		var gouges:=PackedInt32Array()
		var next_contact:Dictionary={}
		var brushed:=false
		var resisted:=false
		for j in candidates.size():
			var column:int=column_ids[j]
			var front:float=fronts[column]
			var depth:float=depths[j]
			var i:=candidates[j]
			var detail_trim:bool=target[i]==0 and detail_fronts.has(column) and depth<=float(detail_fronts[column])+cut_depths[j]
			if depth>front+cut_depths[j] and not detail_trim:continue
			if target[i]==0:
				# No bulk-cutting waste through a surviving figure. The
				# narrow final detailing exception is defined above.
				if depth>float(target_fronts.get(column,999.0))+H*.30 and not detail_trim:continue
				_damage_cell(i);hits+=1
				continue
			brushed=true
			# A rasp is a slow, safe stock-removal tool. It never cuts
			# target cells or adds pressure, even on a fully exposed figure.
			if rasping:continue
			# Protection holds for peripheral grazes and for any target
			# still behind waste. An exposed direct hit can build stress.
			if core_hits[j]==0 or not bool(front_is_target[column]) or depth>front+H*.60 or detail_fronts.has(column):continue
			# Sampled drag events overlap, so a continuous touch is one
			# impact until the tool actually leaves and returns. New
			# taps and repeated passes still accumulate permanent damage.
			if holding:
				next_contact[i]=true
				if ongoing_contact.has(i):continue
			outline_pressure[i]=mini(OUTLINE_RESISTANCE,outline_pressure[i]+int(CHISEL_FORCE[chisel_size]))
			if outline_pressure[i]<OUTLINE_RESISTANCE:
				resisted=true
				continue
			gouges.append(i)
			_damage_cell(i);hits+=1
		ongoing_contact=next_contact if holding else {}
		if rasping:
			carve_hint="Rasp shaved excess safely." if hits>0 else ("Rasp protected the figure." if brushed else "")
		elif not gouges.is_empty():
			carve_hint="Gouged %d cell%s. Use the rasp near the line." % [gouges.size(),"" if gouges.size()==1 else "s"]
		elif resisted:
			carve_hint="Outline resisted. Repeated direct hits will chip it."
		elif brushed:
			carve_hint="Fine trim protected the outline." if not detail_fronts.is_empty() else "Outline protected the figure from an edge or waste cut."

		# Rough edge impacts can leave softer scuffs beside a real gouge.
		if not detail:
			for i in gouges:
				var c:=_coord(i)
				for d:Vector3i in DIRS:
					var n:=c+d
					if not _at(n,present) or not _at(n,target):continue
					var j:=_idx(n.x,n.y,n.z)
					if scuffs[j]==0:scuffs[j]=1;scuffed+=1;_mark_dirty(j)
		if hits>0:carve_bites+=1

	else:
		for i in surface:
			var rel:=positions[i]-start;var depth:=rel.dot(dir)
			if (rel-dir*depth).length_squared()>rr:continue
			if depth<nearest:nearest=depth;contact=positions[i]
			if done[i]==0:
				done[i]=1;hits+=1
				if stage==1 and scuffs[i]==1:
					scuffs[i]=2;sanded_scuffs+=1;finish_dirty=true
		marked+=hits
	if nearest<999:
		brush.position=contact;brush.scale=Vector3.ONE*(radius/.29);_set_brush(true)
		tool_root.position=contact;tool_root.basis=camera.global_basis.scaled(Vector3.ONE*(lerpf(.55,1.18,radius/.34) if stage==0 and not rasping else 1.0))
	if stage==0 and is_instance_valid(brush):
		var brush_mat:=brush.material_override as StandardMaterial3D
		brush_mat.albedo_color=Color(1,.45,.31,.19) if carve_hint.begins_with("Gouged") else (Color(1,.69,.20,.16) if not carve_hint.is_empty() else Color(1,.86,.40,.13))
	if hits==0:
		if stage==0:_update_labels()
		return
	tap_count+=1;_spawn_chips(contact)
	_tool_contact_audio(carve_hint.begins_with("Gouged") if stage==0 else false)
	if stage==0 and removed>=waste_count:
		_finish_carving()
	elif stage in [1,2]:
		var f:=float(marked)/maxi(1,surface.size())
		sculpt_mat.set_shader_parameter("finish",(.42*f) if stage==1 else (.42+.58*f))
		if marked>=surface.size():
			stage+=1;done.fill(0);marked=0
			if stage==3:
				if finish_dirty:_refresh_finish_mesh()
				sculpt_mat.set_shader_parameter("finish",1.0);_set_brush(false)
				for chip in chip_nodes:chip.visible=false
				chip_life.fill(0.0)
	_update_labels()

func _tool_contact_audio(damaged:bool)->void:
	# Throttle by wall clock, not touch sampling frequency. Failed hits
	# stay quiet; a genuine gouge is audibly different from safe carving.
	var now:=Time.get_ticks_msec()
	if now-_contact_sound_ms<120:return
	_contact_sound_ms=now
	var cue:="chisel" if stage==0 and held_tool!=2 else ("rasp" if stage<2 else "cloth")
	if damaged:
		WorkAudio.play_named(self,"deep_hit","stone",.84,-9.0)
	else:
		var pitch:=1.08 if cue=="chisel" and chisel_size>=3 else .93
		WorkAudio.play_named(self,cue,"",pitch,-9.0)

func _update_labels()->void:
	headline.text="%d / 3   %s" % [mini(stage+1,3),TOOLS[stage]]

	var amount:=float(removed)/maxi(1,waste_count) if stage==0 else float(marked)/maxi(1,surface.size())
	# Godot rounds displayed percentages. Never show 100% while even
	# one required cell remains. Completion advances the stage itself.
	progress.value=100 if stage==3 else clampi(floori(amount*100.0),0,99)
	help.text=["Use chisels for fast shaping and the rasp to safely shave close to the gold outline. Repeated direct chisel hits can chip the figure.","Pick up the rasp. Sweep it across the remaining carved surface. Scuffs can soften; missing material cannot return.","Pick up the polishing cloth. Brush the animal to bring out its luster.","Finished! Rotate your sculpture. Even rough pieces can be kept."][stage]
	if stage==0 and held_tool==0:
		var needed:=ceili(float(OUTLINE_RESISTANCE)/float(CHISEL_FORCE[chisel_size]))
		help.text=_held_name()+": "+("Clear bulk stock." if chisel_size<=1 else "Use for controlled details.")+" %d separate direct hits can chip the outline." % needed
	elif stage==0 and held_tool==2:help.text="Rasp: slowly shave excess stock without damaging the figure."
	elif stage<3 and held_tool>=0 and not _tool_usable():help.text=_held_name()+" is in hand, but this step needs "+("a chisel or rasp." if stage==0 else "the rasp." if stage==1 else "the polishing cloth.")
	if stage==0 and removed>=ceili(waste_count*(1.0-DETAIL_REACH_FRACTION)) and not _can_final_trim():
		help.text="Rasp: safely shave hidden scraps." if held_tool==2 else "Use the rasp or Fine/Micro to reach hidden scraps. Chisels can still damage the figure."
	if _can_final_trim():
		help.text="Pick up the rasp or a Fine/Micro chisel to trim the last scraps." if not _trim_tool_ready() else "Ready for final trim. Clean the remaining scraps or finish them by hand."
	if stage==0 and not carve_hint.is_empty():help.text+="\n"+carve_hint
	if is_instance_valid(final_trim_button):
		final_trim_button.visible=_can_final_trim()
		final_trim_button.disabled=not _trim_tool_ready() or editing_design or capture_busy
	if stage==3 and surface.is_empty():help.text="The figure has been carved away. Start a fresh block to try again. No material was charged."
	counter.text=("%s stock cells left · %s bites" % [maxi(0,waste_count-removed),carve_bites]) if stage==0 else ("Touched %s / %s surface cells" % [marked,surface.size()]) if stage<3 else "Sculpture complete · free inspection"
	guide_btn.disabled=stage!=0
	if in_game:guide_btn.visible=stage==0
	if in_game and is_instance_valid(collect_button):
		name_input.visible=stage==3
		collect_button.visible=stage==3
		collect_button.disabled=capture_busy or not allowed_materials[medium] or surface.is_empty()
		collect_button.text="Keep piece · "+material_costs[medium]
		feedback_label.text=saved_message if not saved_message.is_empty() else ("Material is charged once when you keep the finished piece." if stage==3 else "Free practice until you keep the finished piece.")
	quality_label.text=("%s  ·  %d / 100" % [_grade(),quality_score()] if stage==3 else "Craftsmanship  %d / 100" % quality_score())+"\n%d permanent cuts · %d marks" % [damaged,scuffed-sanded_scuffs]
	quality_label.modulate=Color("#eea49a") if damaged>0 else Color("#eac688")
	if is_instance_valid(chisel_pick):chisel_pick.disabled=editing_design or stage!=0



func snapshot()->Dictionary:
	return {"model":model,"parts":custom_picks.duplicate(),"medium":medium,"stage":stage,"present":Marshalls.raw_to_base64(present),"done":Marshalls.raw_to_base64(done),"scuffs":Marshalls.raw_to_base64(scuffs),"outline_pressure":Marshalls.raw_to_base64(outline_pressure),"yaw":yaw,"bites":carve_bites,"chisel_size":chisel_size,"zoom":zoom_level,"pan":[pan_offset.x,pan_offset.y],"name":name_input.text if is_instance_valid(name_input) else ""}

func _restore_snapshot(s:Dictionary)->void:
	var m:=int(s.get("model",2));var mat:=int(s.get("medium",0));var st:=int(s.get("stage",0))
	if m<0 or m>3 or mat<0 or mat>2 or st<0 or st>3:return
	var p:=Marshalls.base64_to_raw(str(s.get("present","")));var d:=Marshalls.base64_to_raw(str(s.get("done","")));var marks:=Marshalls.base64_to_raw(str(s.get("scuffs","")))
	if p.size()!=N*N*N or d.size()!=p.size() or marks.size()!=p.size():return
	model=m;medium=mat
	if m==3:
		var picks:Variant=s.get("parts",[])
		if not picks is Array or picks.size()!=5:model=2;_new_blank();return
		var typed:Array[int]=[]
		for i in 5:
			var j:=int(picks[i])
			if j<(-1 if i>=2 else 0) or j>=[20,18,8,6,8][i]:model=2;_new_blank();return
			typed.append(j)
		custom_picks=typed;custom_mask=catalog.mask(typed);custom_mesh=catalog.mesh_for(typed)
	_new_blank()
	# Older in-progress blocks may still contain sealed void cells. Clear
	# them safely; this is never damage to the intended sculpture.
	for i in sealed_voids:p[i]=0
	for i in p.size():
		if p[i]>1 or d[i]>1 or marks[i]>2:return
		if d[i]!=0 and (p[i]==0 or target[i]==0):return
		if target[i]==0 and p[i]!=0 and st>0:return
	var pressure:=Marshalls.base64_to_raw(str(s.get("outline_pressure","")))
	present=p;done=d;scuffs=marks;stage=st;removed=0;marked=0;scuffed=0;sanded_scuffs=0;damaged=0
	# Previous draft format has no resistance data. Default to a fresh
	# guard without restoring or altering the already carved material.
	if pressure.size()==p.size():
		for i in pressure.size():
			if target[i]!=0 and present[i]!=0:
				outline_pressure[i]=mini(OUTLINE_RESISTANCE-1,int(pressure[i]))
	for i in p.size():
		if not present[i]:
			if target[i]!=0:damaged+=1
			else:removed+=1
		if done[i]:marked+=1
		if scuffs[i]:scuffed+=1
		if scuffs[i]==2:sanded_scuffs+=1
	carve_bites=maxi(0,int(s.get("bites",0)));yaw=float(s.get("yaw",.3));yaw_target=yaw
	chisel_size=clampi(int(s.get("chisel_size",1)),0,CHISEL_NAMES.size()-1)
	zoom_level=clampi(int(s.get("zoom",0)),0,ZOOM_LEVELS.size()-1)
	var pan:Variant=s.get("pan",[])
	if pan is Array and pan.size()==2 and is_finite(float(pan[0])) and is_finite(float(pan[1])) and zoom_level>0:
		pan_offset=Vector2(float(pan[0]),float(pan[1])).clamp(Vector2(-1.5,-1.5),Vector2(1.5,1.5))
	_update_camera()
	if stage==0 and removed>=waste_count:
		# Older checkpoints can contain a fully carved block with a stale
		# step number. Advance on load instead of waiting for another cut.
		_finish_carving()
	elif stage>0:
		_actual_surface()
		if surface.is_empty():stage=3
		_prepare_finish_mesh();_refresh_finish_mesh();voxel.hide();smooth_model.show();guide.hide()
		var ratio:=float(marked)/maxi(1,surface.size())
		sculpt_mat.set_shader_parameter("finish",.42*ratio if stage==1 else .42+.58*ratio if stage==2 else 1.0)
	else:
		for i in chunk_meshes.size():dirty_chunks[i]=true
		_rebuild_voxel()
	if is_instance_valid(name_input):name_input.text=str(s.get("name","")).left(30)
	_update_rack();_update_labels()

func _ask_exit()->void:
	if capture_busy:return
	if editing_design:_cancel_design()
	exit_requested.emit(snapshot())

func report_save(message:String,success:bool)->void:
	capture_busy=false;saved_message=message
	if success:
		_new_blank()
		name_input.clear()
	_update_labels()

func _collect_finished()->void:
	if not in_game or stage!=3 or capture_busy or surface.is_empty() or not allowed_materials[medium]:return
	capture_busy=true;saved_message="Rendering your inventory sprite…";_update_labels()
	var png:String=await _render_sprite()
	if png.is_empty():
		report_save("Could not render the sprite. Your sculpture is still here.",false);return
	save_requested.emit({"name":name_input.text,"material":["wood","stone","metal"][medium],"parts":custom_picks.duplicate() if model==3 else [],"preset":model if model<3 else -1,"quality":quality_score(),"sprite_png":png})

func _render_sprite()->String:
	if stage!=3 or not is_instance_valid(smooth_model.mesh):return ""
	var vp:=SubViewport.new();vp.size=Vector2i(256,256);vp.transparent_bg=true;vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(vp)
	var mesh:=MeshInstance3D.new();mesh.mesh=smooth_model.mesh;mesh.material_override=sculpt_mat;vp.add_child(mesh)
	var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(0,0,0,0);e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#e4d0bb");e.ambient_light_energy=.65;env.environment=e;vp.add_child(env)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-42,-38,0);light.light_energy=.85;light.light_color=Color("#fff1d4");vp.add_child(light)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.6;cam.current=true;vp.add_child(cam)
	var center:=mesh.mesh.get_aabb().get_center()
	cam.position=center+Vector3(sin(yaw)*6.7,2.1,cos(yaw)*6.7);cam.look_at(center)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im:=vp.get_texture().get_image()
	vp.queue_free()
	if im==null or im.is_empty():return ""
	im.convert(Image.FORMAT_RGBA8)
	var used:=im.get_used_rect()
	if used.size.x<=0 or used.size.y<=0 or used.size.x==256 and used.size.y==256:return ""
	im=im.get_region(used)
	var factor:=176.0/maxf(im.get_width(),im.get_height());im.resize(maxi(1,roundi(im.get_width()*factor)),maxi(1,roundi(im.get_height()*factor)),Image.INTERPOLATE_LANCZOS)
	var result:=Image.create_empty(192,192,false,Image.FORMAT_RGBA8);result.fill(Color.TRANSPARENT)
	result.blit_rect(im,Rect2i(Vector2i.ZERO,im.get_size()),(Vector2i(192,192)-im.get_size())/2)
	return Marshalls.raw_to_base64(result.save_png_to_buffer())


func _unhandled_input(event:InputEvent)->void:
	if in_game and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_ask_exit()
