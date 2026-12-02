class_name Yacht
extends Node3D
## The yacht in the scene: builds its meshes once (YachtBuilder) and each
## frame poses the hull (heading, heel, pitch, roll, heave), boom, jib, sails,
## rudder, wheel, sheets, wind indicator and ensign from the sailing model.
## Draw calls: hull 1, boom 1, rudder 1, wheel 1, main 1, jib 1, flag 1,
## windex 1, sheets 3.

const SAIL_AABB := AABB(Vector3(-8, -3, -8), Vector3(16, 18, 16))

var voxel_faces := 0
var build_ms := 0.0

var _hull: MeshInstance3D
var _boom: MeshInstance3D
var _rudder_mi: MeshInstance3D
var mode := -1
var _boom_pivot: Node3D
var _jib_pivot: Node3D
var _jib_axis := Vector3.UP
var _rudder: Node3D
var _wheel: Node3D
var _windex: Node3D
var _flag_pivot: Node3D
var _main_mat: ShaderMaterial
var _jib_mat: ShaderMaterial
var _flag_mat: ShaderMaterial
var _mainsheet: MeshInstance3D
var _jibsheet: MeshInstance3D
var _jibsheet2: MeshInstance3D
var _rode: MeshInstance3D
var _cover: MeshInstance3D
var _jib_clew := Vector3.ZERO
var _jib_tack := Vector3.ZERO


