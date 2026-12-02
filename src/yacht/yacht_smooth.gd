class_name YachtSmooth
extends RefCounted
## Conventionally modelled yacht parts (Hybrid and Traditional modes), built
## from the SAME hull lines as the voxel hull (YachtBuilder's analytic
## sheer, half-beam, keel line, stem and transom rake), so all three modes
## share dimensions exactly:
##  * body: lofted hull (96 stations x 22 points per side, smooth normals),
##    teak deck with the cockpit opening, toerail, transom, stem, foil keel
##    and bulb;
##  * spars: elliptical mast with spreaders, boom with vang;
##  * rudder: foil; superstructure (Traditional only): cabin, coamings,
##    cockpit, sprayhood, hatches, winches, fittings, rigging.

const NS := 96
const NJ := 22


static func _col(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 1.0)


## Hull point for station z and height y, clamped to the stem and transom.
static func _hull_pt(zs: float, y: float) -> Vector3:
	var z := clampf(zs, YachtBuilder.stem_z(y), YachtBuilder.transom_z(y))
	var t := YachtBuilder.t_of(z)
	var w := 0.0
	if y >= YachtBuilder.keel_line(t):
		w = YachtBuilder.hull_half_width(t, y)
	return Vector3(w, y, z)


static func body(k: PolyKit) -> void:
	# --- Topsides and bottom: one smooth loft per side.
	var grid: Array = []
	var dsheer: Array = []
	for i in NS + 1:
		var zs := lerpf(YachtBuilder.Z_BOW, YachtBuilder.Z_STERN, float(i) / NS)
		var ts := YachtBuilder.t_of(zs)
		var kb := YachtBuilder.keel_line(ts)
		var top := YachtBuilder.sheer(ts)
		var row: Array[Vector3] = []
		var ds: Array[float] = []
		for j in NJ + 1:
			var s := pow(float(j) / NJ, 1.5)
			var y := lerpf(kb, top, s)
			var p := _hull_pt(zs, y)
			row.append(p)
			ds.append(YachtBuilder.sheer(YachtBuilder.t_of(p.z)) - y)
		grid.append(row)
		dsheer.append(ds)
	for side in [1.0, -1.0]:
		var base := k.verts.size()
		for i in NS + 1:
			for j in NJ + 1:
				var p: Vector3 = grid[i][j]
				var pi0: Vector3 = grid[maxi(i - 1, 0)][j]
				var pi1: Vector3 = grid[mini(i + 1, NS)][j]
				var pj0: Vector3 = grid[i][maxi(j - 1, 0)]
				var pj1: Vector3 = grid[i][mini(j + 1, NJ)]
				var n := (pj1 - pj0).cross(pi1 - pi0)
				if n.length() < 1e-6 or n.x < -1e-6:
					n = Vector3(1, 0, 0)
				n = n.normalized()
				k._v(Vector3(p.x * side, p.y, p.z), Vector3(n.x * side, n.y, n.z), Color.WHITE, PolyKit.GLOSS,
					PolyKit.Pattern.PAINT_HULL, Vector2(p.z, dsheer[i][j]))
		for i in NS:
			for j in NJ:
				var a := base + i * (NJ + 1) + j
				var b := a + NJ + 1
				var c := b + 1
				var d := a + 1
				if side > 0.0:
					k.inds.append_array([a, b, c, a, c, d])
				else:
					k.inds.append_array([a, c, b, a, d, c])
	# --- Stem: close the narrow gap between the two sides at the bow.
	for j in NJ:
		var p0: Vector3 = grid[0][j]
		var p1: Vector3 = grid[0][j + 1]
		if p0.x < 0.002 and p1.x < 0.002:
			continue
		k.quad(Vector3(-p0.x, p0.y, p0.z), Vector3(p0.x, p0.y, p0.z), Vector3(p1.x, p1.y, p1.z), Vector3(-p1.x, p1.y, p1.z),
			Color.WHITE, PolyKit.GLOSS, PolyKit.Pattern.PAINT_HULL, Vector3(0, 0.2, -1).normalized())
	# --- Transom: the outline where the stations collapse onto the stern.
	var tr: Array = grid[NS]
	for j in NJ:
		var p0: Vector3 = tr[j]
		var p1: Vector3 = tr[j + 1]
		var n := Vector3(0, -0.36, 1).normalized()   # raked transom faces aft and a little down
		var q0 := Vector3(-p0.x, p0.y, p0.z)
		var q1 := Vector3(-p1.x, p1.y, p1.z)
		var pts := [q0, p0, p1, q1]
		if (Vector3(pts[1] - pts[0])).cross(pts[3] - pts[0]).dot(n) < 0.0:
			pts = [p0, q0, q1, p1]
		var ia := k._v(pts[0], n, Color.WHITE, PolyKit.GLOSS, PolyKit.Pattern.PAINT_HULL, Vector2(pts[0].z, YachtBuilder.sheer(1.0) - pts[0].y))
		var ib := k._v(pts[1], n, Color.WHITE, PolyKit.GLOSS, PolyKit.Pattern.PAINT_HULL, Vector2(pts[1].z, YachtBuilder.sheer(1.0) - pts[1].y))
		var ic := k._v(pts[2], n, Color.WHITE, PolyKit.GLOSS, PolyKit.Pattern.PAINT_HULL, Vector2(pts[2].z, YachtBuilder.sheer(1.0) - pts[2].y))
		var id := k._v(pts[3], n, Color.WHITE, PolyKit.GLOSS, PolyKit.Pattern.PAINT_HULL, Vector2(pts[3].z, YachtBuilder.sheer(1.0) - pts[3].y))
		k.inds.append_array([ia, ic, ib, ia, id, ic])
	_deck(k, grid)
	_keel(k)


