class_name HarbourScene
extends Node3D
## Saltmere Harbour (Mission 002, "Making Landfall"): the yacht moored on the
## visitors' pontoon, the Captain aboard, and a small quay to walk around.
## Point-and-click: click the ground to walk there (grid path), click a
## place (◆) to walk to it and use it; the gangway and the yacht take the
## Captain ashore and aboard; the helm casts off (emits cast_off_requested).
## WASD walks directly, for comparison with point-and-click.

signal cast_off_requested

const L := preload("res://src/harbour/harbour_layout.gd")
## Aboard, in yacht space: gangway gate -> side deck -> over the coaming -> cockpit.
const ABOARD_PATH := [
	Vector3(-1.45, 1.12, 0.6), Vector3(-1.45, 1.1, 1.8), Vector3(-1.12, 1.38, 2.05),
	Vector3(-0.8, 0.99, 2.2), Vector3(-0.3, 0.62, 2.55), Vector3(0.0, 0.62, 3.0),
]
const HELM_LOCAL := Vector3(0.0, 0.62, 4.02)

var game: Game
var layout := HarbourLayout.new()
var waves := Waves.new()
var model := SailingModel.new()
var pose := SailPose.new()
var motion := BoatMotion.new()

var ocean: OceanDiorama
var yacht: Yacht
var berth: Node3D
var captain: Captain
var camera: OrbitCamera
var hud: HarbourHud
var ambience: Ambience
var sun: DirectionalLight3D
var aboard := true
var interactables: Array[Dictionary] = []

var _dof: CameraAttributesPractical
var _hover: Dictionary = {}
var _pending := ""
var _pending_arg: Variant = null
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _marker_t := 9.0
var _ring: MeshInstance3D
var _lines: Array[MeshInstance3D] = []
var _line_ends: Array = []
var _cup: MeshInstance3D
var _drive_t := 0.0
var _voxel_mat: ShaderMaterial
var build_ms := 0.0


func _ready() -> void:
	var t0 := Time.get_ticks_usec()
	SeaScene.setup_input()
	_voxel_mat = WorldLook.voxel_material()
	sun = WorldLook.setup(self)
	sun.rotation_degrees = Vector3(-36.0, -24.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.82)

	var wind_from := 40.0
	if game != null:
		wind_from = game.wind_from
	model.wind.base_from_deg = wind_from
	model.wind.base_kn = 4.0
	waves.set_direction_now(wind_from)
	ocean = OceanDiorama.new()
	ocean.name = "Water"
	ocean.rect = Rect2(L.X0, L.QUAY_Z, L.X1 - L.X0, L.Z1 - L.QUAY_Z)
	ocean.depth = L.WATER_DEPTH
	ocean.walls = [false, true, true, true]
	ocean.with_plinth = false
	add_child(ocean)
	ocean.build(_voxel_mat)
	# Sheltered harbour water: clearer, greener, glassy.
	ocean.surface_material.set_shader_parameter("crest_tint", 0.04)
	ocean.surface_material.set_shader_parameter("deep_color", Color(0.04, 0.22, 0.25))
	ocean.surface_material.set_shader_parameter("mid_color", Color(0.07, 0.36, 0.38))
	ocean.surface_material.set_shader_parameter("shallow_color", Color(0.24, 0.58, 0.54))

	apply_art(ArtStyle.mode)
	var parts := HarbourBuilder.build_mode(ArtStyle.mode)
	for k in parts.signs:
		var sgn: Array = parts.signs[k]
		var lbl := Label3D.new()
		lbl.text = sgn[1]
		lbl.position = sgn[0]
		lbl.font_size = 64
		lbl.pixel_size = 0.0042 if k != "notices" else 0.0028
		lbl.modulate = Color(0.96, 0.9, 0.74) if k != "notices" else Color(0.95, 0.92, 0.84)
		lbl.outline_size = 0
		lbl.shaded = false
		add_child(lbl)
	_flag(Vector3(-5.5, L.LAND_Y + 7.6, -12.0))

	# The yacht on her berth, sails furled, fenders out, lines doubled.
	berth = Node3D.new()
	berth.name = "Berth"
	berth.position = L.BERTH
	add_child(berth)
	yacht = Yacht.new()
	yacht.name = "Yacht"
	berth.add_child(yacht)
	yacht.build(_voxel_mat)
	model.sails_wanted = false
	model.hoist = 0.0
	model.aws_kn = 5.0
	_fenders()
	_mooring_lines()

	captain = Captain.new()
	captain.name = "Captain"
	yacht.add_child(captain)
	captain.build(_voxel_mat)
	captain.position = Vector3(0.0, 0.62, 3.0)
	captain.facing = 90.0
	captain.arrived.connect(_on_arrived)

	camera = OrbitCamera.new()
	camera.name = "Camera"
	camera.DEFAULT_YAW = 22.0
	camera.DEFAULT_PITCH = 32.0
	camera.DEFAULT_DIST = 60.0
	camera.MIN_DIST = 12.0
	camera.MAX_DIST = 90.0
	camera.MIN_PITCH = 10.0
	camera.MAX_PITCH = 80.0
	camera.FOV_CLOSE = 40.0
	camera.CLOSE_FROM = 62.0
	camera.CLOSE_TO = 14.0
	camera.drag_with_left = false
	camera.focus = _camera_focus
	add_child(camera)
	_dof = WorldLook.make_dof(camera)

	_make_marker()
	hud = HarbourHud.new()
	add_child(hud)
	ambience = Ambience.new()
	add_child(ambience)
	_setup_interactables()
	_refresh_ui()
	hud.message("Welcome to Saltmere. The gangway (◆) takes you ashore.", 6.0)
	for i in 60:
		_simulate(1.0 / 60.0)
	build_ms = (Time.get_ticks_usec() - t0) / 1000.0