func build(voxel_material: Material) -> void:
	var t0 := Time.get_ticks_usec()
	var b := YachtBuilder.new()
	_hull = MeshInstance3D.new()
	_hull.name = "Hull"
	add_child(_hull)

	_boom_pivot = Node3D.new()
	_boom_pivot.name = "BoomPivot"
	_boom_pivot.position = YachtBuilder.GOOSENECK
	add_child(_boom_pivot)
	_boom = MeshInstance3D.new()
	_boom_pivot.add_child(_boom)
	# Navy sail cover laced over the flaked main whenever she is furled.
	var ck := PolyKit.new()
	ck.box(Vector3(-0.2, -0.08, 0.12), Vector3(0.2, 0.5, YachtBuilder.BOOM_LEN - 0.3), Color(0.11, 0.18, 0.33), PolyKit.MATTE, PolyKit.Pattern.CANVAS, 0.12)
	ck.box(Vector3(-0.14, 0.45, 0.0), Vector3(0.14, 0.68, 0.35), Color(0.11, 0.18, 0.33), PolyKit.MATTE, PolyKit.Pattern.CANVAS, 0.08)
	_cover = MeshInstance3D.new()
	_cover.mesh = ck.to_mesh(WorldLook.poly_material())
	_cover.visible = false
	_boom_pivot.add_child(_cover)
	# Her name on the transom, in gilt.
	var name_lbl := Label3D.new()
	name_lbl.text = "WREN\nSALTMERE"
	name_lbl.font_size = 64
	name_lbl.pixel_size = 0.0032
	name_lbl.line_spacing = -18.0
	name_lbl.modulate = Color(0.86, 0.66, 0.3)
	name_lbl.outline_size = 0
	name_lbl.shaded = true
	name_lbl.position = Vector3(0.0, 0.66, YachtBuilder.transom_z(0.66) + 0.035)
	name_lbl.rotation = Vector3(deg_to_rad(20.0), 0.0, 0.0)   # lies on the raked transom
	add_child(name_lbl)

	var rz := YachtBuilder.RUDDER_Z
	_rudder = Node3D.new()
	_rudder.position = Vector3(0, YachtBuilder.keel_line(YachtBuilder.t_of(rz)) + 0.05, rz)
	add_child(_rudder)
	_rudder_mi = MeshInstance3D.new()
	_rudder.add_child(_rudder_mi)

	_wheel = Node3D.new()
	_wheel.position = YachtBuilder.WHEEL_POS + Vector3(0, 0.05, 0.12)
	add_child(_wheel)
	var wm := MeshInstance3D.new()
	wm.mesh = b.build_wheel(voxel_material)
	_wheel.add_child(wm)

	_windex = Node3D.new()
	_windex.position = YachtBuilder.masthead() + Vector3(0, 0.25, 0)
	add_child(_windex)
	var xm := MeshInstance3D.new()
	xm.mesh = b.build_windex(voxel_material)
	xm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_windex.add_child(xm)
	apply_mode(ArtStyle.mode)

	# Mainsail, in boom-pivot space.
	var shader := load("res://src/yacht/sail.gdshader") as Shader
	_main_mat = ShaderMaterial.new()
	_main_mat.shader = shader
	var head_y := YachtBuilder.MAST_TOP - 0.4 - YachtBuilder.GOOSENECK.y
	_main_mat.set_shader_parameter("tack_pt", Vector3(0, 0.06, 0.02))
	_main_mat.set_shader_parameter("head_pt", Vector3(0, head_y, 0.0))
	_main_mat.set_shader_parameter("clew_pt", Vector3(0, 0.1, YachtBuilder.BOOM_LEN - 0.2))
	_main_mat.set_shader_parameter("head_leech", Vector3(0, head_y - 0.05, 0.62))
	_main_mat.set_shader_parameter("roach", 0.45)
	_main_mat.set_shader_parameter("furl_mode", 0.0)
	_main_mat.set_shader_parameter("foot_shelf", 1.0)
	_main_mat.set_shader_parameter("panels", 11.0)
	var main := MeshInstance3D.new()
	main.name = "Mainsail"
	main.mesh = ClothGrid.build(12, 28, _main_mat, SAIL_AABB)
	_boom_pivot.add_child(main)

	# Jib (roller-furling genoa), in jib-pivot space: the pivot turns about the forestay.
	var stem := YachtBuilder.stem_head()
	var mh := YachtBuilder.masthead() + Vector3(0, 0, -0.12)
	_jib_axis = (mh - stem).normalized()
	_jib_tack = stem + _jib_axis * 0.35
	var head := stem + (mh - stem) * 0.93
	_jib_clew = Vector3(0.0, 1.75, -0.55)
	_jib_pivot = Node3D.new()
	_jib_pivot.name = "JibPivot"
	_jib_pivot.position = _jib_tack
	add_child(_jib_pivot)
	_jib_mat = ShaderMaterial.new()
	_jib_mat.shader = shader
	_jib_mat.set_shader_parameter("tack_pt", Vector3.ZERO)
	_jib_mat.set_shader_parameter("head_pt", head - _jib_tack)
	_jib_mat.set_shader_parameter("clew_pt", _jib_clew - _jib_tack)
	_jib_mat.set_shader_parameter("head_leech", head - _jib_tack + Vector3(0, -0.08, 0.1))
	_jib_mat.set_shader_parameter("roach", 0.0)
	_jib_mat.set_shader_parameter("furl_mode", 1.0)
	_jib_mat.set_shader_parameter("foot_shelf", 0.0)
	_jib_mat.set_shader_parameter("draft", 0.38)
	_jib_mat.set_shader_parameter("panels", 12.0)
	_jib_mat.set_shader_parameter("phase", 3.7)
	var jib := MeshInstance3D.new()
	jib.name = "Jib"
	jib.mesh = ClothGrid.build(12, 28, _jib_mat, SAIL_AABB)
	_jib_pivot.add_child(jib)

	# Ensign on the stern staff.
	_flag_pivot = Node3D.new()
	_flag_pivot.position = Vector3(0.74, YachtBuilder.sheer(0.99) + 0.75, 5.33)
	add_child(_flag_pivot)
	_flag_mat = ShaderMaterial.new()
	_flag_mat.shader = load("res://src/yacht/flag.gdshader")
	var flag := MeshInstance3D.new()
	flag.mesh = ClothGrid.build(10, 4, _flag_mat, AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2)))
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flag_pivot.add_child(flag)

	# Running rigging: three straight lines re-posed each frame (no meshing).
	var tube := CylinderMesh.new()
	tube.top_radius = 0.012
	tube.bottom_radius = 0.012
	tube.height = 1.0
	tube.radial_segments = 4
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.85, 0.82, 0.74)
	rope.roughness = 0.9
	tube.material = rope
	_mainsheet = _line(tube)
	_jibsheet = _line(tube)
	_jibsheet2 = _line(tube)
	_rode = _line(tube)
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Show the hull, spars and rudder in an art mode (meshes cached per mode).
func apply_mode(m: int) -> void:
	if m == mode:
		return
	mode = m
	var v := YachtBuilder.variant(m)
	_hull.mesh = v.hull
	_boom.mesh = v.boom
	_rudder_mi.mesh = v.rudder
	voxel_faces = v.faces


