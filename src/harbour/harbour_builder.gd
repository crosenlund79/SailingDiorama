class_name HarbourBuilder
extends RefCounted
## Builds Saltmere Harbour in voxels, once (cached): the quay land block with
## a cut-away earth section (0.25 m voxels), granite quay wall, timber
## pontoon, ramp and finger (0.125 m), six buildings (0.125 m) and the quay
## props and a fishing boat. Everything static is merged into a few meshes
## sharing the one voxel material: land 1, structures 1, props 1, plinth 1.

const L := preload("res://src/harbour/harbour_layout.gd")
const BV := 0.125   ## building / pontoon voxel

const C_COBBLE := Color(0.55, 0.52, 0.47)
const C_COPING := Color(0.68, 0.66, 0.62)
const C_GRANITE := Color(0.55, 0.54, 0.52)
const C_ALGAE := Color(0.2, 0.26, 0.2)
const C_SOIL := Color(0.4, 0.3, 0.21)
const C_ROCK := Color(0.36, 0.34, 0.31)
const C_DECK := Color(0.6, 0.53, 0.42)
const C_DECK_DK := Color(0.45, 0.39, 0.31)
const C_FLOAT := Color(0.16, 0.17, 0.18)
const C_PILE := Color(0.28, 0.22, 0.17)
const C_WALNUT := Color(0.33, 0.21, 0.13)
const C_TRIM := Color(0.62, 0.5, 0.3)
const C_WHITE := Color(0.92, 0.91, 0.87)
const C_GLASS := Color(0.16, 0.2, 0.24)
const C_IRON := Color(0.12, 0.12, 0.13)
const C_LAMP := Color(1.0, 0.84, 0.55)

static var _cache: Dictionary = {}

## Label anchors filled in while building: name -> [position, facing deg].
var signs := {}
var faces := 0


static func box(g: VoxelGrid, a: Vector3, b: Vector3, c: Color, m: int = VoxelMesher.MATTE) -> void:
	if g is PolyGrid:
		if m == 0:
			return
		var sz := (b - a).abs()
		(g as PolyGrid).kit.box(a, b, c, float(m - 1), 0, minf(0.02, sz[sz.min_axis_index()] * 0.25))
		return
	var o := g.origin + Vector3.ONE * g.vs
	var i0 := Vector3i(((a - o) / g.vs).round())
	var i1 := Vector3i(((b - o) / g.vs).round())
	for y in range(i0.y, i1.y):
		for z in range(i0.z, i1.z):
			for x in range(i0.x, i1.x):
				g.set_v(x, y, z, m, c)


static func grid(a: Vector3, b: Vector3, vs: float) -> VoxelGrid:
	return VoxelGrid.new(Vector3i(((b - a) / vs).round()), vs, a)


static func _h(x: int, y: int, z: int) -> float:
	return VoxelMesher.hash3(x, y, z)


## The six houses: same footprints (HarbourLayout.BUILDINGS), palette,
## windows and doors in every art mode.
const HOUSES := [
	{"key": "harbourmaster", "wall": Color(0.93, 0.91, 0.86), "trim": Color(0.16, 0.27, 0.44), "roof": Color(0.33, 0.36, 0.42), "door": Color(0.14, 0.25, 0.42),
		"wall_h": 4.6, "ridge_x": true, "door_x": -6.25, "sign": "HARBOURMASTER", "jitter": 0.02, "windows": [["s", -8.2, 0.9, 0.875, 1.25], ["s", -4.3, 0.9, 0.875, 1.25],
		["s", -8.2, 2.9, 0.875, 1.125], ["s", -6.25, 2.9, 0.875, 1.125], ["s", -4.3, 2.9, 0.875, 1.125], ["e", -8.3, 0.9, 0.875, 1.25], ["e", -8.3, 2.9, 0.875, 1.125], ["w", -8.3, 2.9, 0.875, 1.125]]},
	{"key": "chandlery", "wall": Color(0.5, 0.17, 0.13), "trim": Color(0.93, 0.9, 0.82), "roof": Color(0.2, 0.2, 0.22), "door": Color(0.16, 0.3, 0.24),
		"wall_h": 3.4, "ridge_x": false, "door_x": 8.75, "sign": "CHANDLERY", "pattern": 5, "jitter": 0.03, "windows": [["s", 6.6, 0.9, 1.0, 1.25], ["s", 10.9, 0.9, 1.0, 1.25], ["w", -8.0, 1.0, 1.0, 1.125], ["e", -8.0, 1.0, 1.0, 1.125]]},
	{"key": "cafe", "wall": Color(0.9, 0.7, 0.42), "trim": Color(0.93, 0.9, 0.82), "roof": Color(0.66, 0.33, 0.22), "door": Color(0.13, 0.38, 0.38),
		"wall_h": 3.1, "ridge_x": true, "door_x": -12.6, "sign": "CAFÉ LANTERN", "jitter": 0.025, "windows": [["s", -16.2, 0.8, 1.25, 1.375], ["s", -14.4, 0.8, 1.25, 1.375], ["w", -7.9, 0.9, 1.0, 1.125]]},
	{"key": "boatshed", "wall": Color(0.5, 0.57, 0.6), "trim": Color(0.93, 0.9, 0.82), "roof": Color(0.28, 0.3, 0.33), "door": Color(0.38, 0.3, 0.22),
		"wall_h": 3.6, "ridge_x": false, "door_x": 17.25, "pattern": 5, "jitter": 0.03, "windows": [["w", -12.0, 1.0, 1.0, 1.125], ["s", 15.3, 1.0, 0.875, 1.0]]},
	{"key": "cottage_w", "wall": Color(0.66, 0.78, 0.72), "trim": Color(0.93, 0.9, 0.82), "roof": Color(0.6, 0.3, 0.21), "door": Color(0.55, 0.2, 0.18),
		"wall_h": 2.9, "ridge_x": false, "door_x": -19.25, "jitter": 0.03, "windows": [["e", -13.8, 0.8, 1.0, 1.125]]},
	{"key": "cottage_n", "wall": Color(0.93, 0.87, 0.74), "trim": Color(0.93, 0.9, 0.82), "roof": Color(0.33, 0.36, 0.42), "door": Color(0.2, 0.32, 0.46),
		"wall_h": 2.8, "ridge_x": true, "door_x": 1.0, "jitter": 0.03, "windows": [["s", -0.8, 0.8, 0.875, 1.125], ["s", 2.8, 0.8, 0.875, 1.125]]},
]

enum Roof { VOXEL_STEPS, VOXEL_TILES, POLY }

var mode := 0
var poly: PolyKit = null      ## Traditional: props are routed here instead of voxels

static var _modes := {}


