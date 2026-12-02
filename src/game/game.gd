class_name Game
extends Node
## Root of the prototype: owns the little bit of state that outlives a scene
## (wind, harbour errands) and switches between the open-sea diorama and the
## harbour diorama behind a short fade with a caption.

const SEA_SCENE := preload("res://src/sea/sea_scene.tscn")

var wind_from := 40.0
var wind_kn := 12.0
var flags := {}                  ## harbour errands done (dues paid, chart bought, ...)
var current: Node
var _fade: ColorRect
var _caption: Label
var _busy := false
var _pending_view := 0
var _mode_buttons: Array[Button] = []
var _note: Label
var _note_t := 0.0

const VIEW_NAMES := ["Overview", "Yacht side", "Close-up", "Sailing"]


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.04, 0.07, 0.1, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_caption = Label.new()
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caption.grow_vertical = Control.GROW_DIRECTION_BOTH
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 26)
	_caption.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	layer.add_child(_caption)
	_build_selector()
	_show(_make_sea(false))
	await _fade_to(0.0, 0.8)


# ----------------------------------------------- art shootout (M002.1) ---

func _build_selector() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.09, 0.5)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -14
	panel.offset_top = 12
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var row1 := HBoxContainer.new()
	v.add_child(row1)
	row1.add_child(_small_label("ART"))
	for m in 3:
		var b := _small_button("%d %s" % [m + 1, ArtStyle.NAMES[m]])
		b.toggle_mode = true
		b.pressed.connect(set_art_mode.bind(m))
		row1.add_child(b)
		_mode_buttons.append(b)
	var row2 := HBoxContainer.new()
	v.add_child(row2)
	row2.add_child(_small_label("VIEW"))
	for i in 4:
		var b := _small_button("F%d %s" % [i + 5, VIEW_NAMES[i]])
		b.pressed.connect(show_view.bind(i + 1))
		row2.add_child(b)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 13)
	_note.add_theme_color_override("font_color", Color(1.0, 0.9, 0.7, 0.95))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_note)
	_refresh_selector()


func _small_label(t: String) -> Label:
	var l := Label.new()
	l.text = t + "  "
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.9, 0.9, 0.88, 0.7))
	l.custom_minimum_size = Vector2(38, 0)
	return l


func _small_button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	return b


func _refresh_selector() -> void:
	for i in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(i == ArtStyle.mode)


## Switch every visible model to another modelling technique, in place.
func set_art_mode(m: int) -> void:
	if m == ArtStyle.mode:
		_refresh_selector()
		return
	_note.text = "Building %s models..." % ArtStyle.NAMES[m]
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	ArtStyle.mode = m
	if current != null and current.has_method("apply_art"):
		current.apply_art(m)
	_note.text = "%s  (switch %d ms)" % [ArtStyle.NAMES[m], int((Time.get_ticks_usec() - t0) / 1000.0)]
	_note_t = 3.0
	_refresh_selector()


## Comparison camera presets: 1 overview, 2 yacht side, 3 close-up (harbour),
## 4 sailing (open sea). Changes scene when needed.
func show_view(n: int) -> void:
	if _busy:
		return
	var want_harbour := n <= 3
	if want_harbour and not (current is HarbourScene):
		_pending_view = n
		_on_landfall()
	elif not want_harbour and not (current is SeaScene):
		_pending_view = n
		_on_cast_off()
	elif current.has_method("apply_view"):
		current.apply_view(n)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1:
			set_art_mode(ArtStyle.Mode.VOXEL)
		KEY_2:
			set_art_mode(ArtStyle.Mode.HYBRID)
		KEY_3:
			set_art_mode(ArtStyle.Mode.TRADITIONAL)
		KEY_F5, KEY_F6, KEY_F7, KEY_F8:
			show_view(event.physical_keycode - KEY_F5 + 1)


func _process(dt: float) -> void:
	if _note_t > 0.0:
		_note_t -= dt
		if _note_t <= 0.0:
			_note.text = ""


func _make_sea(near_harbour: bool) -> Node:
	var sea: SeaScene = SEA_SCENE.instantiate()
	sea.start_near_harbour = near_harbour
	sea.wind_from = wind_from
	sea.wind_kn = wind_kn
	sea.landfall_requested.connect(_on_landfall)
	return sea


func _make_harbour() -> Node:
	var h := HarbourScene.new()
	h.name = "Harbour"
	h.game = self
	h.cast_off_requested.connect(_on_cast_off)
	return h


func _show(scene: Node) -> void:
	if current != null:
		current.queue_free()
	current = scene
	add_child(scene)


func _fade_to(alpha: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, seconds)
	tw.parallel().tween_property(_caption, "modulate:a", alpha, seconds * 0.8)
	await tw.finished


func _on_landfall() -> void:
	if _busy:
		return
	_busy = true
	var sea := current as SeaScene
	if sea != null:
		wind_from = sea.model.wind.base_from_deg
		wind_kn = sea.model.wind.base_kn
	_caption.text = "Making landfall\n\nSALTMERE HARBOUR"
	await _fade_to(1.0, 1.4)
	await get_tree().process_frame
	_show(_make_harbour())
	await get_tree().process_frame
	_apply_pending_view()
	await _fade_to(0.0, 1.2)
	_busy = false


func _apply_pending_view() -> void:
	if _pending_view > 0 and current.has_method("apply_view"):
		current.apply_view(_pending_view)
	_pending_view = 0


func _on_cast_off() -> void:
	if _busy:
		return
	_busy = true
	_caption.text = "Casting off\n\nTHE LITTLE OCEAN"
	await _fade_to(1.0, 1.2)
	await get_tree().process_frame
	_show(_make_sea(true))
	await get_tree().process_frame
	_apply_pending_view()
	await _fade_to(0.0, 1.2)
	_busy = false