func _line(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _pose_line(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var y := d
	var x := d.cross(Vector3.FORWARD if absf(d.normalized().z) < 0.9 else Vector3.UP).normalized()
	var z := x.cross(d.normalized())
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)


func update_pose(m: SailingModel, p: SailPose, motion: BoatMotion) -> void:
	# Hull attitude: yaw to the heading (north = -Z), then pitch, then heel/roll.
	var yaw := Basis(Vector3.UP, -deg_to_rad(m.heading))
	var att := Basis(Vector3.RIGHT, deg_to_rad(motion.pitch)) * Basis(Vector3.BACK, deg_to_rad(motion.heel + motion.roll))
	transform = Transform3D(yaw * att, Vector3(0, motion.heave, 0))

	_boom_pivot.rotation = Vector3(0, deg_to_rad(p.boom), 0)
	_jib_pivot.basis = Basis(_jib_axis, deg_to_rad(p.jib))
	_rudder.rotation = Vector3(0, deg_to_rad(28.0) * m.rudder, 0)
	_wheel.rotation = Vector3(0, 0, -m.rudder * 2.2)
	_windex.rotation = Vector3(0, -deg_to_rad(m.awa), 0)
	_flag_pivot.rotation = Vector3(0, -deg_to_rad(m.awa), 0)

	var side := signf(p.main_fill) if p.main_fill != 0.0 else 1.0
	_main_mat.set_shader_parameter("fill", p.main_fill)
	_main_mat.set_shader_parameter("depth", p.main_depth)
	_main_mat.set_shader_parameter("twist", deg_to_rad(p.twist) * side)
	_main_mat.set_shader_parameter("luff", p.main_luff)
	_main_mat.set_shader_parameter("power", p.power)
	_main_mat.set_shader_parameter("hoist", m.hoist)
	var jside := signf(p.jib_fill) if p.jib_fill != 0.0 else 1.0
	_jib_mat.set_shader_parameter("fill", p.jib_fill)
	_jib_mat.set_shader_parameter("depth", p.jib_depth)
	_jib_mat.set_shader_parameter("twist", deg_to_rad(p.twist * 0.8) * jside)
	_jib_mat.set_shader_parameter("luff", p.jib_luff)
	_jib_mat.set_shader_parameter("power", p.power)
	_jib_mat.set_shader_parameter("hoist", m.hoist)
	_flag_mat.set_shader_parameter("power", clampf(m.aws_kn / 16.0, 0.1, 1.3))

	# Mainsheet: boom to the traveller car, which slides to leeward.
	var boom_pt := _boom_pivot.transform * Vector3(0, -0.22, 2.2)
	var car := Vector3(clampf(sin(deg_to_rad(p.boom)) * 2.0, -0.85, 0.85), YachtBuilder.sheer(YachtBuilder.t_of(1.05)) + 0.12, 1.05)
	_pose_line(_mainsheet, boom_pt, car)
	_cover.visible = m.hoist < 0.12
	# Anchor rode from the bow roller down into the water.
	_rode.visible = m.anchored
	if m.anchored:
		_pose_line(_rode, Vector3(0, YachtBuilder.sheer(0.0) + 0.1, -5.5), Vector3(0, -2.6, -9.5))
	# Jib sheet: clew -> lead block -> winch on the leeward side.
	var visible := m.hoist > 0.15
	_jibsheet.visible = visible
	_jibsheet2.visible = visible
	if visible:
		var clew_local := _jib_clew - _jib_tack
		var u := m.hoist
		var clew := _jib_pivot.transform * (clew_local * u)
		var sx := signf(p.jib) if absf(p.jib) > 0.5 else 1.0
		var lead := Vector3(sx * 1.4, YachtBuilder.sheer(YachtBuilder.t_of(0.4)) + 0.12, 0.4)
		var winch := Vector3(sx * 1.12, YachtBuilder.sheer(YachtBuilder.t_of(1.45)) + 0.45, 1.45)
		_pose_line(_jibsheet, clew, lead)
		_pose_line(_jibsheet2, lead, winch)