static func _deck(k: PolyKit, grid: Array) -> void:
	var teak := _col(YachtBuilder.C_TEAK)
	# Deck stations: the loft's stations plus the cockpit opening's ends.
	var zs: Array[float] = []
	for i in NS + 1:
		var p: Vector3 = grid[i][NJ]
		zs.append(p.z)
	zs.append(YachtBuilder.TUB_Z0)
	zs.append(YachtBuilder.TUB_Z1)
	zs.sort()
	var z_end := YachtBuilder.transom_z(YachtBuilder.sheer(1.0))
	var rows: Array = []
	for z in zs:
		if z > z_end + 0.001:
			continue
		var t := YachtBuilder.t_of(z)
		rows.append([z, YachtBuilder.half_beam(t), YachtBuilder.sheer(t)])
	for r in range(rows.size() - 1):
		var z0: float = rows[r][0]
		var z1: float = rows[r + 1][0]
		if z1 - z0 < 0.0005:
			continue
		var hole := z0 >= YachtBuilder.TUB_Z0 - 0.0005 and z1 <= YachtBuilder.TUB_Z1 + 0.0005
		var spans := [[-1.0, 1.0, 12]] if not hole else [[-1.0, -1.0, 3], [1.0, 1.0, 3]]
		for sp in spans:
			var n_seg: int = sp[2]
			for s in n_seg:
				var f0: float = float(s) / n_seg
				var f1: float = float(s + 1) / n_seg
				var x00: float
				var x01: float
				var x10: float
				var x11: float
				var hb0: float = rows[r][1]
				var hb1: float = rows[r + 1][1]
				if not hole:
					x00 = lerpf(-hb0, hb0, f0)
					x01 = lerpf(-hb0, hb0, f1)
					x10 = lerpf(-hb1, hb1, f0)
					x11 = lerpf(-hb1, hb1, f1)
				else:
					var sg: float = sp[0]
					x00 = sg * lerpf(YachtBuilder.TUB_X, hb0, f0)
					x01 = sg * lerpf(YachtBuilder.TUB_X, hb0, f1)
					x10 = sg * lerpf(YachtBuilder.TUB_X, hb1, f0)
					x11 = sg * lerpf(YachtBuilder.TUB_X, hb1, f1)
				var a := Vector3(x00, YachtBuilder.deck_y(YachtBuilder.t_of(z0), x00), z0)
				var b := Vector3(x01, YachtBuilder.deck_y(YachtBuilder.t_of(z0), x01), z0)
				var c := Vector3(x11, YachtBuilder.deck_y(YachtBuilder.t_of(z1), x11), z1)
				var d := Vector3(x10, YachtBuilder.deck_y(YachtBuilder.t_of(z1), x10), z1)
				var pts := [a, b, c, d]
				if (Vector3(b - a)).cross(d - a).y < 0.0:
					pts = [a, d, c, b]
				var i0 := k._v(pts[0], Vector3.UP, teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, Vector2(pts[0].x, pts[0].z))
				var i1 := k._v(pts[1], Vector3.UP, teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, Vector2(pts[1].x, pts[1].z))
				var i2 := k._v(pts[2], Vector3.UP, teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, Vector2(pts[2].x, pts[2].z))
				var i3 := k._v(pts[3], Vector3.UP, teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, Vector2(pts[3].x, pts[3].z))
				k.inds.append_array([i0, i2, i1, i0, i3, i2])
	# Toerail: a varnished capping along the sheer.
	var varnish := _col(YachtBuilder.C_VARNISH)
	for side in [1.0, -1.0]:
		for r in range(rows.size() - 1):
			var z0: float = rows[r][0]
			var z1: float = rows[r + 1][0]
			if z1 - z0 < 0.0005:
				continue
			var a0 := Vector3(side * rows[r][1], rows[r][2], z0)
			var a1 := Vector3(side * rows[r + 1][1], rows[r + 1][2], z1)
			var up := Vector3(0, 0.085, 0)
			var inn := Vector3(-side * 0.06, 0, 0)
			var out := Vector3(side, 0.15, 0).normalized()
			_strip(k, a0, a1, a0 + up, a1 + up, out, varnish)
			_strip(k, a0 + up, a1 + up, a0 + up + inn, a1 + up + inn, Vector3.UP, varnish)
			_strip(k, a0 + up + inn, a1 + up + inn, a0 + inn, a1 + inn, Vector3(-side, 0, 0), varnish)


