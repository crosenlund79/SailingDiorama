class_name CaptainBuilder
extends RefCounted
## The Captain as a small voxel figure (0.05 m voxels, ~1.8 m tall): navy
## reefer jacket with brass buttons, white collar, grey beard, peaked cap,
## dark trousers, brown deck shoes. Built once into eight small meshes, each
## with its pivot at the joint it turns about (hip, knee, shoulder, neck),
## all sharing the voxel material. Figure faces -Z; origin at the feet.

const VS := 0.05
const HIP_Y := 0.92
const KNEE_DROP := 0.44
const SHOULDER_Y := 1.44     ## above the feet
const NECK_Y := 1.5
const HIP_X := 0.1
const SHOULDER_X := 0.25

const C_JACKET := Color(0.11, 0.15, 0.27)
const C_JACKET_DK := Color(0.08, 0.11, 0.2)
const C_BRASS := Color(0.86, 0.68, 0.3)
const C_WHITE := Color(0.93, 0.92, 0.88)
const C_SKIN := Color(0.86, 0.66, 0.53)
const C_BEARD := Color(0.62, 0.6, 0.57)
const C_TROUSER := Color(0.2, 0.21, 0.24)
const C_SHOE := Color(0.36, 0.22, 0.13)
const C_SOLE := Color(0.85, 0.83, 0.78)
const C_CAP_PEAK := Color(0.06, 0.06, 0.07)
const C_EYE := Color(0.1, 0.1, 0.12)

static var _cache: Dictionary = {}


## Fill the box [a, b) given in metres (part space) with colour c.
static func _box(g: VoxelGrid, a: Vector3, b: Vector3, c: Color, m: int = VoxelMesher.MATTE) -> void:
	var o := g.origin + Vector3.ONE * VS   # interior origin
	var i0 := Vector3i(((a - o) / VS).round())
	var i1 := Vector3i(((b - o) / VS).round())
	for y in range(i0.y, i1.y):
		for z in range(i0.z, i1.z):
			for x in range(i0.x, i1.x):
				g.set_v(x, y, z, m, c)


static func _grid(a: Vector3, b: Vector3) -> VoxelGrid:
	var n := Vector3i(((b - a) / VS).round())
	return VoxelGrid.new(n, VS, a)


static func _mesh(g: VoxelGrid, mat: Material) -> ArrayMesh:
	var buf := MeshBuffer.new()
	VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	return buf.to_mesh(mat)