# ------------------------------------------------------------- set-up -----

func _flag(at: Vector3) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/yacht/flag.gdshader")
	mat.set_shader_parameter("size", Vector2(1.3, 0.85))
	mat.set_shader_parameter("power", 0.5)
	mat.set_shader_parameter("color_a", Color(0.08, 0.2, 0.42))
	var pivot := Node3D.new()
	pivot.position = at
	pivot.rotation = Vector3(0.0, -deg_to_rad(model.wind.base_from_deg), 0.0)   # streams downwind
	add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = ClothGrid.build(12, 6, mat, AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4)))
	pivot.add_child(mi)


func _fenders() -> void:
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.93, 0.93, 0.9)
	fm.roughness = 0.5
	var cap := CapsuleMesh.new()
	cap.radius = 0.11
	cap.height = 0.55
	cap.radial_segments = 8
	cap.rings = 2
	cap.material = fm
	for z in [-2.6, 0.2, 3.2]:
		var t := YachtBuilder.t_of(z)
		var f := MeshInstance3D.new()
		f.mesh = cap
		f.position = Vector3(-YachtBuilder.half_beam(t) - 0.08, 0.55, z)
		yacht.add_child(f)
		var line := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.008
		cyl.height = YachtBuilder.sheer(t) - 0.75
		cyl.radial_segments = 4
		line.mesh = cyl
		line.position = Vector3(-YachtBuilder.half_beam(t) + 0.05, 0.8 + cyl.height * 0.5, z)
		yacht.add_child(line)


func _mooring_lines() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.016
	tube.bottom_radius = 0.016
	tube.height = 1.0
	tube.radial_segments = 4
	tube.rings = 1
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.86, 0.83, 0.74)
	rope.roughness = 0.9
	tube.material = rope
	# [yacht-local cleat, pontoon cleat (world)]: bow line, fore spring, aft spring, stern line.
	_line_ends = [
		[Vector3(-0.75, YachtBuilder.sheer(0.09) + 0.12, -4.6), Vector3(3.56, 0.62, 1.6)],
		[Vector3(-1.5, YachtBuilder.sheer(0.4) + 0.1, -1.0), Vector3(3.56, 0.62, 9.4)],
		[Vector3(-1.4, YachtBuilder.sheer(0.7) + 0.1, 2.2), Vector3(3.56, 0.62, 4.0)],
		[Vector3(-1.2, YachtBuilder.sheer(0.95) + 0.12, 4.75), Vector3(3.56, 0.62, 11.6)],
	]
	for e in _line_ends:
		var mi := MeshInstance3D.new()
		mi.mesh = tube
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_lines.append(mi)