## Quad between two edges (p0-p1 and q0-q1), oriented to face n.
static func _strip(k: PolyKit, p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3, n: Vector3, c: Color, kind: float = PolyKit.GLOSS, pattern: int = 0) -> void:
	var pts := [p0, p1, q1, q0]
	if (Vector3(pts[1] - pts[0])).cross(pts[3] - pts[0]).dot(n) < 0.0:
		pts = [p0, q0, q1, p1]
	k.quad(pts[0], pts[1], pts[2], pts[3], c, kind, pattern, n)


## Loft a closed surface from rings of points (smooth normals).
static func _loft(k: PolyKit, rings: Array, c: Color, kind: float, outward_center: Callable, pattern: int = 0) -> void:
	var nr := rings.size()
	var np: int = (rings[0] as Array).size()
	var base := k.verts.size()
	for i in nr:
		for j in np:
			var p: Vector3 = rings[i][j]
			var di: Vector3 = rings[mini(i + 1, nr - 1)][j] - rings[maxi(i - 1, 0)][j]
			var dj: Vector3 = rings[i][(j + 1) % np] - rings[i][(j - 1 + np) % np]
			var n := di.cross(dj)
			var oc: Vector3 = outward_center.call(p)
			if n.dot(p - oc) < 0.0:
				n = -n
			if n.length() < 1e-6:
				n = (p - oc)
			k._v(p, n.normalized(), c, kind, pattern, Vector2(p.z, p.y))
	for i in nr - 1:
		for j in np:
			var a := base + i * np + j
			var b := base + i * np + (j + 1) % np
			var cc := base + (i + 1) * np + (j + 1) % np
			var d := base + (i + 1) * np + j
			# Orient against the stored outward normal of vertex a.
			var pa: Vector3 = k.verts[a]
			var nrm := (k.verts[b] - pa).cross(k.verts[d] - pa)
			if nrm.dot(k.norms[a]) > 0.0:
				k.inds.append_array([a, cc, b, a, d, cc])
			else:
				k.inds.append_array([a, b, cc, a, cc, d])


static func _foil_ring(y: float, le: float, chord: float, thick: float, n: int, xoff: float = 0.0) -> Array:
	var ring := []
	for s in [1.0, -1.0]:
		for i in n:
			var u := float(i) / (n - 1)
			if s < 0.0:
				u = 1.0 - u
			var xc := u * u   # cluster at the leading edge
			var ht := 5.0 * thick * (0.2969 * sqrt(xc) - 0.126 * xc - 0.3516 * xc * xc + 0.2843 * pow(xc, 3.0) - 0.1036 * pow(xc, 4.0))
			if (s < 0.0 and i == 0) or (s < 0.0 and i == n - 1):
				continue
			ring.append(Vector3(xoff + s * ht * chord, y, le + xc * chord))
	return ring