## Saltmere in one art mode, built on first use and cached:
## {meshes: Array[ArrayMesh], signs, faces, build_ms}.
##  VOXEL:       M002 voxels with roofs re-built as tile slabs laid on the
##               roof pitch (a rotated voxel grid: no staircase).
##  HYBRID:      voxel walls, land, pontoon and props; polygon roofs; smooth
##               fishing-boat hull.
##  TRADITIONAL: everything modelled as polygons.
static func build_mode(m: int) -> Dictionary:
	if _modes.has(m):
		return _modes[m]
	var t0 := Time.get_ticks_usec()
	var vmat := WorldLook.voxel_material()
	var pmat := WorldLook.poly_material()
	var b := HarbourBuilder.new()
	b.mode = m
	var meshes: Array[ArrayMesh] = []
	var pk := PolyKit.new()
	if m == ArtStyle.Mode.TRADITIONAL:
		b.poly = pk
		HarbourPoly.land(pk)
		HarbourPoly.plinth(pk)
		HarbourPoly.pontoon(pk)
		for spec in HOUSES:
			HarbourPoly.house(pk, spec)
		HarbourPoly.awning(pk)
		HarbourPoly.dressing(pk)
		pk.cylinder(Vector3(-5.5, L.LAND_Y, -12.0), 8.5, 0.06, 0.04, C_WHITE, PolyKit.GLOSS, 10)
		b._gangway_poly(pk)
		b._props(null)
		b._fishing_boat(null)
	else:
		meshes.append(b._land(vmat))
		meshes.append(b._plinth(vmat))
		var sbuf := MeshBuffer.new()
		b._pontoons(sbuf)
		b._buildings(sbuf, Roof.VOXEL_TILES if m == ArtStyle.Mode.VOXEL else Roof.POLY, pk)
		meshes.append(sbuf.to_mesh(vmat))
		var pbuf := MeshBuffer.new()
		b._props(pbuf)
		b._fishing_boat(pbuf, pk if m == ArtStyle.Mode.HYBRID else null)
		meshes.append(pbuf.to_mesh(vmat))
	if not pk.is_empty():
		meshes.append(pk.to_mesh(pmat))
	var out := {"meshes": meshes, "signs": _signs(), "faces": b.faces,
		"build_ms": (Time.get_ticks_usec() - t0) / 1000.0}
	ArtStyle.add_build_ms("harbour_" + str(m), out.build_ms)
	_modes[m] = out
	return out


## Sign label anchors (identical in every mode): key -> [position, text].
static func _signs() -> Dictionary:
	var out := {}
	for spec in HOUSES:
		if spec.get("sign", "") != "":
			var bb: Array = L.BUILDINGS[spec.key]
			out[spec.key] = [Vector3(spec.door_x, L.LAND_Y + 2.125 + 0.5, bb[3] + BV + 0.01), spec.sign]
	out["notices"] = [Vector3(0.6, L.LAND_Y + 1.94, -3.9), "NOTICES"]
	return out