func _make_marker() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.26
	torus.outer_radius = 0.34
	torus.rings = 24
	torus.ring_segments = 4
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.albedo_color = Color(0.7, 0.95, 1.0, 0.0)
	torus.material = _marker_mat
	_marker = MeshInstance3D.new()
	_marker.mesh = torus
	_marker.scale = Vector3(1, 0.25, 1)
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marker)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.85, 0.55, 0.55)
	var rt := TorusMesh.new()
	rt.inner_radius = 0.42
	rt.outer_radius = 0.48
	rt.rings = 24
	rt.ring_segments = 4
	rt.material = rmat
	_ring = MeshInstance3D.new()
	_ring.mesh = rt
	_ring.scale = Vector3(1, 0.2, 1)
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func _setup_interactables() -> void:
	var y := L.LAND_Y
	var bm: Array = L.BUILDINGS.harbourmaster
	var ch: Array = L.BUILDINGS.chandlery
	var cf: Array = L.BUILDINGS.cafe
	var b := L.BERTH
	_add("harbourmaster", "Harbourmaster", "ashore", [AABB(Vector3(bm[0], y, bm[1]), Vector3(bm[2] - bm[0], bm[4], bm[3] - bm[1] + 0.4))],
		Vector3(-6.25, y, -4.85), 0.0, Vector3(-6.25, y + 4.1, -5.3), _harbourmaster)
	_add("chandlery", "Chandlery", "ashore", [AABB(Vector3(ch[0], y, ch[1]), Vector3(ch[2] - ch[0], ch[4], ch[3] - ch[1] + 0.4))],
		Vector3(8.75, y, -4.85), 0.0, Vector3(8.75, y + 3.6, -5.3), _chandlery)
	_add("cafe", "Café Lantern", "ashore", [AABB(Vector3(cf[0], y, cf[1]), Vector3(cf[2] - cf[0], cf[4], cf[3] - cf[1] + 2.3))],
		Vector3(-14.75, y, -3.72), 0.0, Vector3(-14.2, y + 3.4, -4.6), _cafe)
	_add("notices", "Notice board", "ashore", [AABB(Vector3(-0.2, y, -4.35), Vector3(1.6, 2.2, 0.5))],
		Vector3(0.6, y, -3.4), 0.0, Vector3(0.6, y + 2.5, -4.1), _notices)
	_add("fishing", "Fishing boat Morning Star", "ashore", [AABB(L.FISHING_BOAT + Vector3(-3.7, -0.5, -1.3), Vector3(7.4, 4.0, 2.6))],
		Vector3(-8.6, y, -3.45), 180.0, L.FISHING_BOAT + Vector3(0.4, 3.0, 0.0), _fishing)
	_add("gangway", "Gangway - go aboard", "ashore", [AABB(Vector3(3.3, 0.3, 6.3), Vector3(1.4, 1.3, 1.0))],
		L.GANGWAY_SHORE, -90.0, Vector3(4.0, 1.9, 6.8), _board)
	_add("yacht", "Your yacht, Wren", "ashore", [AABB(b + Vector3(-1.9, -0.6, -5.6), Vector3(3.8, 3.2, 11.0)), AABB(b + Vector3(-0.3, 2.6, -1.6), Vector3(0.6, 13.0, 0.8))],
		Vector3(3.45, L.PONTOON_Y, 9.3), -90.0, b + Vector3(0.0, 3.4, 2.8), _inspect_yacht)
	_add("helm", "Helm - cast off", "aboard", [AABB(b + Vector3(-1.1, 0.4, 2.6), Vector3(2.2, 2.0, 1.8))],
		Vector3.ZERO, 0.0, b + Vector3(0.0, 2.6, 3.8), _helm)


func _add(id: String, title: String, where: String, boxes: Array, approach: Vector3, face: float, mark: Vector3, action: Callable) -> void:
	var lbl := Label3D.new()
	lbl.text = "◆"
	lbl.font_size = 32
	lbl.pixel_size = 0.00055
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.07, 0.1, 0.6)
	lbl.modulate = Color(1.0, 0.82, 0.5, 0.75)
	lbl.position = mark
	add_child(lbl)
	interactables.append({"id": id, "title": title, "where": where, "boxes": boxes,
		"approach": approach, "face": face, "label": lbl, "action": action})


# ------------------------------------------------------------ per frame ---