static func _keel(k: PolyKit) -> void:
	var af := _col(YachtBuilder.C_ANTIFOUL)
	var rings := []
	for i in 9:
		var f := float(i) / 8.0
		var y := lerpf(-0.35, -1.62, f)
		var le := lerpf(-0.95, -0.55, f)
		var te := lerpf(0.35, 0.3, f)
		rings.append(_foil_ring(y, le, te - le, 0.16, 12))
	_loft(k, rings, af, PolyKit.MATTE, func(p: Vector3) -> Vector3: return Vector3(0, p.y, p.z))
	# Lead bulb: a torpedo.
	var br := []
	for i in 13:
		var u := float(i) / 12.0
		var z := lerpf(-0.88, 0.95, u)
		var rr := sqrt(maxf(1.0 - pow((z - 0.0) / 0.95, 2.0), 0.0)) * (1.0 if z < 0.0 else 1.0 - 0.25 * (z / 0.95))
		var ring := []
		for j in 14:
			var a := TAU * j / 14.0
			ring.append(Vector3(cos(a) * 0.22 * rr + 0.0, -1.78 + sin(a) * 0.19 * rr, z))
		br.append(ring)
	_loft(k, br, _col(YachtBuilder.C_ANTIFOUL * 0.85), PolyKit.MATTE, func(p: Vector3) -> Vector3: return Vector3(0, -1.78, p.z))


static func rudder(k: PolyKit) -> void:
	var rings := []
	for i in 8:
		var f := float(i) / 7.0
		var y := lerpf(-1.3, 0.05, f)
		var chord := lerpf(0.4, 0.6, f)
		rings.append(_foil_ring(y, -0.1, chord, 0.15, 10))
	_loft(k, rings, _col(YachtBuilder.C_ANTIFOUL), PolyKit.MATTE, func(p: Vector3) -> Vector3: return Vector3(0, p.y, p.z))
	k.box(Vector3(-0.05, -1.32, -0.08), Vector3(0.05, -1.29, 0.38), _col(YachtBuilder.C_ANTIFOUL), PolyKit.MATTE, 0, 0.01)


## Elliptical mast with spreaders and masthead (yacht space).
static func mast(k: PolyKit) -> void:
	var spar := _col(YachtBuilder.C_SPAR)
	var base := YachtBuilder.sheer(YachtBuilder.t_of(YachtBuilder.MAST_Z)) + 0.5
	var top := YachtBuilder.MAST_TOP - 0.15
	var rings := []
	for i in 2:
		var y := base if i == 0 else top
		var ring := []
		for j in 14:
			var a := TAU * j / 14.0
			ring.append(Vector3(cos(a) * 0.08, y, YachtBuilder.MAST_Z + 0.04 + sin(a) * 0.16))
		rings.append(ring)
	_loft(k, rings, spar, PolyKit.METAL, func(p: Vector3) -> Vector3: return Vector3(0, p.y, YachtBuilder.MAST_Z + 0.04))
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.07, YachtBuilder.SPREADER_Y - 0.035, YachtBuilder.MAST_Z - 0.04), Vector3(sx * 1.03, YachtBuilder.SPREADER_Y + 0.035, YachtBuilder.MAST_Z + 0.04), spar, PolyKit.METAL, 0, 0.015)
	k.box(Vector3(-0.1, top, YachtBuilder.MAST_Z - 0.2), Vector3(0.1, top + 0.1, YachtBuilder.MAST_Z + 0.25), _col(YachtBuilder.C_DARK), PolyKit.METAL, 0, 0.02)
	k.cylinder(Vector3(0, top + 0.1, YachtBuilder.MAST_Z), 0.08, 0.035, 0.03, Color(0.9, 0.9, 0.85), PolyKit.GLASS, 8)