## {land, structures, props, plinth, signs}: the M002 baseline (voxel steps).
static func build(mat: Material) -> Dictionary:
	if _cache.has(mat):
		return _cache[mat]
	var b := HarbourBuilder.new()
	var out := {}
	var t0 := Time.get_ticks_usec()
	out["land"] = b._land(mat)
	out["plinth"] = b._plinth(mat)
	var sbuf := MeshBuffer.new()
	b._pontoons(sbuf)
	b._buildings(sbuf)
	out["structures"] = sbuf.to_mesh(mat)
	var pbuf := MeshBuffer.new()
	b._props(pbuf)
	b._fishing_boat(pbuf)
	out["props"] = pbuf.to_mesh(mat)
	out["signs"] = b.signs
	out["faces"] = b.faces
	out["build_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	_cache[mat] = out
	return out


# ---------------------------------------------------------------- land ----

func _land(mat: Material) -> ArrayMesh:
	var vs := 0.25
	var top := L.LAND_Y
	var bottom := -L.WATER_DEPTH
	var g := grid(Vector3(L.X0, bottom, L.Z0), Vector3(L.X1, top, L.QUAY_Z), vs)
	var s := g.size()
	for zi in s.z:
		var z := L.Z0 + (zi + 0.5) * vs
		var quay_face := zi == s.z - 1
		for yi in s.y:
			var y := bottom + (yi + 0.5) * vs
			for xi in s.x:
				var x := L.X0 + (xi + 0.5) * vs
				var r := _h(xi, yi, zi)
				var c: Color
				var m := VoxelMesher.MATTE
				if yi == s.y - 1:
					# Walking surface: cobbles, granite coping along the quay edge.
					if z > L.QUAY_Z - 0.75:
						c = C_COPING * (0.92 + 0.1 * _h(int(floor(x / 1.0)), 1, 0))
					else:
						c = C_COBBLE * (0.82 + 0.26 * r)
				elif quay_face:
					# Granite blocks, staggered courses; weed at the waterline.
					var course := int(floor((y - bottom) / 0.5))
					var block := int(floor((x + (0.5 if course % 2 == 1 else 0.0)) / 1.0))
					c = C_GRANITE * (0.82 + 0.2 * _h(block, course, 3))
					if fmod(x + (0.5 if course % 2 == 1 else 0.0) + 100.0, 1.0) < 0.25:
						c *= 0.85
					if y < 0.15 and y > -0.45:
						c = C_ALGAE * (0.8 + 0.3 * r)
					elif y < -0.45:
						c = C_GRANITE * 0.55
				elif y > top - 0.55:
					c = C_SOIL * 0.8 * (0.85 + 0.25 * r)       # bedding under the cobbles
				elif y > -0.6:
					c = C_SOIL * (0.85 + 0.25 * r)
					if r > 0.9:
						c = C_ROCK
				else:
					c = C_ROCK * (0.8 + 0.3 * r)
				c.a = 1.0
				g.set_v(xi, yi, zi, m, c)
	var buf := MeshBuffer.new()
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	return buf.to_mesh(mat)


func _plinth(mat: Material) -> ArrayMesh:
	var vs := 0.6
	var nx := int((L.X1 - L.X0) / vs) + 2
	var nz := int((L.Z1 - L.Z0) / vs) + 2
	var g := VoxelGrid.new(Vector3i(nx, 3, nz), vs, Vector3(L.X0 - vs, -L.WATER_DEPTH - 2.0 * vs, L.Z0 - vs))
	for z in nz:
		for x in nx:
			var rim := x == 0 or z == 0 or x == nx - 1 or z == nz - 1
			var r := _h(x, 7, z)
			g.set_v(x, 0, z, VoxelMesher.GLOSS, C_WALNUT * (0.9 + 0.12 * _h(x / 3, 1, z)))
			g.set_v(x, 1, z, VoxelMesher.GLOSS, C_TRIM if rim else C_WALNUT)
			var wz := L.Z0 - vs + (z + 0.5) * vs
			if rim:
				g.set_v(x, 2, z, VoxelMesher.GLOSS, C_WALNUT * (0.92 + 0.1 * r))
			elif wz > L.QUAY_Z:
				g.set_v(x, 1, z, VoxelMesher.MATTE, Color(0.42, 0.4, 0.33) * (0.75 + 0.3 * r))
				if _h(x / 2, 3, z / 2) > 0.9:
					g.set_v(x, 2, z, VoxelMesher.MATTE, Color(0.2, 0.22, 0.2))
	var buf := MeshBuffer.new()
	VoxelMesher.append(g, buf, Vector3.ZERO, 0.04)
	return buf.to_mesh(mat)


# ------------------------------------------------------------ pontoons ----

func _deck(g: VoxelGrid, r: Rect2, y_top: float, along_z: bool) -> void:
	var s := g.size()
	var o := g.origin + Vector3.ONE * g.vs
	for zi in s.z:
		var z := o.z + (zi + 0.5) * g.vs
		for xi in s.x:
			var x := o.x + (xi + 0.5) * g.vs
			if x < r.position.x or x > r.end.x or z < r.position.y or z > r.end.y:
				continue
			var plank := zi if along_z else xi
			var u := xi if along_z else zi
			var edge := x < r.position.x + 0.13 or x > r.end.x - 0.13 or z < r.position.y + 0.13 or z > r.end.y - 0.13
			var c := C_DECK * (0.86 + 0.16 * _h(0, plank / 2, 9))
			if plank % 2 == 0 and u % 7 == 3:
				c *= 0.85
			var yi := int(round((y_top - o.y) / g.vs)) - 1
			g.set_v(xi, yi, zi, VoxelMesher.MATTE, C_DECK_DK if edge else c)
			if edge:
				g.set_v(xi, yi - 1, zi, VoxelMesher.MATTE, C_DECK_DK)
			# Floats under the deck, half submerged.
			if not edge and (zi % 16) < 13:
				for k in range(2, 5):
					g.set_v(xi, yi - k, zi, VoxelMesher.MATTE, C_FLOAT)


func _pontoons(buf: MeshBuffer) -> void:
	# Main pontoon + finger.
	var g := grid(Vector3(-3.25, -0.25, 0.5), Vector3(4.0, 0.75, 13.25), BV)
	_deck(g, L.PONTOON_BOX, L.PONTOON_Y, false)
	_deck(g, L.FINGER_BOX, L.PONTOON_Y, true)
	# Cleats along the yacht side, bench at the end of the finger.
	for z in [1.6, 4.0, 6.0, 9.4, 11.6]:
		box(g, Vector3(3.5, 0.5, z - 0.12), Vector3(3.625, 0.625, z + 0.12), C_IRON, VoxelMesher.METAL)
	box(g, Vector3(-2.5, 0.5, 12.6), Vector3(-0.75, 0.625, 12.75), C_IRON)
	box(g, Vector3(-2.5, 0.75, 12.25), Vector3(-0.75, 0.875, 12.75), C_DECK)
	box(g, Vector3(-2.5, 0.875, 12.6), Vector3(-0.75, 1.25, 12.75), C_DECK)
	box(g, Vector3(-2.4, 0.5, 12.3), Vector3(-2.275, 0.75, 12.4), C_IRON)
	box(g, Vector3(-1.0, 0.5, 12.3), Vector3(-0.875, 0.75, 12.4), C_IRON)
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	# Ramp from the quay down to the pontoon: stepped boards between rails.
	var rg := grid(Vector3(1.875, 0.25, -3.25), Vector3(3.5, 1.625, 0.75), BV)
	var s := rg.size()
	var o := rg.origin + Vector3.ONE * BV
	for zi in s.z:
		var z := o.z + (zi + 0.5) * BV
		var hy := L.surface_y(2.7, z)
		for xi in s.x:
			var x := o.x + (xi + 0.5) * BV
			var rail := x < 2.125 or x > 3.25
			var top := hy + (0.95 if rail else 0.0)
			for yi in s.y:
				var y := o.y + (yi + 0.5) * BV
				if y < top and y > hy - 0.3:
					var c := C_DECK_DK if rail else C_DECK * (0.88 + 0.12 * _h(zi, 0, 2))
					if not rail and zi % 4 == 0:
						c = C_DECK_DK
					if rail and y < top - 0.13:
						if (zi % 8) != 0:
							continue  # open railing between posts
						c = C_DECK_DK
					rg.set_v(xi, yi, zi, VoxelMesher.MATTE, c)
	faces += VoxelMesher.append(rg, buf, Vector3.ZERO, 0.03)
	# Piles holding the pontoon, and the gangway plank to the yacht.
	for p in [Vector2(1.45, 2.0), Vector2(1.45, 8.0), Vector2(4.15, 3.0), Vector2(4.15, 10.4), Vector2(-3.35, 12.2)]:
		var pg := grid(Vector3(p.x - 0.125, -L.WATER_DEPTH, p.y - 0.125), Vector3(p.x + 0.125, 2.0, p.y + 0.125), BV)
		box(pg, Vector3(p.x - 0.125, -L.WATER_DEPTH, p.y - 0.125), Vector3(p.x + 0.125, 1.875, p.y + 0.125), C_PILE)
		box(pg, Vector3(p.x - 0.125, 1.875, p.y - 0.125), Vector3(p.x + 0.125, 2.0, p.y + 0.125), C_WHITE)
		faces += VoxelMesher.append(pg, buf, Vector3.ZERO, 0.04)
	var a := L.GANGWAY_SHORE + Vector3(0.1, 0.0, 0.0)
	var b := L.BERTH + L.GANGWAY_BOAT_LOCAL - Vector3(0.0, 0.0, 0.0)
	var mid := (a + b) * 0.5
	var d := b - a
	var basis := Basis.looking_at(Vector3(d.x, d.y, d.z).normalized(), Vector3.UP)
	buf.add_box(mid + Vector3(0, -0.02, 0), Vector3(0.3, 0.03, d.length() * 0.5 + 0.1), C_DECK, 0.0, basis)
	for sx in [-0.3, 0.3]:
		var off := basis * Vector3(sx, 0, 0)
		buf.add_tube(a + off, a + off + Vector3(0, 0.75, 0), 0.02, C_IRON)
		buf.add_tube(b + off, b + off + Vector3(0, 0.6, 0), 0.02, C_IRON)
		buf.add_tube(a + off + Vector3(0, 0.75, 0), b + off + Vector3(0, 0.6, 0), 0.012, Color(0.86, 0.84, 0.78), 0.0, 4)


func _gangway_poly(k: PolyKit) -> void:
	var a := L.GANGWAY_SHORE + Vector3(0.1, 0.0, 0.0)
	var b := L.BERTH + L.GANGWAY_BOAT_LOCAL
	var d := b - a
	var basis := Basis.looking_at(d.normalized(), Vector3.UP)
	k.box(Vector3(-0.3, -0.05, -d.length() * 0.5 - 0.1), Vector3(0.3, 0.01, d.length() * 0.5 + 0.1), C_DECK, PolyKit.MATTE, PolyKit.Pattern.PLANKS, 0.01, basis, (a + b) * 0.5)
	for sx in [-0.3, 0.3]:
		var off := basis * Vector3(sx, 0, 0)
		k.tube(a + off, a + off + Vector3(0, 0.75, 0), 0.02, C_IRON)
		k.tube(b + off, b + off + Vector3(0, 0.6, 0), 0.02, C_IRON)
		k.tube(a + off + Vector3(0, 0.75, 0), b + off + Vector3(0, 0.6, 0), 0.012, Color(0.86, 0.84, 0.78), PolyKit.MATTE, 5)


# ----------------------------------------------------------- buildings ----

## A house: walls with stone plinth and quoins, pitched roof (ridge along x
## or z), windows with frames and sills, an inset door and a sign board.
func _house(buf: MeshBuffer, key: String, wall_c: Color, trim_c: Color, roof_c: Color, door_c: Color,
		wall_h: float, ridge_x: bool, door_x: float, windows: Array, sign_text: String = "", roof_mode: int = Roof.VOXEL_STEPS) -> VoxelGrid:
	var bb: Array = L.BUILDINGS[key]
	var x0: float = bb[0]
	var z0: float = bb[1]
	var x1: float = bb[2]
	var z1: float = bb[3]
	var total: float = bb[4]
	var roof_h := total - wall_h
	var ov := 0.25
	var base := L.LAND_Y
	var g := grid(Vector3(x0 - ov - BV, base, z0 - ov - BV), Vector3(x1 + ov + BV, base + total + 0.75, z1 + ov + 0.5), BV)
	var s := g.size()
	var o := g.origin + Vector3.ONE * BV
	var half := ((z1 - z0) if ridge_x else (x1 - x0)) * 0.5 + ov
	var mid := ((z0 + z1) if ridge_x else (x0 + x1)) * 0.5
	for zi in s.z:
		var z := o.z + (zi + 0.5) * BV
		for xi in s.x:
			var x := o.x + (xi + 0.5) * BV
			var inside := x > x0 and x < x1 and z > z0 and z < z1
			var in_roof := x > x0 - ov and x < x1 + ov and z > z0 - ov and z < z1 + ov
			var across := absf((z if ridge_x else x) - mid)
			var rh := roof_h * (1.0 - across / half)
			var face_s := z > z1 - BV
			for yi in s.y:
				var y := (yi + 0.5) * BV
				var c := Color()
				var m := 0
				if inside and y < wall_h:
					m = VoxelMesher.MATTE
					c = wall_c * (0.95 + 0.06 * _h(xi, yi, zi))
					var corner := (x < x0 + 0.38 or x > x1 - 0.38) and (z < z0 + 0.38 or z > z1 - 0.38)
					if y < 0.45:
						c = C_GRANITE * (0.8 + 0.2 * _h(xi / 3, yi / 2, zi / 3))
					elif corner and int(y / 0.375) % 2 == 0:
						c = trim_c
					if y > wall_h - 0.2:
						c = trim_c        # eaves band
				elif roof_mode != Roof.VOXEL_STEPS:
					# Roof built separately: fill the gable ends up to the
					# roof plane (rounding up, so the slab covers the steps).
					if inside and y >= wall_h - BV and (y - BV * 0.5) - wall_h < rh:
						m = VoxelMesher.MATTE
						c = wall_c * (0.95 + 0.05 * _h(xi, yi, zi))
				elif in_roof and y >= wall_h - BV and y - wall_h < rh:
					var depth_in := rh - (y - wall_h)
					var gable_inside := inside and depth_in > 0.26
					if depth_in <= 0.26 or not inside:
						if depth_in <= 0.26 or (not inside and depth_in <= 0.3):
							m = VoxelMesher.GLOSS
							var row := int(across / 0.25)
							c = roof_c * (0.88 + 0.1 * float(row % 2) + 0.06 * _h(xi, yi, zi))
					if gable_inside and m == 0:
						m = VoxelMesher.MATTE
						c = wall_c * (0.95 + 0.05 * _h(xi, yi, zi))
				if m != 0:
					c.a = 1.0
					g.set_v(xi, yi, zi, m, c)
	# Chimney.
	var chx := x0 + (x1 - x0) * 0.75
	var chz := (z0 + z1) * 0.5 - (0.6 if ridge_x else 0.0)
	box(g, Vector3(chx, base + wall_h, chz - 0.25), Vector3(chx + 0.5, base + total + 0.5, chz + 0.25), C_GRANITE * 0.85)
	box(g, Vector3(chx - 0.06, base + total + 0.5, chz - 0.3), Vector3(chx + 0.56, base + total + 0.62, chz + 0.3), C_GRANITE * 0.7)
	# Windows: [side ("s","n","e","w"), u centre, y bottom, width, height].
	for w in windows:
		_window(g, x0, z0, x1, z1, w[0], w[1], base + float(w[2]), w[3], w[4], trim_c)
	# Door on the south face: inset one voxel, framed.
	var dw := 1.0
	var dh := 2.125
	box(g, Vector3(door_x - dw * 0.5 - BV, base, z1 - BV), Vector3(door_x + dw * 0.5 + BV, base + dh + BV, z1), trim_c)
	box(g, Vector3(door_x - dw * 0.5, base, z1 - BV), Vector3(door_x + dw * 0.5, base + dh, z1), Color(0, 0, 0, 0), 0)
	box(g, Vector3(door_x - dw * 0.5, base, z1 - 2 * BV), Vector3(door_x + dw * 0.5, base + dh, z1 - BV), door_c, VoxelMesher.GLOSS)
	box(g, Vector3(door_x + 0.25, base + 1.0, z1 - BV), Vector3(door_x + 0.375, base + 1.125, z1), C_TRIM, VoxelMesher.METAL)
	box(g, Vector3(door_x - dw * 0.5 - 0.25, base, z1), Vector3(door_x + dw * 0.5 + 0.25, base + 0.125, z1 + 0.375), C_GRANITE)  # step
	if sign_text != "":
		box(g, Vector3(door_x - 1.25, base + dh + 0.25, z1), Vector3(door_x + 1.25, base + dh + 0.75, z1 + BV), Color(0.12, 0.16, 0.24), VoxelMesher.GLOSS)
		signs[key] = [Vector3(door_x, base + dh + 0.5, z1 + BV + 0.01), sign_text]
	return g


func _window(g: VoxelGrid, x0: float, z0: float, x1: float, z1: float, side: String, u: float, y0: float, w: float, h: float, frame: Color) -> void:
	var a: Vector3
	var b: Vector3
	var sill_a: Vector3
	var sill_b: Vector3
	match side:
		"s":
			a = Vector3(u - w * 0.5, y0, z1 - BV)
			b = Vector3(u + w * 0.5, y0 + h, z1)
			sill_a = Vector3(u - w * 0.5 - BV, y0 - BV, z1)
			sill_b = Vector3(u + w * 0.5 + BV, y0, z1 + BV)
		"n":
			a = Vector3(u - w * 0.5, y0, z0)
			b = Vector3(u + w * 0.5, y0 + h, z0 + BV)
			sill_a = Vector3(u - w * 0.5 - BV, y0 - BV, z0 - BV)
			sill_b = Vector3(u + w * 0.5 + BV, y0, z0)
		"e":
			a = Vector3(x1 - BV, y0, u - w * 0.5)
			b = Vector3(x1, y0 + h, u + w * 0.5)
			sill_a = Vector3(x1, y0 - BV, u - w * 0.5 - BV)
			sill_b = Vector3(x1 + BV, y0, u + w * 0.5 + BV)
		_:
			a = Vector3(x0, y0, u - w * 0.5)
			b = Vector3(x0 + BV, y0 + h, u + w * 0.5)
			sill_a = Vector3(x0 - BV, y0 - BV, u - w * 0.5 - BV)
			sill_b = Vector3(x0, y0, u + w * 0.5 + BV)
	box(g, a, b, frame, VoxelMesher.GLOSS)
	var inset := Vector3(BV, BV, BV)
	var flat := (b - a)
	# Glass inside the frame (one voxel border), split by a mullion.
	var ga := a + Vector3(BV if flat.x > BV * 1.5 else 0.0, BV, BV if flat.z > BV * 1.5 else 0.0)
	var gb := b - Vector3(BV if flat.x > BV * 1.5 else 0.0, BV, BV if flat.z > BV * 1.5 else 0.0)
	box(g, ga, gb, C_GLASS, VoxelMesher.GLASS)
	var my := snappedf((ga.y + gb.y) * 0.5, BV)
	box(g, Vector3(ga.x, my, ga.z), Vector3(gb.x, my + BV, gb.z), frame, VoxelMesher.GLOSS)
	box(g, sill_a, sill_b, C_WHITE)
	inset = inset


func _buildings(buf: MeshBuffer, roof_mode: int = Roof.VOXEL_STEPS, pk: PolyKit = null) -> void:
	for spec in HOUSES:
		var g := _house(buf, spec.key, spec.wall, spec.trim, spec.roof, spec.door, spec.wall_h, spec.ridge_x, spec.door_x, spec.windows, spec.get("sign", ""), roof_mode)
		faces += VoxelMesher.append(g, buf, Vector3.ZERO, spec.jitter)
		if roof_mode == Roof.VOXEL_TILES:
			_tile_roof(buf, spec)
		elif roof_mode == Roof.POLY and pk != null:
			HarbourPoly.roof(pk, spec)
	# Cafe awning: striped canvas over the terrace.
	var aw := grid(Vector3(-17.5, L.LAND_Y + 2.0, -5.6), Vector3(-13.25, L.LAND_Y + 3.0, -3.6), BV)
	var s := aw.size()
	for zi in s.z:
		var hz := 2.85 - (zi + 0.5) * BV * 0.32
		var yi := int((hz - 2.0) / BV)
		for xi in s.x:
			var stripe := (xi / 3) % 2 == 0
			aw.set_v(xi, yi, zi, VoxelMesher.MATTE, Color(0.74, 0.18, 0.14) if stripe else Color(0.93, 0.9, 0.82))
	faces += VoxelMesher.append(aw, buf, Vector3.ZERO, 0.02)
	for px in [-17.35, -13.4]:
		buf.add_tube(Vector3(px, L.LAND_Y, -3.75), Vector3(px, L.LAND_Y + 2.25, -3.75), 0.03, C_IRON)
	# Flagpole by the harbourmaster.
	buf.add_tube(Vector3(-5.5, L.LAND_Y, -12.0), Vector3(-5.5, L.LAND_Y + 8.5, -12.0), 0.05, C_WHITE, 1.0, 6)


## Refined voxel roof: each slope is a slab of tile voxels in a grid rotated
## onto the roof pitch, so the roof is a straight plane of tiles (courses
## and per-tile shading remain) instead of a staircase.
func _tile_roof(buf: MeshBuffer, spec: Dictionary) -> void:
	var bb: Array = L.BUILDINGS[spec.key]
	var x0: float = bb[0]
	var z0: float = bb[1]
	var x1: float = bb[2]
	var z1: float = bb[3]
	var total: float = bb[4]
	var wall_h: float = spec.wall_h
	var ridge_x: bool = spec.ridge_x
	var ov := 0.25
	var half := ((z1 - z0) if ridge_x else (x1 - x0)) * 0.5 + ov
	var roof_h := total - wall_h
	var top := L.LAND_Y + wall_h + roof_h + 0.13
	var slope_len := sqrt(half * half + roof_h * roof_h)
	var u_len := ((x1 - x0) if ridge_x else (z1 - z0)) + 2.0 * ov
	var along := Vector3(1, 0, 0) if ridge_x else Vector3(0, 0, 1)
	var u0 := (x0 if ridge_x else z0) - ov
	var mid := ((z0 + z1) if ridge_x else (x0 + x1)) * 0.5
	var nu := int(round(u_len / BV))
	var nv := int(ceil(slope_len / BV))
	var col: Color = spec.roof
	for side in [-1.0, 1.0]:
		var out := Vector3(0, 0, side) if ridge_x else Vector3(side, 0, 0)
		var down := (out * half + Vector3(0, -roof_h, 0)).normalized()
		var nrm := (Vector3(0, half, 0) + out * roof_h).normalized()
		var g := VoxelGrid.new(Vector3i(nu, 2, nv), BV, Vector3.ZERO)
		for vi in nv:
			for ui in nu:
				var c := col * (0.86 + 0.1 * float((vi / 2) % 2) + 0.06 * VoxelMesher.hash3(ui / 2, vi, 3))
				c.a = 1.0
				g.set_v(ui, 0, vi, VoxelMesher.MATTE, col * 0.7)
				g.set_v(ui, 1, vi, VoxelMesher.GLOSS, c)
		var tmp := MeshBuffer.new()
		faces += VoxelMesher.append(g, tmp, Vector3.ZERO, 0.03)
		# Grid axes -> world: x along the ridge, y out of the slope, z down it.
		var origin := Vector3(u0, top, mid) if ridge_x else Vector3(mid, top, u0)
		origin += -nrm * 0.25 + Vector3(0, 0.0, 0.0)
		var basis := Basis(along, nrm, down)
		var base := buf.verts.size()
		for i in tmp.verts.size():
			buf.verts.append(origin + basis * tmp.verts[i])
			buf.norms.append((basis * tmp.norms[i]).normalized())
		buf.cols.append_array(tmp.cols)
		buf.uvs.append_array(tmp.uvs)
		buf.uv2s.append_array(tmp.uv2s)
		for i in tmp.inds:
			buf.inds.append(base + i)
	# Ridge capping row.
	var cap_a := (Vector3(u0, top - 0.05, mid - BV) if ridge_x else Vector3(mid - BV, top - 0.05, u0))
	var cap_b := (Vector3(u0 + u_len, top + BV, mid + BV) if ridge_x else Vector3(mid + BV, top + BV, u0 + u_len))
	var cg := grid(cap_a, cap_b + (Vector3(0, 0.05, 0)), BV)
	box(cg, cap_a, cap_b + Vector3(0, 0.05, 0), col * 0.8, VoxelMesher.GLOSS)
	faces += VoxelMesher.append(cg, buf, Vector3.ZERO, 0.02)


# --------------------------------------------------------------- props ----

func _small(buf: MeshBuffer, a: Vector3, b: Vector3, vs: float, fill: Callable) -> void:
	if poly != null:
		fill.call(PolyGrid.new(poly))
		return
	var g := grid(a, b, vs)
	fill.call(g)
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.04)


