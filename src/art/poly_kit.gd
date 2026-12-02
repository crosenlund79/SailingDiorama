class_name PolyKit
extends RefCounted
## Conventional polygon modelling for the Hybrid and Traditional modes:
## bevelled boxes, cylinders, roof prisms, lofted surfaces. One surface per
## kit, drawn with poly_model.gdshader (sRGB vertex colour; UV.x = material
## kind like the voxel shader; UV.y = surface pattern; UV2 = pattern
## coordinates in metres).

enum Pattern { NONE, TILES, PLANKS, STONE, COBBLES, WEATHERBOARD, PAINT_HULL, TEAK, CANVAS }

const MATTE := 0.0
const GLOSS := 1.0
const GLASS := 2.0
const METAL := 3.0
const GLOW := 4.0

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var inds := PackedInt32Array()


func _v(p: Vector3, n: Vector3, c: Color, kind: float, pattern: int, uv2: Vector2) -> int:
	verts.append(p)
	norms.append(n)
	cols.append(Color(c.r, c.g, c.b, 1.0))
	uvs.append(Vector2(kind, float(pattern)))
	uv2s.append(uv2)
	return verts.size() - 1


## Quad a-b-c-d (counter-clockwise seen from the front, normal n).
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind: float = MATTE, pattern: int = 0, n: Vector3 = Vector3.ZERO, uv_scale: float = 1.0) -> void:
	if n == Vector3.ZERO:
		n = (b - a).cross(d - a).normalized()
	elif (b - a).cross(d - a).dot(n) < 0.0:
		# Given a facing: wind the quad to face it whatever the vertex order.
		var t := b
		b = d
		d = t
	# Pattern coordinates: metres along the quad's edges.
	var u := (b - a).normalized()
	var w := n.cross(u)
	var i0 := _v(a, n, col, kind, pattern, Vector2(0, 0))
	var i1 := _v(b, n, col, kind, pattern, Vector2((b - a).dot(u), (b - a).dot(w)) * uv_scale)
	var i2 := _v(c, n, col, kind, pattern, Vector2((c - a).dot(u), (c - a).dot(w)) * uv_scale)
	var i3 := _v(d, n, col, kind, pattern, Vector2((d - a).dot(u), (d - a).dot(w)) * uv_scale)
	inds.append_array([i0, i2, i1, i0, i3, i2])


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, kind: float = MATTE, pattern: int = 0) -> void:
	var n := (b - a).cross(c - a).normalized()
	var u := (b - a).normalized()
	var w := n.cross(u)
	var i0 := _v(a, n, col, kind, pattern, Vector2.ZERO)
	var i1 := _v(b, n, col, kind, pattern, Vector2((b - a).dot(u), (b - a).dot(w)))
	var i2 := _v(c, n, col, kind, pattern, Vector2((c - a).dot(u), (c - a).dot(w)))
	inds.append_array([i0, i2, i1])


## Axis-aligned box [a, b] with a small chamfer on every edge (bevel > 0).
func box(a: Vector3, b: Vector3, col: Color, kind: float = MATTE, pattern: int = 0, bevel: float = 0.0, basis: Basis = Basis.IDENTITY, origin: Vector3 = Vector3.ZERO) -> void:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var e := minf(bevel, (hi - lo)[(hi - lo).min_axis_index()] * 0.3)
	var xf := Transform3D(basis, origin)
	# Six faces, inset by the chamfer.
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	var c := (lo + hi) * 0.5
	var h := (hi - lo) * 0.5
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var hu := absf(h.dot(u)) - e
		var hv := absf(h.dot(v)) - e
		var fc := c + n * absf(h.dot(n))
		quad(xf * (fc - u * hu - v * hv), xf * (fc + u * hu - v * hv), xf * (fc + u * hu + v * hv), xf * (fc - u * hu + v * hv), col, kind, pattern, (basis * n))
	if e <= 0.0:
		return
	# Chamfer strips along the 12 edges and the 8 corner triangles.
	for ax in 3:
		var o1 := (ax + 1) % 3
		var o2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var p0 := c
				var p1 := c
				p0[ax] = lo[ax] + e
				p1[ax] = hi[ax] - e
				var qa0 := p0
				var qb0 := p0
				qa0[o1] = c[o1] + s1 * h[o1]
				qa0[o2] = c[o2] + s2 * (h[o2] - e)
				qb0[o1] = c[o1] + s1 * (h[o1] - e)
				qb0[o2] = c[o2] + s2 * h[o2]
				var qa1 := qa0
				var qb1 := qb0
				qa1[ax] = p1[ax]
				qb1[ax] = p1[ax]
				var nn := Vector3.ZERO
				nn[o1] = s1
				nn[o2] = s2
				var pts := [qa0, qa1, qb1, qb0]
				if (Vector3(qa1 - qa0).cross(qb0 - qa0)).dot(nn) < 0.0:
					pts = [qa0, qb0, qb1, qa1]
				quad(xf * (pts[0]), xf * (pts[1]), xf * (pts[2]), xf * (pts[3]), col, kind, pattern, (basis * nn.normalized()))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var k := c + Vector3(sx * h.x, sy * h.y, sz * h.z)
				var cn := Vector3(sx, sy, sz).normalized()
				# corner triangle between the three edge chamfers
				var qx := k - Vector3(0, sy * e, sz * e)
				var qy := k - Vector3(sx * e, 0, sz * e)
				var qz := k - Vector3(sx * e, sy * e, 0)
				var tt := [qx, qy, qz]
				if (Vector3(qy - qx).cross(qz - qx)).dot(cn) < 0.0:
					tt = [qx, qz, qy]
				tri(xf * (tt[0]), xf * (tt[1]), xf * (tt[2]), col, kind, pattern)