## Boom in its pivot space (along +Z), with vang and topping lift.
static func boom(k: PolyKit) -> void:
	var rings := []
	for i in 2:
		var z := 0.0 if i == 0 else YachtBuilder.BOOM_LEN - 0.12
		var ring := []
		for j in 12:
			var a := TAU * j / 12.0
			ring.append(Vector3(cos(a) * 0.07, -0.09 + sin(a) * 0.11, z))
		rings.append(ring)
	_loft(k, rings, _col(YachtBuilder.C_SPAR), PolyKit.METAL, func(p: Vector3) -> Vector3: return Vector3(0, -0.09, p.z))
	k.box(Vector3(-0.075, -0.2, YachtBuilder.BOOM_LEN - 0.14), Vector3(0.075, 0.02, YachtBuilder.BOOM_LEN + 0.02), _col(YachtBuilder.C_DARK), PolyKit.METAL, 0, 0.02)
	k.box(Vector3(-0.075, -0.2, -0.1), Vector3(0.075, 0.02, 0.06), _col(YachtBuilder.C_DARK), PolyKit.METAL, 0, 0.02)
	var mast_foot := Vector3(0.0, YachtBuilder.sheer(YachtBuilder.t_of(YachtBuilder.MAST_Z)) + 0.62 - YachtBuilder.GOOSENECK.y, -0.2)
	k.tube(Vector3(0, -0.2, 0.95), mast_foot, 0.02, _col(YachtBuilder.C_DARK), PolyKit.METAL, 6)
	k.tube(Vector3(0, 0.02, YachtBuilder.BOOM_LEN - 0.05), Vector3(0, YachtBuilder.MAST_TOP - 0.4 - YachtBuilder.GOOSENECK.y, -0.2), 0.006, _col(YachtBuilder.C_ROPE), PolyKit.MATTE, 3)