func _camera_focus(c: float) -> Vector3:
	var home := Vector3(0.0, 1.0, -1.0)
	if captain == null:
		return home
	return home.lerp(captain.global_position + Vector3(0, 1.0, 0), 0.2 + 0.7 * c)


var _art := -1
var _art_nodes := {}

## Comparison presets (M002.1), identical in every art mode:
## 1 whole diorama, 2 low along the yacht's starboard side, 3 rooftops.
const VIEWS := {
	1: [22.0, 32.0, 60.0, null],
	2: [90.0, 6.0, 17.0, Vector3(6.0, 1.7, 6.2)],
	3: [24.0, 27.0, 21.0, Vector3(-10.5, 4.2, -7.5)],
}


func apply_view(n: int) -> void:
	if VIEWS.has(n):
		var v: Array = VIEWS[n]
		camera.set_view(v[0], v[1], v[2], v[3])


## Show the harbour in another art mode: each mode's meshes live in their
## own node (built on first use, then just shown/hidden); yacht and Captain
## swap their meshes. Layout, camera, water and gameplay are untouched.
func apply_art(m: int) -> void:
	if m == _art:
		return
	_art = m
	if not _art_nodes.has(m):
		var holder := Node3D.new()
		holder.name = "Art" + str(m)
		add_child(holder)
		for mesh in HarbourBuilder.build_mode(m).meshes:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			holder.add_child(mi)
		_art_nodes[m] = holder
	for k in _art_nodes:
		(_art_nodes[k] as Node3D).visible = k == m
	if yacht != null:
		yacht.apply_mode(m)
	if captain != null:
		captain.apply_mode(m)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	if ArtStyle.mode != _art:
		apply_art(ArtStyle.mode)
	_simulate(dt)
	_direct_walk(dt)
	ambience.set_levels(model, pose, 0.3)
	WorldLook.update_view(camera, _dof, sun)
	if _marker_t < 1.2:
		_marker_t += dt
		var k := _marker_t / 1.2
		var s := 1.0 + k * 0.8
		_marker.scale = Vector3(s, 0.25, s)
		var col := _marker_mat.albedo_color
		col.a = (1.0 - k) * 0.9
		_marker_mat.albedo_color = col
	_ring.rotation.y += dt * 0.8
	if hud.stats.visible:
		hud.stats.text = WorldLook.stats_text()


func _simulate(dt: float) -> void:
	waves.step(dt, Vector2.ZERO, model.wind.from_deg, 3.0)
	model.wind.step(dt)
	motion.step(model, waves, dt)
	motion.heave *= 0.6
	yacht.update_pose(model, pose, motion)
	ocean.update(waves, Vector2.ZERO, dt, model)
	for i in _lines.size():
		var a: Vector3 = yacht.global_transform * (_line_ends[i][0] as Vector3)
		var bpt: Vector3 = _line_ends[i][1]
		Yacht._pose_line(_lines[i], a, bpt)


## WASD: walk directly (relative to the view), to compare with point-and-click.
func _direct_walk(dt: float) -> void:
	if aboard or hud.is_panel_open():
		return
	var v := Vector2(Input.get_axis("steer_left", "steer_right"), Input.get_axis("trim_in", "trim_out"))
	_drive_t -= dt
	if v.length() < 0.1 or _drive_t > 0.0:
		return
	_drive_t = 0.08
	var yaw := deg_to_rad(camera.yaw)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var d := (right * v.x + fwd * -v.y).normalized()
	var p := captain.position + d * 0.45
	_pending = ""
	_ring.visible = false
	if layout.is_walkable(p.x, p.z):
		captain.walk(PackedVector3Array([Vector3(p.x, L.surface_y(p.x, p.z), p.z)]))
	else:
		captain.facing = Captain.yaw_to(d)