## Meshes keyed by part: torso, head, arm_l, arm_r, thigh_l, thigh_r, shin_l, shin_r.
static func build(mat: Material) -> Dictionary:
	if _cache.has(mat):
		return _cache[mat]
	var parts := {}
	# Torso, pivot at the hips (centre). Jacket hem a little below the hip.
	var g := _grid(Vector3(-0.25, -0.12, -0.15), Vector3(0.25, 0.65, 0.15))
	_box(g, Vector3(-0.2, -0.1, -0.11), Vector3(0.2, 0.5, 0.11), C_JACKET)
	_box(g, Vector3(-0.22, 0.3, -0.12), Vector3(0.22, 0.55, 0.12), C_JACKET)      # chest / shoulders
	_box(g, Vector3(-0.2, -0.12, -0.11), Vector3(0.2, -0.05, 0.11), C_JACKET_DK)  # hem
	_box(g, Vector3(-0.07, 0.45, -0.13), Vector3(0.07, 0.56, -0.1), C_WHITE)      # collar / shirt
	_box(g, Vector3(-0.15, 0.5, -0.12), Vector3(0.15, 0.58, 0.1), C_JACKET_DK)    # lapel collar
	for yy in [0.05, 0.17, 0.29]:
		_box(g, Vector3(-0.1, yy, -0.13), Vector3(-0.05, yy + 0.05, -0.11), C_BRASS, VoxelMesher.METAL)
		_box(g, Vector3(0.05, yy, -0.13), Vector3(0.1, yy + 0.05, -0.11), C_BRASS, VoxelMesher.METAL)
	parts["torso"] = _mesh(g, mat)

	# Head, pivot at the neck.
	g = _grid(Vector3(-0.15, -0.05, -0.2), Vector3(0.15, 0.4, 0.15))
	_box(g, Vector3(-0.05, -0.05, -0.05), Vector3(0.05, 0.05, 0.05), C_SKIN)      # neck
	_box(g, Vector3(-0.1, 0.05, -0.1), Vector3(0.1, 0.3, 0.1), C_SKIN)            # head
	_box(g, Vector3(-0.1, 0.05, -0.11), Vector3(0.1, 0.15, -0.05), C_BEARD)       # beard
	_box(g, Vector3(-0.1, 0.05, -0.05), Vector3(-0.05, 0.2, 0.05), C_BEARD)       # side whiskers
	_box(g, Vector3(0.05, 0.05, -0.05), Vector3(0.1, 0.2, 0.05), C_BEARD)
	_box(g, Vector3(-0.05, 0.2, -0.11), Vector3(0.0, 0.25, -0.1), C_EYE)          # eyes
	_box(g, Vector3(0.05, 0.2, -0.11), Vector3(0.1, 0.25, -0.1), C_EYE)
	_box(g, Vector3(-0.05, 0.15, -0.12), Vector3(0.0, 0.2, -0.1), C_SKIN)        # nose
	_box(g, Vector3(-0.12, 0.25, -0.12), Vector3(0.12, 0.3, 0.12), C_JACKET_DK)   # cap band
	_box(g, Vector3(-0.12, 0.28, -0.12), Vector3(0.12, 0.3, 0.12), C_BRASS, VoxelMesher.METAL)
	_box(g, Vector3(-0.13, 0.3, -0.13), Vector3(0.13, 0.36, 0.13), C_WHITE, VoxelMesher.GLOSS)   # cap top
	_box(g, Vector3(-0.1, 0.25, -0.2), Vector3(0.1, 0.28, -0.12), C_CAP_PEAK, VoxelMesher.GLOSS) # peak
	parts["head"] = _mesh(g, mat)

	# Arms, pivot at the shoulder; sleeve, white cuff, hand.
	for side in ["l", "r"]:
		g = _grid(Vector3(-0.08, -0.7, -0.08), Vector3(0.08, 0.06, 0.08))
		_box(g, Vector3(-0.06, -0.55, -0.06), Vector3(0.06, 0.05, 0.06), C_JACKET)
		_box(g, Vector3(-0.06, -0.58, -0.06), Vector3(0.06, -0.55, 0.06), C_WHITE)
		_box(g, Vector3(-0.05, -0.7, -0.05), Vector3(0.05, -0.58, 0.05), C_SKIN)
		parts["arm_" + side] = _mesh(g, mat)
		# Thigh, pivot at the hip joint.
		g = _grid(Vector3(-0.08, -0.48, -0.1), Vector3(0.08, 0.04, 0.1))
		_box(g, Vector3(-0.07, -0.45, -0.08), Vector3(0.07, 0.03, 0.08), C_TROUSER)
		parts["thigh_" + side] = _mesh(g, mat)
		# Shin and shoe, pivot at the knee.
		g = _grid(Vector3(-0.08, -0.5, -0.2), Vector3(0.08, 0.04, 0.1))
		_box(g, Vector3(-0.06, -0.38, -0.07), Vector3(0.06, 0.03, 0.07), C_TROUSER)
		_box(g, Vector3(-0.07, -0.47, -0.18), Vector3(0.07, -0.38, 0.08), C_SHOE, VoxelMesher.GLOSS)
		_box(g, Vector3(-0.07, -0.5, -0.18), Vector3(0.07, -0.47, 0.08), C_SOLE)
		parts["shin_" + side] = _mesh(g, mat)
	_cache[mat] = parts
	return parts


static var _poly_parts := {}