## Cylinder (or cone) along +Y from base centre `a`, smooth sides, capped.
func cylinder(a: Vector3, height: float, r0: float, r1: float, col: Color, kind: float = MATTE, sides: int = 12, caps: bool = true, basis: Basis = Basis.IDENTITY) -> void:
	var top := a + basis * Vector3(0, height, 0)
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	var slope := (r0 - r1) / maxf(height, 0.0001)
	for i in sides + 1:
		var ang := TAU * float(i) / sides
		var d := Vector3(cos(ang), 0, sin(ang))
		ring0.append(a + basis * (d * r0))
		ring1.append(top + basis * (d * r1))
		nrm.append((basis * Vector3(d.x, slope, d.z)).normalized())
	for i in sides:
		var i0 := _v(ring0[i], nrm[i], col, kind, 0, Vector2(float(i) / sides * TAU * r0, 0))
		var i1 := _v(ring0[i + 1], nrm[i + 1], col, kind, 0, Vector2(float(i + 1) / sides * TAU * r0, 0))
		var i2 := _v(ring1[i + 1], nrm[i + 1], col, kind, 0, Vector2(float(i + 1) / sides * TAU * r0, height))
		var i3 := _v(ring1[i], nrm[i], col, kind, 0, Vector2(float(i) / sides * TAU * r0, height))
		inds.append_array([i0, i1, i2, i0, i2, i3])
	if caps:
		var up := (basis * Vector3.UP).normalized()
		for i in sides:
			if r1 > 0.0:
				tri(top, ring1[i + 1], ring1[i], col, kind)
			if r0 > 0.0:
				tri(a, ring0[i], ring0[i + 1], col, kind)
		up = up


## UV sphere / ellipsoid (foliage, buoys, fender ends).
func sphere(c: Vector3, r: Vector3, col: Color, kind: float = MATTE, seg: int = 12, rings: int = 8) -> void:
	var base := verts.size()
	for j in rings + 1:
		var phi := PI * float(j) / rings
		for i in seg + 1:
			var th := TAU * float(i) / seg
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			_v(c + d * r, Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized(), col, kind, 0, Vector2.ZERO)
	for j in rings:
		for i in seg:
			var a := base + j * (seg + 1) + i
			var b := a + 1
			var cc := a + seg + 2
			var d2 := a + seg + 1
			inds.append_array([a, b, cc, a, cc, d2])


## Tube from a to b (rope, rail, pipe).
func tube(a: Vector3, b: Vector3, r: float, col: Color, kind: float = METAL, sides: int = 6) -> void:
	var d := b - a
	if d.length() < 0.0001:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	cylinder(a, d.length(), r, r, col, kind, sides, false, Basis(x, y, z))