# --------------------------------------------------------------- input ----

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.is_panel_open():
			hud.close_panel()
		_click((event as InputEventMouseButton).position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if hud.is_panel_open():
					hud.close_panel()
				else:
					get_tree().quit()
			KEY_F3:
				hud.stats.visible = not hud.stats.visible
			KEY_F11:
				var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _active(it: Dictionary) -> bool:
	return it.where == "any" or (it.where == "aboard") == aboard


## Closest active interactable under the ray, or {}.
func pick_interactable(from: Vector3, dir: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for it in interactables:
		if not _active(it):
			continue
		for bx: AABB in it.boxes:
			var hit: Variant = bx.intersects_ray(from, dir)
			if hit != null:
				var d := from.distance_to(hit)
				if d < best_d:
					best_d = d
					best = it
	return best


## Where the ray meets a walkable surface or the water: returns the point.
static func pick_ground(from: Vector3, dir: Vector3) -> Vector3:
	if dir.y >= -0.001:
		return Vector3(INF, INF, INF)
	var t := maxf((from.y - (L.LAND_Y + 0.2)) / -dir.y, 0.0)
	var p := from + dir * t
	for i in 400:
		var sy := L.surface_y(p.x, p.z)
		if p.y <= sy:
			return Vector3(p.x, sy, p.z)
		p += dir * 0.05
	return Vector3(INF, INF, INF)


func _ray(screen: Vector2) -> Array:
	return [camera.project_ray_origin(screen), camera.project_ray_normal(screen)]


func _update_hover(screen: Vector2) -> void:
	var r := _ray(screen)
	var it := pick_interactable(r[0], r[1])
	if it != _hover:
		if not _hover.is_empty():
			(_hover.label as Label3D).text = "◆"
			(_hover.label as Label3D).modulate.a = 0.75
		_hover = it
		if not it.is_empty():
			(it.label as Label3D).text = "◆  " + it.title
			(it.label as Label3D).modulate.a = 1.0
			if it.id != "helm":
				_ring.position = it.approach + Vector3(0, 0.03, 0)
			else:
				_ring.position = berth.global_position + HELM_LOCAL + Vector3(0, 0.03, 0)
		_ring.visible = not it.is_empty()
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if not it.is_empty() else Input.CURSOR_ARROW)


func _click(screen: Vector2) -> void:
	var r := _ray(screen)
	var it := pick_interactable(r[0], r[1])
	if not it.is_empty():
		_use(it)
		return
	var p := pick_ground(r[0], r[1])
	if is_inf(p.x):
		return
	click_ground(p)


## Walk to a clicked point (snapped to the nearest walkable spot nearby).
func click_ground(p: Vector3) -> bool:
	_pending = ""
	var snap: Variant = layout.nearest_walkable(p.x, p.z, 0.9)
	if snap == null:
		_flash(p, false)
		if aboard and _on_yacht(p):
			hud.message("You're aboard. Click the quay or pontoon to go ashore, or the helm to cast off.")
		else:
			hud.message("Can't walk there.", 1.6)
		return false
	var target := Vector3(snap.x, L.surface_y(snap.x, snap.y), snap.y)
	if aboard:
		_flash(target, true)
		_disembark(target)
		return true
	return _walk_to(target, "", null, true)


func _on_yacht(p: Vector3) -> bool:
	var local := L.BERTH
	return absf(p.x - local.x) < 2.0 and absf(p.z - local.z) < 5.8


func _walk_to(target: Vector3, then: String, arg: Variant, flash: bool = false) -> bool:
	var path := layout.find_path(captain.position, target)
	if path.is_empty():
		if flash:
			_flash(target, false)
		hud.message("No way to get there from here.", 1.6)
		return false
	if flash:
		_flash(target, true)
	_pending = then
	_pending_arg = arg
	captain.walk(path)
	return true


func _flash(p: Vector3, ok: bool) -> void:
	_marker.position = p + Vector3(0, 0.04, 0)
	_marker_mat.albedo_color = Color(0.7, 0.95, 1.0, 0.9) if ok else Color(1.0, 0.35, 0.3, 0.9)
	_marker_t = 0.0


func _use(it: Dictionary) -> void:
	if it.id == "helm":
		_pending = "helm"
		captain.walk(PackedVector3Array([ABOARD_PATH[-1], HELM_LOCAL]), 0.0)
		return
	if aboard:
		# Going somewhere ashore from the boat: step off first.
		_disembark(it.approach, "use", it)
		return
	var target: Vector3 = it.approach
	if it.id == "cafe":
		var seat: Array = L.CAFE_SEATS[0]
		target = seat[0] + Vector3(0.65, 0, 0)
	_walk_to(target, "use", it)


func _on_arrived() -> void:
	var what := _pending
	_pending = ""
	match what:
		"use":
			var it: Dictionary = _pending_arg
			if it.id != "cafe":
				captain.walk(PackedVector3Array(), it.face)
			(it.action as Callable).call()
		"board":
			captain.reparent(yacht, true)
			var path := PackedVector3Array(ABOARD_PATH)
			_pending = "aboard"
			captain.walk(path, 0.0)
			aboard = true
			_refresh_ui()
		"aboard":
			hud.message("Aboard Wren. Click the helm (◆) to cast off, or the quay to go ashore.", 4.0)
		"landed":
			captain.reparent(self, true)
			captain.facing = wrapf(captain.facing, -180.0, 180.0)
			aboard = false
			_refresh_ui()
			var a: Array = _pending_arg
			var dest: Vector3 = a[0]
			if a[1] == "use":
				_use(a[2])
			elif dest.distance_to(captain.position) > 0.3:
				_walk_to(dest, "", null)
		"helm":
			_helm_panel()


# ---------------------------------------------------- boarding & landing ---

func _board() -> void:
	# Called on arrival at the shore end of the gangway.
	_pending = "board"
	_on_arrived()


func _disembark(dest: Vector3, then: String = "", it: Variant = null) -> void:
	var back := PackedVector3Array()
	var cur := captain.position
	var start := ABOARD_PATH.size() - 1
	for i in range(ABOARD_PATH.size() - 1, -1, -1):
		if (ABOARD_PATH[i] as Vector3).distance_to(cur) < 0.6:
			start = i
	for i in range(start, -1, -1):
		back.append(ABOARD_PATH[i])
	back.append(yacht.global_transform.affine_inverse() * L.GANGWAY_SHORE)
	_pending = "landed"
	_pending_arg = [dest, then, it]
	captain.walk(back)


# --------------------------------------------------------- interactions ---

func _flag_set(k: String) -> bool:
	return game != null and game.flags.get(k, false)


func _set_flag(k: String) -> void:
	if game != null:
		game.flags[k] = true


func _forecast() -> String:
	var wf := model.wind.base_from_deg
	var kn := game.wind_kn if game != null else 12.0
	return "%s %d to %d knots, backing a little overnight. Sea slight. Good sailing tomorrow." % [Hud.compass_name(wf), int(kn) - 2, int(kn) + 3]


func _harbourmaster() -> void:
	var body := "Mrs Ellery looks up from the berthing ledger. \"Welcome in, Captain. Wren's on the visitors' pontoon, berth three. Mind the gulls, they've opinions about everything.\""
	if _flag_set("dues"):
		body = "Mrs Ellery waves the receipt book. \"All square, Captain. Showers are round the back.\""
	hud.show_panel("HARBOURMASTER'S OFFICE", body, [
		["Ask for the forecast", func() -> bool:
			hud.set_panel_body("She taps the barometer. \"" + _forecast() + "\"")
			return true],
		["Settle harbour dues", func() -> bool:
			_set_flag("dues")
			_refresh_ui()
			hud.set_panel_body("Two nights, logged and paid. \"Showers are round the back, the code's on your receipt.\"")
			return true],
		["Leave", func() -> void: pass],
	])


func _chandlery() -> void:
	var body := "Rope on drums, brass lamps, oilskins, charts in long drawers. Old Mr Penhallow nods from behind the counter.\n• Chart of the coast · 18 • Spare jib sheet · 34 • Brass oil lamp · 52 • Tin of varnish · 21"
	hud.show_panel("SALTMERE CHANDLERY", body, [
		["Buy the coastal chart", func() -> bool:
			if _flag_set("chart"):
				hud.set_panel_body("\"You've got that one already, Captain. It'll not get any more accurate.\"")
			else:
				_set_flag("chart")
				hud.set_panel_body("He rolls the chart and ties it with twine. \"The shoal off the point's moved, mind. Pencilled it in for you.\"")
			_refresh_ui()
			return true],
		["Browse the shelves", func() -> bool:
			hud.set_panel_body("Shackles sorted by size. A barometer that's been 'Change' since 1974. A tin of brass polish that smells exactly like your grandfather's boat.")
			return true],
		["Leave", func() -> void: pass],
	])


func _cafe() -> void:
	var seat: Array = L.CAFE_SEATS[0]
	captain.sit(seat[0], seat[1])
	hud.show_panel("CAFÉ LANTERN", "A table by the water. The smell of coffee and cinnamon buns drifts out of the door, and the halyards tick against the masts on the pontoon.", [
		["Order a coffee", func() -> bool:
			_show_cup(true)
			hud.set_panel_body("A strong coffee in a thick white cup. From here you can see Wren lying quietly at her berth.")
			return true],
		["Watch the harbour", func() -> bool:
			camera._yaw_t = 282.0
			camera._pitch_t = 12.0
			camera._dist_t = 19.0
			hud.set_panel_body("You watch a gull try, and fail, to steal a crab from the fishing boat.")
			return true],
		["Stand up", func() -> void:
			_show_cup(false)
			captain.walk(PackedVector3Array([seat[0] + Vector3(0.65, 0, 0)])) ],
	])


func _show_cup(on: bool) -> void:
	if _cup == null:
		var g := HarbourBuilder.grid(Vector3(-0.1, 0, -0.1), Vector3(0.1, 0.15, 0.1), 0.03125)
		HarbourBuilder.box(g, Vector3(-0.0625, 0, -0.0625), Vector3(0.0625, 0.09375, 0.0625), Color(0.95, 0.94, 0.9), VoxelMesher.GLOSS)
		HarbourBuilder.box(g, Vector3(-0.03125, 0.0625, -0.03125), Vector3(0.03125, 0.09375, 0.03125), Color(0.3, 0.18, 0.1))
		HarbourBuilder.box(g, Vector3(0.0625, 0.03125, -0.015), Vector3(0.09375, 0.0625, 0.015), Color(0.95, 0.94, 0.9), VoxelMesher.GLOSS)
		var buf := MeshBuffer.new()
		VoxelMesher.append(g, buf)
		_cup = MeshInstance3D.new()
		_cup.mesh = buf.to_mesh(_voxel_mat)
		_cup.position = Vector3(-15.35, L.LAND_Y + 0.8125, -4.12)
		add_child(_cup)
	_cup.visible = on


func _notices() -> void:
	hud.show_panel("HARBOUR NOTICES", "• Lost: one grey cat, answers to Bosun (mostly doesn't).\n• Saturday: tide-table quiz at the Café Lantern.\n• Visitors: water and power on the pontoon. Please don't feed the gulls, they don't need encouraging.", [
		["Leave", func() -> void: pass]])


func _fishing() -> void:
	hud.show_panel("MORNING STAR", "A tough little crabber, red paint chipped to the undercoat. Her skipper is mending a pot on the quay and gives you a slow nod. \"Fair wind in from the north-east today. You came in well.\"", [
		["Leave", func() -> void: pass]])


func _inspect_yacht() -> void:
	hud.show_panel("WREN - 36 ft cruising sloop", "Moored port side to on berth three: bow and stern lines, springs doubled, three fenders out. Sails furled and stowed, the genoa rolled tight on its furler. She looks content.", [
		["Go aboard", func() -> void: _walk_to(L.GANGWAY_SHORE, "use", _find("gangway"))],
		["Leave", func() -> void: pass],
	])


func _find(id: String) -> Dictionary:
	for it in interactables:
		if it.id == id:
			return it
	return {}


func _helm() -> void:
	_helm_panel()


func _helm_panel() -> void:
	var lines := "Lines are singled up and the engine is ticking over."
	if not _flag_set("dues"):
		lines += " (The harbour dues are still unpaid. Mrs Ellery will understand. Probably.)"
	hud.show_panel("CAST OFF?", lines + " Back out to the little ocean?", [
		["Cast off and sail", func() -> void: cast_off_requested.emit()],
		["Stay in harbour", func() -> void: pass],
	])


func _refresh_ui() -> void:
	var where := "Aboard Wren, berth 3" if aboard else "Ashore on the quay"
	var extras := []
	if _flag_set("dues"):
		extras.append("dues paid")
	if _flag_set("chart"):
		extras.append("coastal chart")
	if not extras.is_empty():
		where += "   ·   " + ", ".join(extras)
	hud.set_status(where)
	if aboard:
		hud.set_hint("Click the quay or pontoon to go ashore  ·  ◆ helm to cast off  ·  Right-drag to turn the view, wheel to zoom")
	else:
		hud.set_hint("Click to walk  ·  Click a ◆ place to visit it  ·  Gangway to go aboard  ·  Right-drag to turn the view, wheel to zoom  ·  WASD walks directly")
	for it in interactables:
		(it.label as Label3D).visible = _active(it)
