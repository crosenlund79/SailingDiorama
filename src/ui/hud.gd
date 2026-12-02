class_name Hud
extends CanvasLayer
## Minimal, unobtrusive HUD: a small compass rose (heading, true wind) with
## wind / heading / speed / point of sail / trim / engine / anchor readouts,
## a short-lived message line and a toggleable controls hint. Mission 002:
## the harbour's distance and bearing (orange mark on the compass) and a
## "Make landfall" button when she is close enough.

signal landfall_pressed

const HELP := "Steer A/D or ←/→   Trim W/S or ↑/↓   Tack T   Jibe J   Engine M   Sails F   Anchor X   Landfall L\nCamera: drag mouse to orbit & tilt, wheel to zoom · Q/E orbit · R/V tilt · +/− zoom · C reset view    Wind [ ] strength  , . direction    H hide help"

var _panel: PanelContainer
var _lines: Label
var _compass: Control
var _msg: Label
var _help: Label
var _title: Label
var _msg_t := 0.0
var _title_t := 7.0
var _heading := 0.0
var _wind_from := 0.0
var _wind_kn := 0.0
var _harbour_bearing := -1.0
var _harbour_line := ""
var _landfall: Button


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.09, 0.42)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.position = Vector2(18, -18)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 18
	_panel.offset_bottom = -18
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_panel.add_child(row)
	_compass = Control.new()
	_compass.custom_minimum_size = Vector2(108, 108)
	_compass.draw.connect(_draw_compass)
	row.add_child(_compass)
	_lines = Label.new()
	_lines.add_theme_font_size_override("font_size", 14)
	_lines.add_theme_color_override("font_color", Color(0.93, 0.94, 0.92, 0.92))
	_lines.add_theme_constant_override("line_spacing", 2)
	row.add_child(_lines)

	_msg = _label(root, 20, Control.PRESET_CENTER_TOP)
	_msg.offset_top = 26
	_help = _label(root, 13, Control.PRESET_CENTER_BOTTOM)
	_help.offset_bottom = -14
	_help.text = HELP
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92, 0.62))
	_help.position.x += 120
	_title = _label(root, 16, Control.PRESET_TOP_LEFT)
	_title.offset_left = 20
	_title.offset_top = 16
	_title.text = "THE LITTLE OCEAN  ·  Sailing Diorama"
	_landfall = Button.new()
	_landfall.text = "  ⚓  Make landfall at Saltmere  (L)  "
	_landfall.add_theme_font_size_override("font_size", 17)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.06, 0.1, 0.16, 0.78)
	bs.set_corner_radius_all(8)
	bs.border_color = Color(0.95, 0.72, 0.35, 0.9)
	bs.set_border_width_all(1)
	bs.content_margin_top = 8
	bs.content_margin_bottom = 8
	for st in ["normal", "hover", "pressed", "focus"]:
		var b2 := bs.duplicate() as StyleBoxFlat
		if st == "hover":
			b2.bg_color = Color(0.1, 0.16, 0.24, 0.9)
		_landfall.add_theme_stylebox_override(st, b2)
	_landfall.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	_landfall.offset_top = 64
	_landfall.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_landfall.visible = false
	_landfall.focus_mode = Control.FOCUS_NONE
	_landfall.pressed.connect(func() -> void: landfall_pressed.emit())
	root.add_child(_landfall)


func _label(parent: Control, size: int, preset: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.96, 0.96, 0.93, 0.9))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_KEEP_SIZE)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func toggle_help() -> void:
	_help.visible = not _help.visible


func message(text: String) -> void:
	_msg.text = text
	_msg_t = 3.0


static func compass_name(deg: float) -> String:
	var names := ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
	return names[int(round(fposmod(deg, 360.0) / 22.5)) % 16]


func update(m: SailingModel, dt: float) -> void:
	_heading = m.heading
	_wind_from = m.wind.from_deg
	_wind_kn = m.wind.speed_kn
	var tack := ""
	if absf(m.twa) > 1.0 and absf(m.twa) < 179.0:
		tack = "  (%s tack)" % ("starboard" if m.twa > 0.0 else "port")
	var sails := "Set" if m.hoist > 0.98 else ("Furled" if m.hoist < 0.02 else ("Hoisting" if m.sails_wanted else "Furling"))
	_lines.text = _harbour_line + "WIND     %4.1f kn from %s (%03d°)\nHEADING  %03d°   SPEED  %4.1f kn\nSAILING  %s%s\nTRIM     %s  · sheet %d%%\nENGINE   %s   ANCHOR  %s   SAILS  %s" % [
		m.wind.speed_kn, compass_name(m.wind.from_deg), int(round(m.wind.from_deg)) % 360,
		int(round(m.heading)) % 360, m.speed_kn(),
		"At anchor" if m.anchored else ("Motoring" if m.engine_on and m.hoist < 0.5 else SailingModel.point_of_sail(m.twa)), tack if not m.anchored else "",
		m.trim_status(), int(round((1.0 - m.sheet) * 100.0)),
		"On" if m.engine_on else "Off", "Down" if m.anchored else "Up", sails]
	_compass.queue_redraw()
	if _msg_t > 0.0:
		_msg_t -= dt
		_msg.modulate.a = clampf(_msg_t / 0.6, 0.0, 1.0)
	if _title_t > 0.0:
		_title_t -= dt
		_title.modulate.a = clampf(_title_t / 1.5, 0.0, 1.0)


func set_harbour(dist: float, bearing: float, in_range: bool) -> void:
	_harbour_bearing = bearing
	_harbour_line = "HARBOUR  Saltmere %s, bearing %03d°\n" % [
		("%d m" % int(dist)) if dist < 1852.0 * 0.3 else ("%.1f nm" % (dist / 1852.0)), int(round(bearing)) % 360]
	_landfall.visible = in_range


func _draw_compass() -> void:
	var c := _compass.size * 0.5
	var r := minf(c.x, c.y) - 4.0
	_compass.draw_circle(c, r, Color(0.0, 0.0, 0.0, 0.18))
	_compass.draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 1.2, true)
	for i in 16:
		var a := deg_to_rad(i * 22.5)
		var d := Vector2(sin(a), -cos(a))
		var l := 7.0 if i % 4 == 0 else 3.5
		_compass.draw_line(c + d * (r - l), c + d * r, Color(1, 1, 1, 0.45), 1.0, true)
	var font := ThemeDB.fallback_font
	_compass.draw_string(font, c + Vector2(-4, -r + 19), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.7))
	# Harbour: small orange mark on the rim.
	if _harbour_bearing >= 0.0:
		var hbr := deg_to_rad(_harbour_bearing)
		var hd := Vector2(sin(hbr), -cos(hbr))
		_compass.draw_circle(c + hd * (r - 6.0), 4.0, Color(0.98, 0.62, 0.22, 0.95))
	# Boat (heading).
	var h := deg_to_rad(_heading)
	var f := Vector2(sin(h), -cos(h))
	var s := Vector2(-f.y, f.x)
	_compass.draw_colored_polygon(PackedVector2Array([c + f * 20.0, c - f * 14.0 + s * 6.0, c - f * 14.0 - s * 6.0]), Color(0.95, 0.94, 0.88, 0.9))
	# True wind: arrow from the rim toward the centre, from where it blows.
	var w := deg_to_rad(_wind_from)
	var wd := Vector2(sin(w), -cos(w))
	var tip := c + wd * (r - 20.0)
	var tail := c + wd * (r - 2.0)
	var wc := Color(0.55, 0.85, 1.0, 0.95)
	_compass.draw_line(tail, tip, wc, 2.5, true)
	var ws := Vector2(-wd.y, wd.x)
	_compass.draw_colored_polygon(PackedVector2Array([tip - wd * 2.0, tip + wd * 7.0 + ws * 5.0, tip + wd * 7.0 - ws * 5.0]), wc)