## Gable roof over [x0,x1] x [z0,z1] from eaves height `y0` rising `rise`,
## ridge along X (ridge_x) or Z; overhang `ov`, slab `thick`, tile pattern.
func roof(x0: float, z0: float, x1: float, z1: float, y0: float, rise: float, ridge_x: bool, ov: float, thick: float, col: Color, ridge_col: Color) -> void:
	# Work in (u along the ridge, v across it), mapped to x/z by _rp.
	var u0: float = (x0 if ridge_x else z0) - ov
	var u1: float = (x1 if ridge_x else z1) + ov
	var v0: float = (z0 if ridge_x else x0) - ov
	var v1: float = (z1 if ridge_x else x1) + ov
	var vm := (v0 + v1) * 0.5
	var half := (v1 - v0) * 0.5
	var slope := rise / (half - ov) if half > ov else 1.0
	var eave_y := y0 - ov * slope
	var top := eave_y + half * slope
	var dn := Vector3(0, -thick, 0)
	for side: float in [-1.0, 1.0]:
		var ve: float = vm + side * half
		var e0 := _rp(ridge_x, u0, ve, eave_y)
		var e1 := _rp(ridge_x, u1, ve, eave_y)
		var r0 := _rp(ridge_x, u0, vm, top)
		var r1 := _rp(ridge_x, u1, vm, top)
		var out := (_rp(ridge_x, 0.0, ve, 0.0) - _rp(ridge_x, 0.0, vm, 0.0)).normalized()
		var n := (Vector3(0, half, 0) + out * (top - eave_y)).normalized()
		# Upper surface (tiled courses running along the ridge).
		var pts: Array[Vector3] = [e0, e1, r1, r0]
		if (pts[1] - pts[0]).cross(pts[3] - pts[0]).dot(n) < 0.0:
			pts = [e1, e0, r0, r1]
		_roof_quad(pts, n, col, eave_y, top)
		# Underside, eave fascia and the two verge edges.
		quad(pts[0] + dn, pts[3] + dn, pts[2] + dn, pts[1] + dn, col * 0.55, MATTE, 0, -n)
		var f: Array[Vector3] = [e0, e0 + dn, e1 + dn, e1]
		if (f[1] - f[0]).cross(f[3] - f[0]).dot(out) < 0.0:
			f = [e1, e1 + dn, e0 + dn, e0]
		quad(f[0], f[1], f[2], f[3], col * 0.8, MATTE, 0, out)
		for uu: float in [u0, u1]:
			var en := (_rp(ridge_x, 1.0 if uu == u1 else -1.0, 0.0, 0.0) - _rp(ridge_x, 0.0, 0.0, 0.0)).normalized()
			var g: Array[Vector3] = [_rp(ridge_x, uu, ve, eave_y), _rp(ridge_x, uu, vm, top), _rp(ridge_x, uu, vm, top) + dn, _rp(ridge_x, uu, ve, eave_y) + dn]
			if (g[1] - g[0]).cross(g[3] - g[0]).dot(en) < 0.0:
				g = [g[0], g[3], g[2], g[1]]
			quad(g[0], g[1], g[2], g[3], col * 0.75, MATTE, 0, en)
	# Ridge capping.
	var w := (_rp(ridge_x, 0.0, 1.0, 0.0) - _rp(ridge_x, 0.0, 0.0, 0.0)) * 0.09
	box(_rp(ridge_x, u0, vm, top) - w + Vector3(0, -0.02, 0), _rp(ridge_x, u1, vm, top) + w + Vector3(0, 0.07, 0), ridge_col, GLOSS, 0, 0.02)


static func _rp(ridge_x: bool, u: float, v: float, y: float) -> Vector3:
	return Vector3(u, y, v) if ridge_x else Vector3(v, y, u)


## Tiled roof plane: pattern coordinates run along the ridge (x) and down
## the slope (y, from the ridge) so tile courses stay parallel to the eaves.
func _roof_quad(pts: Array[Vector3], n: Vector3, col: Color, eave_y: float, top: float) -> void:
	var ids: Array[int] = []
	var along := (pts[1] - pts[0]).normalized()
	var slope_len := 1.0 / maxf(sqrt(1.0 - n.y * n.y), 0.0001)
	for p in pts:
		var down := (top - p.y) * slope_len
		ids.append(_v(p, n, col, GLOSS, Pattern.TILES, Vector2(p.dot(along), down)))
	inds.append_array([ids[0], ids[2], ids[1], ids[0], ids[3], ids[2]])


## Gable wall triangle under a roof (filled), on the plane x = const (ridge_x)
## or z = const, facing `n`.
func gable(base_a: Vector3, base_b: Vector3, apex: Vector3, col: Color, n: Vector3, pattern: int = 0) -> void:
	var pts := [base_a, base_b, apex]
	if (Vector3(base_b - base_a)).cross(apex - base_a).dot(n) < 0.0:
		pts = [base_b, base_a, apex]
	var i0 := _v(pts[0], n, col, MATTE, pattern, Vector2(0, 0))
	var i1 := _v(pts[1], n, col, MATTE, pattern, Vector2(pts[1].distance_to(pts[0]), 0))
	var i2 := _v(pts[2], n, col, MATTE, pattern, Vector2(pts[2].distance_to(pts[0]) * 0.5, pts[2].y - pts[0].y))
	inds.append_array([i0, i2, i1])


## Append another kit (optionally transformed).
func merge(k: PolyKit, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var base := verts.size()
	for i in k.verts.size():
		verts.append(xf * k.verts[i])
		norms.append((xf.basis * k.norms[i]).normalized())
	cols.append_array(k.cols)
	uvs.append_array(k.uvs)
	uv2s.append_array(k.uv2s)
	for i in k.inds:
		inds.append(base + i)


func is_empty() -> bool:
	return verts.is_empty()


func to_mesh(material: Material, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = inds
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh
