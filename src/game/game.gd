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
	_show(_make_sea(false))
	await _fade_to(0.0, 0.8)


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
	await _fade_to(0.0, 1.2)
	_busy = false


func _on_cast_off() -> void:
	if _busy:
		return
	_busy = true
	_caption.text = "Casting off\n\nTHE LITTLE OCEAN"
	await _fade_to(1.0, 1.2)
	await get_tree().process_frame
	_show(_make_sea(true))
	await get_tree().process_frame
	await _fade_to(0.0, 1.2)
	_busy = false
