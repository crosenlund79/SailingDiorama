class_name HarbourHud
extends CanvasLayer
## Restrained harbour UI: place name and where the Captain is (top left), a
## contextual hint line (bottom), a tooltip by the mouse over interactables,
## short messages, and the interaction panel opened when the Captain reaches
## a place (title, a few lines of text, a row of buttons).

var _status: Label
var _hint: Label
var _tip: Label
var _msg: Label
var _msg_t := 0.0
var _panel: PanelContainer
var _ptitle: Label
var _pbody: Label
var _pbuttons: HBoxContainer
var stats: Label


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var title := _label(root, 18, Color(0.97, 0.95, 0.9, 0.95))
	title.position = Vector2(22, 16)
	title.text = "SALTMERE HARBOUR"
	_status = _label(root, 14, Color(0.95, 0.94, 0.9, 0.8))
	_status.position = Vector2(22, 42)
	stats = _label(root, 13, Color(1, 1, 1, 0.9))
	stats.position = Vector2(22, 64)
	stats.visible = false
	_hint = _label(root, 14, Color(0.97, 0.96, 0.92, 0.72))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_bottom = -16
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg = _label(root, 19, Color(0.98, 0.96, 0.9, 0.95))
	_msg.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	_msg.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_msg.offset_top = 26
	_tip = _label(root, 15, Color(1.0, 0.9, 0.7, 1.0))
	_tip.visible = false

	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.12, 0.86)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.95, 0.78, 0.45, 0.55)
	sb.set_border_width_all(1)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -48
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.visible = false
	root.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	_ptitle = Label.new()
	_ptitle.add_theme_font_size_override("font_size", 19)
	_ptitle.add_theme_color_override("font_color", Color(1.0, 0.86, 0.6))
	v.add_child(_ptitle)
	_pbody = Label.new()
	_pbody.add_theme_font_size_override("font_size", 15)
	_pbody.add_theme_color_override("font_color", Color(0.94, 0.93, 0.9))
	_pbody.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pbody.custom_minimum_size = Vector2(516, 0)
	v.add_child(_pbody)
	_pbuttons = HBoxContainer.new()
	_pbuttons.add_theme_constant_override("separation", 10)
	v.add_child(_pbuttons)


func _label(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func set_status(text: String) -> void:
	_status.text = text


func set_hint(text: String) -> void:
	_hint.text = text


func message(text: String, seconds: float = 3.0) -> void:
	_msg.text = text
	_msg_t = seconds


func tooltip(text: String, at: Vector2) -> void:
	_tip.visible = text != ""
	_tip.text = text
	_tip.position = at + Vector2(18, 8)


func is_panel_open() -> bool:
	return _panel.visible


## buttons: Array of [label, Callable]; a callable may return true to keep the
## panel open (e.g. to update its text).
func show_panel(title: String, body: String, buttons: Array) -> void:
	_ptitle.text = title
	_pbody.text = body
	for c in _pbuttons.get_children():
		c.queue_free()
	for b in buttons:
		var btn := Button.new()
		btn.text = "  %s  " % b[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 15)
		var cb: Callable = b[1]
		btn.pressed.connect(func() -> void:
			var keep: Variant = cb.call()
			if not (keep is bool and keep):
				close_panel())
		_pbuttons.add_child(btn)
	_panel.visible = true


func set_panel_body(body: String) -> void:
	_pbody.text = body


func close_panel() -> void:
	_panel.visible = false


func _process(dt: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= dt
		_msg.modulate.a = clampf(_msg_t / 0.6, 0.0, 1.0)