func _props(buf: MeshBuffer) -> void:
	var v := 0.0625
	var y := L.LAND_Y
	if poly != null:
		# Traditional: round things are turned, not boxed.
		for p in L.PROPS.slice(0, 7):
			HarbourPoly.bollard(poly, Vector3(p[0], y, p[1]))
		for p in [L.PROPS[7], L.PROPS[8]]:
			HarbourPoly.lamp(poly, Vector3(p[0], y, p[1]))
		HarbourPoly.barrel(poly, Vector3(13.2 - 0.31, y, -4.1 - 0.11), Color(0.18, 0.32, 0.55))
		HarbourPoly.barrel(poly, Vector3(13.2 + 0.29, y, -4.1 - 0.16), Color(0.55, 0.28, 0.14))
		HarbourPoly.barrel(poly, Vector3(13.2 - 0.01, y, -4.1 + 0.39), Color(0.55, 0.28, 0.14))
		HarbourPoly.life_ring(poly, Vector3(-9.5, y, -4.6))
		for t in [Vector3(-15.4, y, -4.3), Vector3(-12.9, y, -4.3)]:
			HarbourPoly.cafe_table(poly, t)
		var dgp := Vector3(15.5, y, -5.0)
		for tx in [-0.9, 0.9]:
			poly.box(dgp + Vector3(tx - 0.06, 0, -0.5), dgp + Vector3(tx + 0.06, 0.5, -0.38), C_PILE, PolyKit.MATTE, 0, 0.01)
			poly.box(dgp + Vector3(tx - 0.06, 0, 0.38), dgp + Vector3(tx + 0.06, 0.5, 0.5), C_PILE, PolyKit.MATTE, 0, 0.01)
		HarbourPoly.small_hull(poly, dgp + Vector3(0, 0.8, 0), 2.75, 1.2, 0.33, 0.1, true, Color(0.2, 0.36, 0.5), C_WHITE, true)
	for p in (L.PROPS.slice(0, 7) if poly == null else []):   # bollards
		var c := Vector3(p[0], y, p[1])
		_small(buf, c - Vector3(0.25, 0, 0.25), c + Vector3(0.25, 0.6, 0.25), v, func(g: VoxelGrid) -> void:
			box(g, c + Vector3(-0.125, 0, -0.125), c + Vector3(0.125, 0.4375, 0.125), C_IRON, VoxelMesher.METAL)
			box(g, c + Vector3(-0.1875, 0.4375, -0.1875), c + Vector3(0.1875, 0.5625, 0.1875), C_IRON, VoxelMesher.METAL)
			box(g, c + Vector3(-0.1875, 0, -0.1875), c + Vector3(0.1875, 0.0625, 0.1875), C_IRON, VoxelMesher.METAL))
	for p in ([L.PROPS[7], L.PROPS[8]] if poly == null else []):  # lamp posts with a warm lantern
		var c := Vector3(p[0], y, p[1])
		_small(buf, c - Vector3(0.25, 0, 0.25), c + Vector3(0.25, 3.5, 0.25), v, func(g: VoxelGrid) -> void:
			box(g, c + Vector3(-0.125, 0, -0.125), c + Vector3(0.125, 0.25, 0.125), Color(0.12, 0.2, 0.16), VoxelMesher.GLOSS)
			box(g, c + Vector3(-0.0625, 0.25, -0.0625), c + Vector3(0.0625, 2.75, 0.0625), Color(0.12, 0.2, 0.16), VoxelMesher.GLOSS)
			box(g, c + Vector3(-0.1875, 2.75, -0.1875), c + Vector3(0.1875, 3.125, 0.1875), C_LAMP, VoxelMesher.GLOW)
			box(g, c + Vector3(-0.25, 3.125, -0.25), c + Vector3(0.25, 3.25, 0.25), Color(0.12, 0.2, 0.16), VoxelMesher.GLOSS)
			box(g, c + Vector3(-0.0625, 3.25, -0.0625), c + Vector3(0.0625, 3.375, 0.0625), Color(0.12, 0.2, 0.16), VoxelMesher.GLOSS))
	# Crates and barrels by the chandlery.
	var cr := Vector3(11.0, y, -4.4)
	_small(buf, cr - Vector3(0.8, 0, 0.8), cr + Vector3(0.8, 1.4, 0.8), v, func(g: VoxelGrid) -> void:
		for k in [[Vector3(-0.7, 0, -0.6), 0.6], [Vector3(0.0, 0, -0.6), 0.6], [Vector3(-0.4, 0.625, -0.5), 0.55], [Vector3(-0.6, 0, 0.1), 0.55]]:
			var o: Vector3 = cr + k[0]
			var sz: float = k[1]
			box(g, o, o + Vector3(sz, sz, sz), Color(0.62, 0.48, 0.3) * (0.9 + 0.15 * _h(int(o.x * 10), 0, int(o.z * 10))))
			box(g, o + Vector3(-0.01, sz * 0.4, -0.01), o + Vector3(sz + 0.01, sz * 0.5, sz + 0.01), Color(0.42, 0.3, 0.18)))
	var br := Vector3(13.2, y, -4.1)
	if poly == null: _small(buf, br - Vector3(0.7, 0, 0.6), br + Vector3(0.7, 1.0, 0.6), v, func(g: VoxelGrid) -> void:
		for k in [Vector3(-0.5, 0, -0.3), Vector3(0.1, 0, -0.35), Vector3(-0.2, 0, 0.2)]:
			var o: Vector3 = br + k
			var col := Color(0.18, 0.32, 0.55) if k.x < 0.0 else Color(0.55, 0.28, 0.14)
			box(g, o, o + Vector3(0.375, 0.875, 0.375), col, VoxelMesher.GLOSS)
			box(g, o + Vector3(-0.0625, 0.125, -0.0625), o + Vector3(0.4375, 0.1875, 0.4375), C_IRON)
			box(g, o + Vector3(-0.0625, 0.6875, -0.0625), o + Vector3(0.4375, 0.75, 0.4375), C_IRON))
	# Notice board by the ramp.
	var nb := Vector3(0.6, y, -4.1)
	_small(buf, nb - Vector3(0.75, 0, 0.25), nb + Vector3(0.75, 2.25, 0.25), v, func(g: VoxelGrid) -> void:
		box(g, nb + Vector3(-0.6875, 0, -0.0625), nb + Vector3(-0.5625, 2.0, 0.0625), C_PILE)
		box(g, nb + Vector3(0.5625, 0, -0.0625), nb + Vector3(0.6875, 2.0, 0.0625), C_PILE)
		box(g, nb + Vector3(-0.6875, 1.0, -0.0625), nb + Vector3(0.6875, 1.875, 0.0625), C_PILE)
		box(g, nb + Vector3(-0.75, 1.875, -0.1875), nb + Vector3(0.75, 2.0, 0.1875), C_PILE * 0.8)
		for k in [[-0.45, 1.25, 0.3, 0.45], [-0.05, 1.45, 0.35, 0.3], [0.2, 1.1, 0.3, 0.35]]:
			box(g, nb + Vector3(k[0], k[1], 0.0625), nb + Vector3(k[0] + k[2], k[1] + k[3], 0.125), Color(0.93, 0.9, 0.8)))
	signs["notices"] = [nb + Vector3(0, 1.94, 0.2), "NOTICES"]
	# Lobster pots and orange buoys.
	var lp := Vector3(-0.8, y, -5.6)
	_small(buf, lp - Vector3(0.8, 0, 0.8), lp + Vector3(0.8, 1.2, 0.8), v, func(g: VoxelGrid) -> void:
		for k in [Vector3(-0.6, 0, -0.5), Vector3(0.05, 0, -0.45), Vector3(-0.3, 0.5, -0.4)]:
			var o: Vector3 = lp + k
			box(g, o, o + Vector3(0.5, 0.4375, 0.5), Color(0.24, 0.3, 0.28))
			box(g, o + Vector3(0.0625, 0.0625, -0.01), o + Vector3(0.4375, 0.375, 0.51), Color(0.32, 0.36, 0.3) * 0.7)
		box(g, lp + Vector3(0.25, 0, 0.2), lp + Vector3(0.5, 0.25, 0.45), Color(0.95, 0.45, 0.12), VoxelMesher.GLOSS)
		box(g, lp + Vector3(-0.6, 0, 0.25), lp + Vector3(-0.35, 0.25, 0.5), Color(0.95, 0.45, 0.12), VoxelMesher.GLOSS))
	# Dinghy upside down on trestles by the boat shed.
	var dg := Vector3(15.5, y, -5.0)
	if poly == null: _small(buf, dg - Vector3(1.6, 0, 0.8), dg + Vector3(1.6, 1.2, 0.8), v, func(g: VoxelGrid) -> void:
		for tx in [-0.9, 0.9]:
			box(g, dg + Vector3(tx - 0.0625, 0, -0.5), dg + Vector3(tx + 0.0625, 0.5, -0.375), C_PILE)
			box(g, dg + Vector3(tx - 0.0625, 0, 0.375), dg + Vector3(tx + 0.0625, 0.5, 0.5), C_PILE)
		for xi in range(-22, 22):
			var t := absf(xi + 0.5) / 22.0
			var hw := 0.6 * sqrt(maxf(1.0 - pow(t, 3.0), 0.0))
			var hh := 0.25 * sqrt(maxf(1.0 - t * t, 0.0))
			var x := dg.x + xi * 0.0625
			box(g, Vector3(x, dg.y + 0.5, dg.z - hw), Vector3(x + 0.0625, dg.y + 0.5 + 0.0625 + hh, dg.z + hw), Color(0.2, 0.36, 0.5), VoxelMesher.GLOSS)
			box(g, Vector3(x, dg.y + 0.5, dg.z - hw - 0.0625), Vector3(x + 0.0625, dg.y + 0.5625, dg.z + hw + 0.0625), C_WHITE))
	# Life ring on a post.
	var lr := Vector3(-9.5, y, -4.6)
	if poly == null: _small(buf, lr - Vector3(0.5, 0, 0.25), lr + Vector3(0.5, 1.8, 0.25), v, func(g: VoxelGrid) -> void:
		box(g, lr + Vector3(-0.0625, 0, -0.0625), lr + Vector3(0.0625, 1.75, 0.0625), C_PILE)
		for i in 16:
			var a := TAU * i / 16.0
			var p := lr + Vector3(cos(a) * 0.3, 1.2 + sin(a) * 0.3, 0.07)
			box(g, p - Vector3(0.06, 0.06, 0.0), p + Vector3(0.07, 0.07, 0.07), Color(0.95, 0.42, 0.12) if (i / 2) % 2 == 0 else C_WHITE, VoxelMesher.GLOSS))
	# Cafe tables and chairs, flower boxes.
	for t in ([Vector3(-15.4, y, -4.3), Vector3(-12.9, y, -4.3)] if poly == null else []):
		var tc: Vector3 = t
		_small(buf, tc - Vector3(0.5, 0, 0.5), tc + Vector3(0.5, 0.875, 1.25), v, func(g: VoxelGrid) -> void:
			box(g, tc + Vector3(-0.0625, 0, -0.0625), tc + Vector3(0.0625, 0.75, 0.0625), C_IRON)
			box(g, tc + Vector3(-0.375, 0.75, -0.375), tc + Vector3(0.375, 0.8125, 0.375), C_WHITE, VoxelMesher.GLOSS)
			# Chair on the south side (the Captain sits facing north to the table).
			var ch := tc + Vector3(0, 0, 0.58)
			box(g, ch + Vector3(-0.1875, 0.4, -0.1875), ch + Vector3(0.1875, 0.4625, 0.1875), Color(0.17, 0.33, 0.26), VoxelMesher.GLOSS)
			box(g, ch + Vector3(-0.1875, 0.4625, 0.125), ch + Vector3(0.1875, 0.875, 0.1875), Color(0.17, 0.33, 0.26), VoxelMesher.GLOSS)
			for lx in [-0.1875, 0.125]:
				for lz in [-0.1875, 0.125]:
					box(g, ch + Vector3(lx, 0, lz), ch + Vector3(lx + 0.0625, 0.4, lz + 0.0625), C_IRON))
	for fb in [Vector3(-16.2, y + 0.65, -5.5), Vector3(-14.4, y + 0.65, -5.5), Vector3(-8.2, y + 0.75, -5.5), Vector3(-4.3, y + 0.75, -5.5)]:
		var f: Vector3 = fb
		_small(buf, f - Vector3(0.6, 0.1, 0.1), f + Vector3(0.6, 0.4, 0.4), v, func(g: VoxelGrid) -> void:
			box(g, f + Vector3(-0.5, 0, 0), f + Vector3(0.5, 0.1875, 0.25), Color(0.45, 0.3, 0.2))
			for i in 8:
				var px := f.x - 0.4375 + i * 0.125
				var col := Color(0.85, 0.2, 0.25) if i % 3 == 0 else (Color(0.95, 0.85, 0.3) if i % 3 == 1 else Color(0.25, 0.5, 0.22))
				box(g, Vector3(px, f.y + 0.1875, f.z + 0.0625), Vector3(px + 0.0625, f.y + 0.3125, f.z + 0.1875), col))
	# Gulls resting on a bollard and a pile.
	for gp in [Vector3(-13.0, y + 0.5625, -3.55), Vector3(4.15, 2.0, 10.4), Vector3(17.0, y + 0.5625, -3.55)]:
		var q: Vector3 = gp
		_small(buf, q - Vector3(0.25, 0, 0.25), q + Vector3(0.25, 0.4, 0.25), 0.03125, func(g: VoxelGrid) -> void:
			box(g, q + Vector3(-0.0625, 0.0625, -0.15625), q + Vector3(0.0625, 0.1875, 0.125), C_WHITE)
			box(g, q + Vector3(-0.07, 0.125, -0.0625), q + Vector3(0.07, 0.1875, 0.15625), Color(0.55, 0.58, 0.6))
			box(g, q + Vector3(-0.03125, 0.1875, -0.15625), q + Vector3(0.03125, 0.28125, -0.0625), C_WHITE)
			box(g, q + Vector3(-0.015, 0.21875, -0.21875), q + Vector3(0.015, 0.25, -0.15625), Color(0.95, 0.75, 0.2))
			box(g, q + Vector3(-0.03125, 0, -0.03125), q + Vector3(0.03125, 0.0625, 0.0), Color(0.9, 0.6, 0.3)))