## Traditional mode: the same figure, same joints and palette, modelled with
## rounded, tapered forms instead of voxels.
static func build_poly(mat: Material) -> Dictionary:
	if not _poly_parts.is_empty():
		return _poly_parts
	var parts := {}
	var k := PolyKit.new()
	# Torso (pivot at the hips): tapered jacket, collar, lapels, buttons.
	_ring_loft(k, [[-0.12, 0.17, 0.11], [0.05, 0.18, 0.11], [0.3, 0.2, 0.12], [0.45, 0.215, 0.12], [0.53, 0.19, 0.11], [0.58, 0.08, 0.07]], C_JACKET)
	k.box(Vector3(-0.07, 0.44, -0.13), Vector3(0.07, 0.56, -0.08), C_WHITE, PolyKit.MATTE, 0, 0.02)
	for yy in [0.07, 0.19, 0.31]:
		for sx in [-0.075, 0.075]:
			k.cylinder(Vector3(sx, yy, -0.115), 0.015, 0.022, 0.022, C_BRASS, PolyKit.METAL, 8, true, Basis(Vector3(1, 0, 0), -PI * 0.5))
	parts["torso"] = k.to_mesh(mat)
	# Head (pivot at the neck): neck, head, beard, eyes, nose, peaked cap.
	k = PolyKit.new()
	k.cylinder(Vector3(0, -0.05, 0), 0.12, 0.05, 0.05, C_SKIN, PolyKit.MATTE, 10)
	_ring_loft(k, [[0.05, 0.06, 0.07], [0.1, 0.095, 0.1], [0.2, 0.1, 0.105], [0.27, 0.095, 0.1], [0.3, 0.07, 0.08]], C_SKIN)
	_ring_loft(k, [[0.04, 0.05, 0.06], [0.07, 0.1, 0.1], [0.13, 0.108, 0.112], [0.17, 0.106, 0.108]], C_BEARD, Vector3(0, 0, -0.012))
	for sx in [-0.04, 0.04]:
		k.box(Vector3(sx - 0.015, 0.205, -0.104), Vector3(sx + 0.015, 0.225, -0.095), C_EYE)
	k.box(Vector3(-0.015, 0.16, -0.125), Vector3(0.015, 0.205, -0.095), C_SKIN, PolyKit.MATTE, 0, 0.01)
	k.cylinder(Vector3(0, 0.25, 0), 0.04, 0.115, 0.118, C_JACKET_DK, PolyKit.MATTE, 16)
	k.cylinder(Vector3(0, 0.28, 0), 0.015, 0.119, 0.119, C_BRASS, PolyKit.METAL, 16, false)
	k.cylinder(Vector3(0, 0.29, 0), 0.06, 0.125, 0.135, C_WHITE, PolyKit.GLOSS, 16)
	k.box(Vector3(-0.1, 0.25, -0.2), Vector3(0.1, 0.27, -0.1), C_CAP_PEAK, PolyKit.GLOSS, 0, 0.01)
	parts["head"] = k.to_mesh(mat)
	for side in ["l", "r"]:
		# Arm (pivot at the shoulder): sleeve, cuff, hand.
		k = PolyKit.new()
		k.cylinder(Vector3(0, -0.55, 0), 0.6, 0.055, 0.065, C_JACKET, PolyKit.MATTE, 10)
		k.cylinder(Vector3(0, -0.58, 0), 0.03, 0.056, 0.056, C_WHITE, PolyKit.MATTE, 10)
		_ring_loft(k, [[-0.7, 0.02, 0.025], [-0.66, 0.045, 0.035], [-0.6, 0.045, 0.035], [-0.58, 0.04, 0.03]], C_SKIN)
		parts["arm_" + side] = k.to_mesh(mat)
		# Thigh (pivot at the hip joint).
		k = PolyKit.new()
		k.cylinder(Vector3(0, -0.46, 0), 0.5, 0.06, 0.075, C_TROUSER, PolyKit.MATTE, 10)
		parts["thigh_" + side] = k.to_mesh(mat)
		# Shin and shoe (pivot at the knee).
		k = PolyKit.new()
		k.cylinder(Vector3(0, -0.4, 0), 0.43, 0.05, 0.06, C_TROUSER, PolyKit.MATTE, 10)
		k.box(Vector3(-0.06, -0.47, -0.17), Vector3(0.06, -0.38, 0.07), C_SHOE, PolyKit.GLOSS, 0, 0.03)
		k.box(Vector3(-0.062, -0.5, -0.175), Vector3(0.062, -0.47, 0.075), C_SOLE, PolyKit.MATTE, 0, 0.01)
		parts["shin_" + side] = k.to_mesh(mat)
	_poly_parts = parts
	return parts


## Closed elliptical loft along Y: rows of [y, half-width x, half-depth z].
static func _ring_loft(k: PolyKit, rows: Array, c: Color, offset: Vector3 = Vector3.ZERO) -> void:
	var n := 14
	var base := k.verts.size()
	for r in rows:
		for i in n:
			var a := TAU * i / n
			var p := Vector3(cos(a) * r[1], r[0], sin(a) * r[2]) + offset
			k._v(p, Vector3(cos(a) / r[1], 0.0, sin(a) / r[2]).normalized(), c, PolyKit.MATTE, 0, Vector2.ZERO)
	for ri in rows.size() - 1:
		for i in n:
			var a := base + ri * n + i
			var b := base + ri * n + (i + 1) % n
			var cc := base + (ri + 1) * n + (i + 1) % n
			var d := base + (ri + 1) * n + i
			k.inds.append_array([a, b, cc, a, cc, d])
	# Caps.
	var last := rows.size() - 1
	var top := Vector3(0, rows[last][0], 0) + offset
	var bot := Vector3(0, rows[0][0], 0) + offset
	for i in n:
		k.tri(top, k.verts[base + last * n + (i + 1) % n], k.verts[base + last * n + i], c)
		k.tri(bot, k.verts[base + i], k.verts[base + (i + 1) % n], c)
