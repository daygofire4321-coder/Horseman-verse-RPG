extends CanvasLayer
## Non-mutating modal: one history entry or one actual discovered illustration.
const Ledger := preload("res://scripts/core/vn_archive.gd")
var game: Control
var shield: ColorRect
var body: VBoxContainer
var campaign := "love_beyond"
var gallery_mode := false
var index := 0
var entries: Array = []
func setup(host: Control, id: String, gallery: bool) -> void:
	game = host
	campaign = id
	gallery_mode = gallery
	entries = Ledger.gallery(id) if gallery else Ledger.history(id)
	index = 0 if gallery else maxi(0,entries.size()-1)
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "VNArchiveOverlay"
func _ready() -> void:
	shield = ColorRect.new()
	shield.color = Color("#080b15f6")
	shield.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_render)
	_render()
func _label(parent: Node,text: String,points: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",Color("#f5eddc"))
	parent.add_child(label)
	return label
func _button(parent: Node,id: String,text: String,action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	b.custom_minimum_size.y = 44
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game._polish_button(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
func _step(delta: int) -> void:
	index = clampi(index+delta,0,maxi(0,entries.size()-1))
	_render()
func _render() -> void:
	if not is_instance_valid(shield): return
	for child in shield.get_children():
		shield.remove_child(child)
		child.queue_free()
	var view := get_viewport().get_visible_rect().size
	var margin := MarginContainer.new()
	shield.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,10)
	var center := CenterContainer.new()
	margin.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(700.0,view.x-24.0),minf(430.0,view.y-24.0))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#151928")
	style.border_color = Color("#b89664")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	body = VBoxContainer.new()
	panel.add_child(body)
	_label(body,"STORY GALLERY" if gallery_mode else "DIALOGUE HISTORY",20)
	var text_view := VBoxContainer.new()
	text_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(text_view)
	if entries.is_empty():
		_label(text_view,"Only viewed story art will appear here." if gallery_mode else "No dialogue viewed yet.",16)
	else:
		var row: Dictionary = entries[index]
		_label(text_view,str(row.get("title","Illustration")) if gallery_mode else str(row.get("speaker","Narrator")),17)
		if gallery_mode:
			var image := TextureRect.new()
			image.name = "VNDiscoveredImage"
			var path := str(row.get("path",""))
			if path.begins_with("res://assets/") and ResourceLoader.exists(path,"Texture2D"):
				image.texture = load(path) as Texture2D
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.size_flags_vertical = Control.SIZE_EXPAND_FILL
			text_view.add_child(image)
		else:
			# The story has individual authored short lines. Long entries
			# wrap rather than clipping, with history navigation fixed below.
			var text := _label(text_view,str(row.get("text","")),17 if view.y>440 else 15)
			text.name = "VNHistoryText"
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(body,"%d / %d" % [index+1 if not entries.is_empty() else 0,entries.size()],14)
	var controls := HBoxContainer.new()
	body.add_child(controls)
	var prev := _button(controls,"VNArchivePrev","Prev",_step.bind(-1))
	prev.disabled = index<=0
	var next := _button(controls,"VNArchiveNext","Next",_step.bind(1))
	next.disabled = index>=entries.size()-1
	_button(controls,"VNArchiveBack","Back",queue_free)