## Everything above the deck, modelled (Traditional mode).
static func superstructure(k: PolyKit) -> void:
	var white := _col(YachtBuilder.C_CABIN)
	var varnish := _col(YachtBuilder.C_VARNISH)
	var teak := _col(YachtBuilder.C_TEAK)
	var glass := _col(YachtBuilder.C_GLASS)
	# Cabin trunk: lofted, rounded front, cambered roof with soft edges.
	var rings := []
	var zs := []
	for i in 30:
		zs.append(lerpf(-3.04, 0.95, pow(float(i) / 29.0, 0.8)))
	for z: float in zs:
		var t := YachtBuilder.t_of(z)
		var w := maxf(YachtBuilder.cabin_half(z), 0.03)
		var base := YachtBuilder.sheer(t) - 0.03
		var front := 0.15 * clampf((-2.6 - z) / 0.45, 0.0, 1.0)
		var ring := []
		var prof := [[1.0, 0.0], [0.99, 0.42], [0.95, 0.5], [0.85, 0.55], [0.6, 0.6], [0.3, 0.615], [0.0, 0.62]]
		var pts := []
		for p in prof:
			var x: float = w * p[0]
			var y: float = base + (p[1] - (front if p[1] > 0.3 else front * p[1] / 0.3)) * (1.0 if p[1] > 0.0 else 0.0)
			pts.append(Vector3(x, y, z))
		for p in pts:
			ring.append(p)
		for i in range(pts.size() - 2, 0, -1):
			ring.append(Vector3(-pts[i].x, pts[i].y, z))
		ring.append(Vector3(-w, base, z))
		rings.append(ring)
	_loft(k, rings, white, PolyKit.GLOSS, func(p: Vector3) -> Vector3: return Vector3(0, YachtBuilder.sheer(YachtBuilder.t_of(p.z)) + 0.1, p.z))
	# Companionway end (aft face of the cabin).
	var last: Array = rings[-1]
	var cz: float = last[0].z
	var centre := Vector3(0, YachtBuilder.sheer(YachtBuilder.t_of(cz)) + 0.25, cz)
	for i in last.size() - 1:
		k.tri(centre, last[i], last[i + 1], white, PolyKit.GLOSS)
	k.tri(centre, last[-1], last[0], white, PolyKit.GLOSS)
	k.box(Vector3(-0.35, YachtBuilder.sheer(YachtBuilder.t_of(cz)) + 0.05, cz), Vector3(0.35, YachtBuilder.sheer(YachtBuilder.t_of(cz)) + 0.6, cz + 0.02), varnish, PolyKit.GLOSS, 0, 0.01)
	# Window bands.
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 1.135, YachtBuilder.sheer(0.45) + 0.2, -2.1), Vector3(sx * 1.16, YachtBuilder.sheer(0.45) + 0.4, 0.5), glass, PolyKit.GLASS, 0, 0.02)
	# Coamings with varnished caps.
	for sx in [-1.0, 1.0]:
		var y0 := YachtBuilder.sheer(0.7) - 0.03
		k.box(Vector3(sx * 1.05, y0, 0.95), Vector3(sx * 1.18, y0 + 0.2, 4.15), white, PolyKit.GLOSS, 0, 0.015)
		k.box(Vector3(sx * 1.04, y0 + 0.2, 0.93), Vector3(sx * 1.2, y0 + 0.28, 4.17), varnish, PolyKit.GLOSS, 0, 0.015)
	# Cockpit tub: floor, benches, well walls.
	var dk := YachtBuilder.deck_y(YachtBuilder.t_of(2.5), 1.1)
	k.box(Vector3(-YachtBuilder.TUB_X, dk - 0.6, YachtBuilder.TUB_Z0), Vector3(YachtBuilder.TUB_X, dk - 0.5, YachtBuilder.TUB_Z1), teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, 0.0)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.55, dk - 0.5, 1.0), Vector3(sx * 1.05, dk - 0.12, 4.15), teak, PolyKit.MATTE, PolyKit.Pattern.TEAK, 0.02)
		k.box(Vector3(sx * 1.05, dk - 0.6, YachtBuilder.TUB_Z0), Vector3(sx * YachtBuilder.TUB_X, dk + 0.01, YachtBuilder.TUB_Z1), white, PolyKit.GLOSS, 0, 0.0)
	k.box(Vector3(-1.05, dk - 0.6, YachtBuilder.TUB_Z0), Vector3(1.05, dk + 0.01, 1.0), white, PolyKit.GLOSS, 0, 0.0)
	k.box(Vector3(-1.05, dk - 0.6, 4.15), Vector3(1.05, dk + 0.01, YachtBuilder.TUB_Z1), white, PolyKit.GLOSS, 0, 0.0)
	# Sprayhood: canvas shell with windows.
	var ctop := YachtBuilder.sheer(YachtBuilder.t_of(0.6)) + 0.6
	var nxs := 14
	var nzs := 8
	var base_i := k.verts.size()
	for zi in nzs + 1:
		var z := lerpf(0.3, 0.95, float(zi) / nzs)
		var h := 0.5 * sqrt(clampf((z - 0.3) / 0.65, 0.0, 1.0))
		for xi in nxs + 1:
			var x := lerpf(-0.95, 0.95, float(xi) / nxs)
			var hx := h * sqrt(maxf(1.0 - pow(absf(x) / 0.95, 4.0), 0.0))
			var win := zi <= 3 and zi >= 1 and absf(x) < 0.7 and absf(x) > 0.08
			var p := Vector3(x, ctop + hx, z)
			var n := Vector3(x * 0.6, 1.0, -0.8 * (1.0 - float(zi) / nzs)).normalized()
			k._v(p, n, glass if win else _col(YachtBuilder.C_CANVAS), PolyKit.GLASS if win else PolyKit.MATTE, 0 if win else PolyKit.Pattern.CANVAS, Vector2(x, z))
	for zi in nzs:
		for xi in nxs:
			var a := base_i + zi * (nxs + 1) + xi
			var b := a + 1
			var c := a + nxs + 2
			var d := a + nxs + 1
			k.inds.append_array([a, b, c, a, c, d])
			k.inds.append_array([a, c, b, a, d, c])   # double-sided (open aft)
	# Hatches, handrails.
	for h in [[-3.85, 0.35], [-1.95, 0.3]]:
		var zc: float = h[0]
		var hw: float = h[1]
		var y0 := YachtBuilder.sheer(YachtBuilder.t_of(zc)) + (0.07 if zc < -3.0 else 0.6)
		k.box(Vector3(-hw, y0, zc - hw), Vector3(hw, y0 + 0.08, zc + hw), white, PolyKit.GLOSS, 0, 0.02)
		k.box(Vector3(-hw + 0.05, y0 + 0.08, zc - hw + 0.05), Vector3(hw - 0.05, y0 + 0.1, zc + hw - 0.05), glass, PolyKit.GLASS, 0, 0.01)
	for sx in [-1.0, 1.0]:
		var y0 := YachtBuilder.sheer(0.4) + 0.6
		k.box(Vector3(sx * 0.8, y0 + 0.06, -2.4), Vector3(sx * 0.86, y0 + 0.1, 0.3), varnish, PolyKit.GLOSS, 0, 0.01)
		for z in [-2.3, -1.4, -0.5, 0.2]:
			k.box(Vector3(sx * 0.81, y0, z - 0.03), Vector3(sx * 0.85, y0 + 0.07, z + 0.03), varnish, PolyKit.GLOSS)
	# Winches, helm pedestal, binnacle.
	for wz in [1.45, 2.85]:
		for sx in [-1.0, 1.0]:
			var wy := YachtBuilder.sheer(0.7) + 0.25
			k.cylinder(Vector3(sx * 1.12, wy, wz), 0.1, 0.085, 0.07, _col(YachtBuilder.C_DARK), PolyKit.METAL, 12)
			k.cylinder(Vector3(sx * 1.12, wy + 0.1, wz), 0.05, 0.07, 0.05, _col(YachtBuilder.C_STEEL), PolyKit.METAL, 12)
	var floor_y := dk - 0.5
	k.cylinder(Vector3(0, floor_y, YachtBuilder.WHEEL_POS.z - 0.05), YachtBuilder.WHEEL_POS.y - floor_y + 0.05, 0.07, 0.06, _col(YachtBuilder.C_STEEL), PolyKit.METAL, 12)
	k.cylinder(Vector3(0, YachtBuilder.WHEEL_POS.y + 0.05, YachtBuilder.WHEEL_POS.z - 0.05), 0.12, 0.1, 0.08, _col(YachtBuilder.C_DARK), PolyKit.GLASS, 12)
	# Bow roller and anchor, cleats, traveller, jib leads, furler drum.
	var bow_y := YachtBuilder.sheer(0.03) + 0.07
	k.box(Vector3(-0.09, bow_y, -5.55), Vector3(0.09, bow_y + 0.1, -5.15), _col(YachtBuilder.C_STEEL), PolyKit.METAL, 0, 0.02)
	k.box(Vector3(-0.18, bow_y - 0.2, -5.62), Vector3(0.18, bow_y - 0.05, -5.52), _col(YachtBuilder.C_LEAD), PolyKit.METAL, 0, 0.03)
	for c in [Vector2(0.75, -4.6), Vector2(-0.75, -4.6), Vector2(1.2, 4.75), Vector2(-1.2, 4.75)]:
		var cy := YachtBuilder.deck_y(YachtBuilder.t_of(c.y), c.x)
		k.box(Vector3(c.x - 0.04, cy, c.y - 0.15), Vector3(c.x + 0.04, cy + 0.06, c.y + 0.15), _col(YachtBuilder.C_STEEL), PolyKit.METAL, 0, 0.015)
	var ty := YachtBuilder.deck_y(YachtBuilder.t_of(1.05), 0.0)
	k.box(Vector3(-0.9, ty, 1.0), Vector3(0.9, ty + 0.06, 1.1), _col(YachtBuilder.C_DARK), PolyKit.METAL, 0, 0.01)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 1.4 - 0.05, YachtBuilder.sheer(0.53), 0.35), Vector3(sx * 1.4 + 0.05, YachtBuilder.sheer(0.53) + 0.1, 0.45), _col(YachtBuilder.C_DARK), PolyKit.METAL, 0, 0.02)
	k.cylinder(Vector3(0, YachtBuilder.sheer(0.02) + 0.05, -5.3), 0.12, 0.07, 0.07, _col(YachtBuilder.C_DARK), PolyKit.METAL, 12)


## A MeshBuffer's tubes/boxes (e.g. the standing rigging) as kit geometry.
static func from_buffer(k: PolyKit, b: MeshBuffer) -> void:
	var base := k.verts.size()
	k.verts.append_array(b.verts)
	k.norms.append_array(b.norms)
	k.cols.append_array(b.cols)
	for uv in b.uvs:
		k.uvs.append(Vector2(uv.x, 0.0))
		k.uv2s.append(Vector2.ZERO)
	for i in b.inds:
		k.inds.append(base + i)