func _fishing_boat(buf: MeshBuffer, pk: PolyKit = null) -> void:
	# A small red-and-black fishing boat moored along the quay (bow east).
	# Voxel: voxel hull; Hybrid: smooth hull (pk), voxel wheelhouse;
	# Traditional: smooth hull and modelled wheelhouse.
	var c := L.FISHING_BOAT
	var smooth := poly if poly != null else pk
	if smooth != null:
		HarbourPoly.small_hull(smooth, c, 7.2, 2.5, 1.0, 0.0, true, Color(0.62, 0.14, 0.12), Color(0.12, 0.12, 0.13))
	var g: VoxelGrid = PolyGrid.new(poly) if poly != null else grid(c + Vector3(-3.8, -0.75, -1.5), c + Vector3(3.8, 3.6, 1.5), 0.1)
	var s := g.size()
	var o := g.origin + Vector3.ONE * 0.1
	for xi in (s.x if smooth == null else 0):
		var x := o.x + (xi + 0.5) * 0.1 - c.x
		var t := (x + 3.6) / 7.2
		if t < 0.0 or t > 1.0:
			continue
		var hb := 1.25 * pow(maxf(1.0 - pow((t - 0.45) / 0.55, 2.0), 0.0), 0.6) if t > 0.0 else 0.0
		hb = maxf(hb, 0.0) if t < 0.95 else hb
		var sheer := 0.85 + 0.35 * pow(t, 3.0)
		var keel := -0.6 * sin(PI * clampf(t * 1.05, 0.0, 1.0))
		for yi in s.y:
			var y := o.y + (yi + 0.5) * 0.1 - c.y
			if y < keel or y > sheer:
				continue
			var sfrac := clampf((y - keel) / (sheer - keel), 0.0, 1.0)
			var hw := hb * (1.0 - pow(1.0 - sfrac, 2.0))
			for zi in s.z:
				var z := o.z + (zi + 0.5) * 0.1 - c.z
				if absf(z) > hw:
					continue
				var col := Color(0.62, 0.14, 0.12) if y > 0.1 else Color(0.12, 0.12, 0.13)
				if y > sheer - 0.15:
					col = C_WHITE
				if y > sheer - 0.1 and absf(z) < hw - 0.15:
					col = C_DECK_DK
				g.set_v(xi, yi, zi, VoxelMesher.GLOSS, col)
	# Wheelhouse, mast, net drum.
	box(g, c + Vector3(-0.4, 0.95, -0.7), c + Vector3(1.2, 2.4, 0.7), C_WHITE, VoxelMesher.GLOSS)
	box(g, c + Vector3(1.1, 1.7, -0.6), c + Vector3(1.2, 2.2, 0.6), C_GLASS, VoxelMesher.GLASS)
	box(g, c + Vector3(-0.5, 2.4, -0.8), c + Vector3(1.3, 2.5, 0.8), Color(0.2, 0.3, 0.45), VoxelMesher.GLOSS)
	box(g, c + Vector3(1.8, 0.9, -0.05), c + Vector3(1.9, 3.5, 0.05), C_WHITE, VoxelMesher.GLOSS)
	box(g, c + Vector3(-2.4, 0.9, -0.5), c + Vector3(-1.5, 1.6, 0.5), Color(0.3, 0.42, 0.3))
	box(g, c + Vector3(-2.6, 1.6, -0.2), c + Vector3(-1.3, 1.7, 0.2), Color(0.95, 0.45, 0.12))
	if poly != null:
		poly.tube(c + Vector3(3.2, 1.0, -0.6), Vector3(-1.0, L.LAND_Y + 0.4, -3.55), 0.02, Color(0.85, 0.82, 0.72), PolyKit.MATTE, 5)
		poly.tube(c + Vector3(-3.4, 0.9, -0.5), Vector3(-13.0, L.LAND_Y + 0.4, -3.55), 0.02, Color(0.85, 0.82, 0.72), PolyKit.MATTE, 5)
		return
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	# Mooring lines to the bollards.
	buf.add_tube(c + Vector3(3.2, 1.0, -0.6), Vector3(-1.0, L.LAND_Y + 0.4, -3.55), 0.02, Color(0.85, 0.82, 0.72), 0.0, 4)
	buf.add_tube(c + Vector3(-3.4, 0.9, -0.5), Vector3(-13.0, L.LAND_Y + 0.4, -3.55), 0.02, Color(0.85, 0.82, 0.72), 0.0, 4)
