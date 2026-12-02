class_name HarbourPoly
extends RefCounted
## Saltmere Harbour modelled conventionally (Traditional mode), plus the
## pieces the Hybrid mode borrows (roofs, the fishing boat's hull). Same
## layout constants, footprints, heights and palette as HarbourBuilder, so
## only the modelling technique differs.

const L := preload("res://src/harbour/harbour_layout.gd")
const HB := preload("res://src/harbour/harbour_builder.gd")
const P := PolyKit.Pattern


static func _c(c: Color) -> Color:
	return Color(c.r, c.g, c.b, 1.0)


# ------------------------------------------------------------ land block ---

static func land(k: PolyKit) -> void:
	var x0 := L.X0
	var x1 := L.X1
	var z0 := L.Z0
	var zq := L.QUAY_Z
	var top := L.LAND_Y
	var bot := -L.WATER_DEPTH
	# Walking surface: cobbles, then the granite coping along the edge.
	k.quad(Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x1, top, zq - 0.75), Vector3(x0, top, zq - 0.75), _c(HB.C_COBBLE), PolyKit.MATTE, P.COBBLES, Vector3.UP)
	for i in int((x1 - x0) / 1.0):
		var xa := x0 + i * 1.0
		var shade := 0.92 + 0.1 * VoxelMesher.hash3(i, 1, 0)
		k.box(Vector3(xa + 0.01, top - 0.25, zq - 0.75), Vector3(xa + 0.99, top, zq), _c(HB.C_COPING * shade), PolyKit.MATTE, 0, 0.025)
	# Quay face: dressed granite, weed at the waterline, dark below.
	var face := [[top - 0.25, 0.15, HB.C_GRANITE, P.STONE], [0.15, -0.45, HB.C_ALGAE, 0], [-0.45, bot, HB.C_GRANITE * 0.55, P.STONE]]
	for f in face:
		k.quad(Vector3(x1, f[0], zq), Vector3(x0, f[0], zq), Vector3(x0, f[1], zq), Vector3(x1, f[1], zq), _c(f[2]), PolyKit.MATTE, f[3], Vector3(0, 0, 1))
	# Cut-away sides: bedding, soil and rock strata.
	var strata := [[top, top - 0.55, HB.C_SOIL * 0.8], [top - 0.55, -0.6, HB.C_SOIL], [-0.6, bot, HB.C_ROCK]]
	for s in strata:
		var ya: float = s[0]
		var yb: float = s[1]
		var col := _c(s[2])
		k.quad(Vector3(x0, ya, zq), Vector3(x0, ya, z0), Vector3(x0, yb, z0), Vector3(x0, yb, zq), col, PolyKit.MATTE, 0, Vector3(-1, 0, 0))
		k.quad(Vector3(x1, ya, z0), Vector3(x1, ya, zq), Vector3(x1, yb, zq), Vector3(x1, yb, z0), col, PolyKit.MATTE, 0, Vector3(1, 0, 0))
		k.quad(Vector3(x0, ya, z0), Vector3(x1, ya, z0), Vector3(x1, yb, z0), Vector3(x0, yb, z0), col, PolyKit.MATTE, 0, Vector3(0, 0, -1))


static func plinth(k: PolyKit) -> void:
	var t := 0.6
	var walnut := _c(HB.C_WALNUT)
	var y0 := -L.WATER_DEPTH - 2.0 * t
	k.box(Vector3(L.X0 - t, y0, L.Z0 - t), Vector3(L.X1 + t, y0 + t, L.Z1 + t), walnut, PolyKit.GLOSS, P.PLANKS, 0.04)
	k.box(Vector3(L.X0 - t + 0.02, y0 + t, L.Z0 - t + 0.02), Vector3(L.X1 + t - 0.02, y0 + t + 0.12, L.Z1 + t - 0.02), _c(HB.C_TRIM), PolyKit.GLOSS, 0, 0.03)
	# Raised rim around the water, seabed inside.
	var r0 := y0 + t
	k.box(Vector3(L.X0 - t, r0, L.QUAY_Z), Vector3(L.X0, r0 + 2.0 * t, L.Z1 + t), walnut, PolyKit.GLOSS, P.PLANKS, 0.04)
	k.box(Vector3(L.X1, r0, L.QUAY_Z), Vector3(L.X1 + t, r0 + 2.0 * t, L.Z1 + t), walnut, PolyKit.GLOSS, P.PLANKS, 0.04)
	k.box(Vector3(L.X0, r0, L.Z1), Vector3(L.X1, r0 + 2.0 * t, L.Z1 + t), walnut, PolyKit.GLOSS, P.PLANKS, 0.04)
	k.box(Vector3(L.X0 - t, r0, L.Z0 - t), Vector3(L.X1 + t, r0 + t, L.QUAY_Z), walnut, PolyKit.GLOSS, P.PLANKS, 0.04)
	k.quad(Vector3(L.X0, -L.WATER_DEPTH, L.Z1), Vector3(L.X1, -L.WATER_DEPTH, L.Z1), Vector3(L.X1, -L.WATER_DEPTH, L.QUAY_Z), Vector3(L.X0, -L.WATER_DEPTH, L.QUAY_Z), Color(0.36, 0.34, 0.28), PolyKit.MATTE, P.COBBLES, Vector3.UP)


# -------------------------------------------------------------- pontoon ---

static func _deck(k: PolyKit, r: Rect2, along_z: bool) -> void:
	var y := L.PONTOON_Y
	var deck := _c(HB.C_DECK)
	var dark := _c(HB.C_DECK_DK)
	# Planks as one surface with the plank pattern running across the walkway.
	var a := Vector3(r.position.x + 0.12, y, r.position.y + 0.12)
	var b := Vector3(r.end.x - 0.12, y, r.end.y - 0.12)
	if along_z:
		k.quad(Vector3(a.x, y, b.z), Vector3(a.x, y, a.z), Vector3(b.x, y, a.z), Vector3(b.x, y, b.z), deck, PolyKit.MATTE, P.PLANKS, Vector3.UP)
	else:
		k.quad(Vector3(a.x, y, a.z), Vector3(b.x, y, a.z), Vector3(b.x, y, b.z), Vector3(a.x, y, b.z), deck, PolyKit.MATTE, P.PLANKS, Vector3.UP)
	k.box(Vector3(r.position.x, y - 0.25, r.position.y), Vector3(r.end.x, y, r.position.y + 0.12), dark, PolyKit.MATTE, 0, 0.015)
	k.box(Vector3(r.position.x, y - 0.25, r.end.y - 0.12), Vector3(r.end.x, y, r.end.y), dark, PolyKit.MATTE, 0, 0.015)
	k.box(Vector3(r.position.x, y - 0.25, r.position.y), Vector3(r.position.x + 0.12, y, r.end.y), dark, PolyKit.MATTE, 0, 0.015)
	k.box(Vector3(r.end.x - 0.12, y - 0.25, r.position.y), Vector3(r.end.x, y, r.end.y), dark, PolyKit.MATTE, 0, 0.015)
	k.box(Vector3(a.x, y - 0.25, a.z), Vector3(b.x, y - 0.01, b.z), dark * 0.7, PolyKit.MATTE)
	# Floats.
	var n := int((r.size.y if not along_z else r.size.x) / 2.0)
	for i in n:
		var f := (i + 0.5) / n
		if not along_z:
			var zc := lerpf(r.position.y, r.end.y, f)
			k.box(Vector3(a.x, -0.12, zc - 0.8), Vector3(b.x, y - 0.25, zc + 0.8), _c(HB.C_FLOAT), PolyKit.MATTE, 0, 0.05)
		else:
			var xc := lerpf(r.position.x, r.end.x, f)
			k.box(Vector3(xc - 0.8, -0.12, a.z), Vector3(xc + 0.8, y - 0.25, b.z), _c(HB.C_FLOAT), PolyKit.MATTE, 0, 0.05)


static func pontoon(k: PolyKit) -> void:
	_deck(k, L.PONTOON_BOX, false)
	_deck(k, L.FINGER_BOX, true)
	var iron := _c(HB.C_IRON)
	for z in [1.6, 4.0, 6.0, 9.4, 11.6]:
		k.box(Vector3(3.5, 0.5, z - 0.12), Vector3(3.62, 0.6, z + 0.12), iron, PolyKit.METAL, 0, 0.02)
	# Bench at the end of the finger.
	k.box(Vector3(-2.5, 0.75, 12.25), Vector3(-0.75, 0.82, 12.75), _c(HB.C_DECK), PolyKit.MATTE, P.PLANKS, 0.015)
	k.box(Vector3(-2.5, 0.85, 12.62), Vector3(-0.75, 1.25, 12.72), _c(HB.C_DECK), PolyKit.MATTE, P.PLANKS, 0.015)
	for x in [-2.4, -0.9]:
		k.box(Vector3(x - 0.04, 0.5, 12.3), Vector3(x + 0.04, 0.75, 12.7), iron, PolyKit.METAL, 0, 0.01)
	# Ramp: one sloped deck between two rails.
	var a := Vector3(2.7, L.LAND_Y, L.RAMP_Z0 - 0.2)
	var b := Vector3(2.7, L.PONTOON_Y, L.RAMP_Z1)
	var d := b - a
	var basis := Basis.looking_at(-d.normalized(), Vector3.UP)
	var mid := (a + b) * 0.5
	k.box(Vector3(-0.55, -0.12, -d.length() * 0.5), Vector3(0.55, 0.0, d.length() * 0.5), _c(HB.C_DECK), PolyKit.MATTE, P.PLANKS, 0.015, basis, mid)
	for sx in [-0.62, 0.62]:
		k.box(Vector3(sx - 0.05, -0.25, -d.length() * 0.5), Vector3(sx + 0.05, 0.08, d.length() * 0.5), _c(HB.C_DECK_DK), PolyKit.MATTE, 0, 0.015, basis, mid)
		for i in 4:
			var p := a.lerp(b, (i + 0.5) / 4.0) + Vector3(sx, 0, 0)
			k.box(p + Vector3(-0.04, 0.0, -0.04), p + Vector3(0.04, 0.95, 0.04), _c(HB.C_DECK_DK), PolyKit.MATTE, 0, 0.01)
		k.tube(a + Vector3(sx, 0.95, 0), b + Vector3(sx, 0.95, 0), 0.03, _c(HB.C_DECK_DK), PolyKit.MATTE, 6)
	# Piles: round timber, white caps.
	for p in [Vector2(1.45, 2.0), Vector2(1.45, 8.0), Vector2(4.15, 3.0), Vector2(4.15, 10.4), Vector2(-3.35, 12.2)]:
		k.cylinder(Vector3(p.x, -L.WATER_DEPTH, p.y), L.WATER_DEPTH + 1.88, 0.13, 0.13, _c(HB.C_PILE), PolyKit.MATTE, 10)
		k.cylinder(Vector3(p.x, 1.88, p.y), 0.12, 0.14, 0.1, _c(HB.C_WHITE), PolyKit.GLOSS, 10)


# ------------------------------------------------------------- buildings ---

## The four corners and dimensions of a house spec.
static func house(k: PolyKit, spec: Dictionary) -> void:
	var bb: Array = L.BUILDINGS[spec.key]
	var x0: float = bb[0]
	var z0: float = bb[1]
	var x1: float = bb[2]
	var z1: float = bb[3]
	var total: float = bb[4]
	var wall_h: float = spec.wall_h
	var base := L.LAND_Y
	var wall := _c(spec.wall)
	var trim := _c(spec.trim)
	var pat: int = spec.get("pattern", 0)
	# Walls, stone plinth, quoins, eaves band.
	k.box(Vector3(x0, base, z0), Vector3(x1, base + wall_h, z1), wall, PolyKit.MATTE, pat, 0.03)
	k.box(Vector3(x0 - 0.03, base, z0 - 0.03), Vector3(x1 + 0.03, base + 0.45, z1 + 0.03), _c(HB.C_GRANITE), PolyKit.MATTE, P.STONE, 0.02)
	k.box(Vector3(x0 - 0.02, base + wall_h - 0.2, z0 - 0.02), Vector3(x1 + 0.02, base + wall_h, z1 + 0.02), trim, PolyKit.MATTE, 0, 0.015)
	for cx in [x0, x1]:
		for cz in [z0, z1]:
			var yq := base + 0.45
			while yq < base + wall_h - 0.4:
				var sx := 1.0 if cx == x0 else -1.0
				var sz := 1.0 if cz == z0 else -1.0
				k.box(Vector3(cx - sx * 0.025, yq, cz - sz * 0.025), Vector3(cx + sx * 0.38, yq + 0.375, cz + sz * 0.38), trim, PolyKit.MATTE, 0, 0.015)
				yq += 0.75
	# Gable ends, flush with the walls, under the roof.
	var ridge_x: bool = spec.ridge_x
	var ov := 0.25
	var half := ((z1 - z0) if ridge_x else (x1 - x0)) * 0.5 + ov
	var roof_h := total - wall_h
	var apex := base + wall_h + roof_h * (1.0 - ov / half) + 0.13
	if ridge_x:
		for x in [x0, x1]:
			var n := Vector3(-1 if x == x0 else 1, 0, 0)
			k.gable(Vector3(x, base + wall_h, z0), Vector3(x, base + wall_h, z1), Vector3(x, apex, (z0 + z1) * 0.5), wall, n, pat)
	else:
		for z in [z0, z1]:
			var n := Vector3(0, 0, -1 if z == z0 else 1)
			k.gable(Vector3(x0, base + wall_h, z), Vector3(x1, base + wall_h, z), Vector3((x0 + x1) * 0.5, apex, z), wall, n, pat)
	roof(k, spec)
	# Chimney.
	var chx := x0 + (x1 - x0) * 0.75
	var chz := (z0 + z1) * 0.5 - (0.6 if ridge_x else 0.0)
	k.box(Vector3(chx, base + wall_h, chz - 0.25), Vector3(chx + 0.5, base + total + 0.5, chz + 0.25), _c(HB.C_GRANITE * 0.85), PolyKit.MATTE, P.STONE, 0.02)
	k.box(Vector3(chx - 0.06, base + total + 0.5, chz - 0.3), Vector3(chx + 0.56, base + total + 0.62, chz + 0.3), _c(HB.C_GRANITE * 0.7), PolyKit.MATTE, 0, 0.02)
	# Windows: frame, glass, glazing bar, sill.
	var shutters: bool = spec.key in ["cafe", "cottage_w", "cottage_n"]
	for w in spec.windows:
		_window(k, x0, z0, x1, z1, w[0], w[1], base + float(w[2]), w[3], w[4], trim)
		_window_dressing(k, x0, z0, x1, z1, w[0], w[1], base + float(w[2]), w[3], w[4], _c(spec.door) if shutters else Color(0, 0, 0, 0))
	# Door: frame, panel, knob, step; sign board above.
	var dx: float = spec.door_x
	k.box(Vector3(dx - 0.625, base, z1 - 0.02), Vector3(dx + 0.625, base + 2.25, z1 + 0.04), trim, PolyKit.GLOSS, 0, 0.015)
	k.box(Vector3(dx - 0.5, base, z1 + 0.03), Vector3(dx + 0.5, base + 2.125, z1 + 0.06), _c(spec.door), PolyKit.GLOSS, P.PLANKS, 0.01)
	k.box(Vector3(dx + 0.27, base + 1.0, z1 + 0.06), Vector3(dx + 0.35, base + 1.08, z1 + 0.1), _c(HB.C_TRIM), PolyKit.METAL, 0, 0.01)
	k.box(Vector3(dx - 0.75, base, z1), Vector3(dx + 0.75, base + 0.125, z1 + 0.375), _c(HB.C_GRANITE), PolyKit.MATTE, P.STONE, 0.015)
	if spec.get("sign", "") != "":
		k.box(Vector3(dx - 1.25, base + 2.375, z1), Vector3(dx + 1.25, base + 2.875, z1 + 0.125), Color(0.12, 0.16, 0.24), PolyKit.GLOSS, 0, 0.02)


static func _window(k: PolyKit, x0: float, z0: float, x1: float, z1: float, side: String, u: float, y0: float, w: float, h: float, frame: Color) -> void:
	var o := 0.05      # proud of the wall
	var bt := 0.1      # frame width
	var glass := _c(HB.C_GLASS)
	var white := _c(HB.C_WHITE)
	match side:
		"s", "n":
			var zf := z1 if side == "s" else z0
			var s := 1.0 if side == "s" else -1.0
			k.box(Vector3(u - w * 0.5, y0, zf - s * 0.02), Vector3(u + w * 0.5, y0 + h, zf + s * o), frame, PolyKit.GLOSS, 0, 0.012)
			k.box(Vector3(u - w * 0.5 + bt, y0 + bt, zf + s * o), Vector3(u + w * 0.5 - bt, y0 + h - bt, zf + s * (o + 0.005)), glass, PolyKit.GLASS)
			k.box(Vector3(u - w * 0.5 + bt, y0 + h * 0.5 - 0.03, zf + s * o), Vector3(u + w * 0.5 - bt, y0 + h * 0.5 + 0.03, zf + s * (o + 0.02)), frame, PolyKit.GLOSS)
			k.box(Vector3(u - w * 0.5 - 0.08, y0 - 0.08, zf), Vector3(u + w * 0.5 + 0.08, y0, zf + s * 0.14), white, PolyKit.MATTE, 0, 0.012)
		_:
			var xf := x1 if side == "e" else x0
			var s := 1.0 if side == "e" else -1.0
			k.box(Vector3(xf - s * 0.02, y0, u - w * 0.5), Vector3(xf + s * o, y0 + h, u + w * 0.5), frame, PolyKit.GLOSS, 0, 0.012)
			k.box(Vector3(xf + s * o, y0 + bt, u - w * 0.5 + bt), Vector3(xf + s * (o + 0.005), y0 + h - bt, u + w * 0.5 - bt), glass, PolyKit.GLASS)
			k.box(Vector3(xf + s * o, y0 + h * 0.5 - 0.03, u - w * 0.5 + bt), Vector3(xf + s * (o + 0.02), y0 + h * 0.5 + 0.03, u + w * 0.5 - bt), frame, PolyKit.GLOSS)
			k.box(Vector3(xf, y0 - 0.08, u - w * 0.5 - 0.08), Vector3(xf + s * 0.14, y0, u + w * 0.5 + 0.08), white, PolyKit.MATTE, 0, 0.012)


## Stone lintel over each window and, on the cottages and the cafe, a pair
## of painted shutters: the small things that make a facade feel lived in.
static func _window_dressing(k: PolyKit, x0: float, z0: float, x1: float, z1: float, side: String, u: float, y0: float, w: float, h: float, shutter: Color) -> void:
	var stone := _c(HB.C_COPING)
	var sw := w * 0.42
	if side == "s" or side == "n":
		var zf := z1 if side == "s" else z0
		var s := 1.0 if side == "s" else -1.0
		k.box(Vector3(u - w * 0.5 - 0.12, y0 + h, zf - s * 0.02), Vector3(u + w * 0.5 + 0.12, y0 + h + 0.14, zf + s * 0.07), stone, PolyKit.MATTE, 0, 0.015)
		if shutter.a > 0.0:
			for sx: float in [-1.0, 1.0]:
				var xa := u + sx * (w * 0.5 + 0.03)
				var xb := xa + sx * sw
				k.box(Vector3(minf(xa, xb), y0, zf), Vector3(maxf(xa, xb), y0 + h, zf + s * 0.045), shutter, PolyKit.GLOSS, PolyKit.Pattern.PLANKS, 0.01)
	else:
		var xf := x1 if side == "e" else x0
		var s := 1.0 if side == "e" else -1.0
		k.box(Vector3(xf - s * 0.02, y0 + h, u - w * 0.5 - 0.12), Vector3(xf + s * 0.07, y0 + h + 0.14, u + w * 0.5 + 0.12), stone, PolyKit.MATTE, 0, 0.015)
		if shutter.a > 0.0:
			for sz: float in [-1.0, 1.0]:
				var za := u + sz * (w * 0.5 + 0.03)
				var zb := za + sz * sw
				k.box(Vector3(xf, y0, minf(za, zb)), Vector3(xf + s * 0.045, y0 + h, maxf(za, zb)), shutter, PolyKit.GLOSS, PolyKit.Pattern.PLANKS, 0.01)


## Lived-in dressing (Traditional): trees, bunting, rope coils, potted
## plants, a grass verge and hedge closing the back of the quay.
static func dressing(k: PolyKit) -> void:
	var y := L.LAND_Y
	# Grass verge and a low clipped hedge along the back edge.
	k.box(Vector3(L.X0, y - 0.05, L.Z0), Vector3(L.X1, y + 0.03, L.Z0 + 0.42), Color(0.36, 0.48, 0.25), PolyKit.MATTE)
	k.box(Vector3(L.X0 + 0.05, y, L.Z0 + 0.06), Vector3(L.X1 - 0.05, y + 0.55, L.Z0 + 0.36), Color(0.22, 0.36, 0.2), PolyKit.MATTE, 0, 0.12)
	# Trees: turned trunk, clustered foliage (two greens).
	for t in [[Vector3(-1.6, y, -11.6), 1.0], [Vector3(9.2, y, -13.2), 1.15], [Vector3(-14.8, y, -13.2), 0.9]]:
		var p: Vector3 = t[0]
		var s: float = t[1]
		k.cylinder(p, 2.3 * s, 0.16 * s, 0.1 * s, Color(0.36, 0.27, 0.19), PolyKit.MATTE, 8)
		var greens := [Color(0.3, 0.45, 0.22), Color(0.38, 0.52, 0.26), Color(0.26, 0.4, 0.2)]
		var blobs := [[Vector3(0, 3.0, 0), 1.2], [Vector3(0.6, 2.6, 0.3), 0.85], [Vector3(-0.55, 2.55, -0.25), 0.8], [Vector3(0.1, 3.7, -0.2), 0.8], [Vector3(-0.2, 2.5, 0.6), 0.75]]
		for i in blobs.size():
			var b: Array = blobs[i]
			var r: float = b[1] * s
			k.sphere(p + (b[0] as Vector3) * s, Vector3(r, r * 0.88, r), greens[i % 3], PolyKit.MATTE, 12, 8)
	# Potted bay trees by the doors.
	for pp in [Vector3(-7.2, y, -5.35), Vector3(-5.3, y, -5.35), Vector3(-11.85, y, -5.35)]:
		k.cylinder(pp, 0.36, 0.17, 0.21, Color(0.66, 0.36, 0.24), PolyKit.MATTE, 12)
		k.cylinder(pp + Vector3(0, 0.36, 0), 0.32, 0.025, 0.025, Color(0.36, 0.27, 0.19), PolyKit.MATTE, 6)
		k.sphere(pp + Vector3(0, 0.82, 0), Vector3(0.27, 0.27, 0.27), Color(0.3, 0.46, 0.22), PolyKit.MATTE, 12, 8)
	# Rope coils on the quay by three bollards.
	for c in [Vector3(-12.45, y, -3.7), Vector3(6.55, y, -3.7), Vector3(-0.45, y, -3.75)]:
		for layer in 3:
			var rr := 0.24 - layer * 0.045
			var n := 14
			for i in n:
				var a0 := TAU * i / n
				var a1 := TAU * (i + 1) / n
				k.tube(c + Vector3(cos(a0) * rr, 0.035 + layer * 0.06, sin(a0) * rr), c + Vector3(cos(a1) * rr, 0.035 + layer * 0.06, sin(a1) * rr), 0.035, Color(0.84, 0.78, 0.62), PolyKit.MATTE, 6)
	# Bunting strung along the quay between the lamp posts and the awning.
	var flag_cols := [Color(0.16, 0.27, 0.44), Color(0.93, 0.9, 0.82), Color(0.72, 0.2, 0.16), Color(0.9, 0.7, 0.32), Color(0.13, 0.42, 0.42)]
	for run in [[Vector3(-13.4, y + 2.3, -3.75), Vector3(-4.4, y + 3.05, -3.8)], [Vector3(-4.4, y + 3.05, -3.8), Vector3(4.6, y + 3.05, -3.8)]]:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		var n := int(a.distance_to(b) / 0.42)
		var prev := a
		for i in n + 1:
			var f := float(i) / n
			var p := a.lerp(b, f) + Vector3(0, -0.75 * 4.0 * f * (1.0 - f), 0)
			if i > 0:
				k.tube(prev, p, 0.008, Color(0.85, 0.82, 0.74), PolyKit.MATTE, 3)
				var m := (prev + p) * 0.5
				var col: Color = flag_cols[i % flag_cols.size()]
				k.tri(prev, p, m + Vector3(0, -0.24, 0), col, PolyKit.MATTE)
				k.tri(prev, m + Vector3(0, -0.24, 0), p, col * 0.8, PolyKit.MATTE)
			prev = p


## The polygon roof of a house spec (Hybrid and Traditional): straight
## slopes, crisp ridge, eaves overhang, tile courses in the material.
static func roof(k: PolyKit, spec: Dictionary) -> void:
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
	var y0 := L.LAND_Y + wall_h + roof_h * ov / half + 0.13
	var rise := roof_h * (half - ov) / half
	var col := _c(spec.roof)
	k.roof(x0, z0, x1, z1, y0, rise, ridge_x, ov, 0.16, col, col * 0.8)


static func awning(k: PolyKit) -> void:
	var x0 := -17.5
	var x1 := -13.25
	var y_hi := L.LAND_Y + 2.85
	var y_lo := L.LAND_Y + 2.85 - 2.0 * 0.32
	var n := int((x1 - x0) / 0.375)
	for i in n:
		var xa := x0 + i * (x1 - x0) / n
		var xb := x0 + (i + 1) * (x1 - x0) / n
		var col := Color(0.74, 0.18, 0.14) if i % 2 == 0 else Color(0.93, 0.9, 0.82)
		k.quad(Vector3(xa, y_lo, -3.6), Vector3(xb, y_lo, -3.6), Vector3(xb, y_hi, -5.6), Vector3(xa, y_hi, -5.6), col, PolyKit.MATTE, P.CANVAS)
		k.quad(Vector3(xa, y_hi, -5.6), Vector3(xb, y_hi, -5.6), Vector3(xb, y_lo, -3.6), Vector3(xa, y_lo, -3.6), col * 0.7, PolyKit.MATTE, P.CANVAS)
		k.quad(Vector3(xa, y_lo - 0.18, -3.6), Vector3(xb, y_lo - 0.18, -3.6), Vector3(xb, y_lo, -3.6), Vector3(xa, y_lo, -3.6), col, PolyKit.MATTE, 0, Vector3(0, 0, 1))
	for px in [-17.35, -13.4]:
		k.cylinder(Vector3(px, L.LAND_Y, -3.75), 2.25, 0.03, 0.03, _c(HB.C_IRON), PolyKit.METAL, 8)


# --------------------------------------------------------- round props ---

static func bollard(k: PolyKit, c: Vector3) -> void:
	var iron := _c(HB.C_IRON)
	k.cylinder(c, 0.06, 0.19, 0.19, iron, PolyKit.METAL, 14)
	k.cylinder(c + Vector3(0, 0.06, 0), 0.38, 0.13, 0.115, iron, PolyKit.METAL, 14)
	k.cylinder(c + Vector3(0, 0.44, 0), 0.06, 0.16, 0.18, iron, PolyKit.METAL, 14)
	k.cylinder(c + Vector3(0, 0.5, 0), 0.06, 0.18, 0.12, iron, PolyKit.METAL, 14)


static func lamp(k: PolyKit, c: Vector3) -> void:
	var green := Color(0.12, 0.2, 0.16)
	k.cylinder(c, 0.25, 0.13, 0.09, green, PolyKit.GLOSS, 12)
	k.cylinder(c + Vector3(0, 0.25, 0), 2.5, 0.06, 0.045, green, PolyKit.GLOSS, 10)
	k.cylinder(c + Vector3(0, 2.75, 0), 0.375, 0.13, 0.17, HB.C_LAMP, PolyKit.GLOW, 8)
	k.cylinder(c + Vector3(0, 3.125, 0), 0.16, 0.25, 0.04, green, PolyKit.GLOSS, 8)


static func barrel(k: PolyKit, c: Vector3, col: Color) -> void:
	k.cylinder(c, 0.44, 0.17, 0.19, col, PolyKit.GLOSS, 14)
	k.cylinder(c + Vector3(0, 0.44, 0), 0.44, 0.19, 0.17, col, PolyKit.GLOSS, 14)
	for hy in [0.12, 0.75]:
		k.cylinder(c + Vector3(0, hy, 0), 0.06, 0.2, 0.2, _c(HB.C_IRON), PolyKit.METAL, 14, false)


static func life_ring(k: PolyKit, c: Vector3) -> void:
	k.box(c + Vector3(-0.0625, 0, -0.0625), c + Vector3(0.0625, 1.75, 0.0625), _c(HB.C_PILE), PolyKit.MATTE, 0, 0.01)
	var n := 24
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var col := Color(0.95, 0.42, 0.12) if (i * 4 / n) % 2 == 0 else _c(HB.C_WHITE)
		k.tube(c + Vector3(cos(a0) * 0.3, 1.2 + sin(a0) * 0.3, 0.1), c + Vector3(cos(a1) * 0.3, 1.2 + sin(a1) * 0.3, 0.1), 0.065, col, PolyKit.GLOSS, 8)


static func cafe_table(k: PolyKit, tc: Vector3) -> void:
	var iron := _c(HB.C_IRON)
	k.cylinder(tc, 0.03, 0.22, 0.2, iron, PolyKit.METAL, 12)
	k.cylinder(tc, 0.75, 0.035, 0.035, iron, PolyKit.METAL, 8)
	k.cylinder(tc + Vector3(0, 0.75, 0), 0.05, 0.38, 0.38, _c(HB.C_WHITE), PolyKit.GLOSS, 20)
	var ch := tc + Vector3(0, 0, 0.58)
	var green := Color(0.17, 0.33, 0.26)
	k.box(ch + Vector3(-0.19, 0.4, -0.19), ch + Vector3(0.19, 0.46, 0.19), green, PolyKit.GLOSS, 0, 0.02)
	k.box(ch + Vector3(-0.19, 0.46, 0.13), ch + Vector3(0.19, 0.88, 0.17), green, PolyKit.GLOSS, 0, 0.02)
	for lx in [-0.16, 0.16]:
		for lz in [-0.16, 0.16]:
			k.cylinder(ch + Vector3(lx, 0, lz), 0.4, 0.018, 0.018, iron, PolyKit.METAL, 6)


## Smooth small hulls (dinghy, fishing boat): lofted from a half-breadth
## law, bow toward +along; `axis_x` lays the length along world X.
static func small_hull(k: PolyKit, centre: Vector3, length: float, beam: float, depth: float, _sheer_rise: float, axis_x: bool, col_top: Color, col_bottom: Color, upside_down: bool = false, deck_col: Color = Color(0.45, 0.39, 0.31)) -> void:
	var ns := 30
	var nj := 12
	var pts := []
	for i in ns + 1:
		var t := float(i) / ns
		var hb := beam * 0.5 * pow(maxf(1.0 - pow((t - 0.45) / 0.55, 2.0), 0.0), 0.6)
		var sheer := depth * (0.85 + 0.35 * pow(t, 3.0))
		var keel := -depth * 0.6 * sin(PI * clampf(t * 1.05, 0.0, 1.0))
		var row := []
		for j in nj + 1:
			var s := float(j) / nj
			var y := lerpf(keel, sheer, s)
			row.append(Vector3(hb * (1.0 - pow(1.0 - s, 2.0)), y, (t - 0.5) * length))
		pts.append(row)
	var to_world := func(lp: Vector3) -> Vector3:
		var q := lp
		if upside_down:
			q.y = -q.y
		return centre + (Vector3(q.z, q.y, q.x) if axis_x else q)
	for side: float in [1.0, -1.0]:
		var base := k.verts.size()
		for i in ns + 1:
			for j in nj + 1:
				var lp: Vector3 = pts[i][j]
				var di: Vector3 = pts[mini(i + 1, ns)][j] - pts[maxi(i - 1, 0)][j]
				var dj: Vector3 = pts[i][mini(j + 1, nj)] - pts[i][maxi(j - 1, 0)]
				var n := dj.cross(di)
				if n.x < 0.0:
					n = -n
				if n.length() < 1e-6:
					n = Vector3(1, 0, 0)
				n = Vector3(n.x * side, n.y, n.z).normalized()
				if upside_down:
					n.y = -n.y
				var wp: Vector3 = to_world.call(Vector3(lp.x * side, lp.y, lp.z))
				var wn := Vector3(n.z, n.y, n.x) if axis_x else n
				var col := col_top if lp.y > 0.1 * depth else col_bottom
				if lp.y > lp.y - 1.0 and j == nj:
					col = Color(0.92, 0.91, 0.87) if not upside_down else col
				k._v(wp, wn, col, PolyKit.GLOSS, 0, Vector2.ZERO)
		for i in ns:
			for j in nj:
				var a := base + i * (nj + 1) + j
				var b := a + nj + 1
				var cc := b + 1
				var d := a + 1
				var pa: Vector3 = k.verts[a]
				var nn := (k.verts[b] - pa).cross(k.verts[d] - pa)
				if nn.dot(k.norms[a]) > 0.0:
					k.inds.append_array([a, cc, b, a, d, cc])
				else:
					k.inds.append_array([a, b, cc, a, cc, d])
	if upside_down:
		return
	# Deck: planked, a little below the sheer.
	for i in ns:
		var p0: Vector3 = pts[i][nj]
		var p1: Vector3 = pts[i + 1][nj]
		var y0 := p0.y - 0.08
		var y1 := p1.y - 0.08
		var a: Vector3 = to_world.call(Vector3(-p0.x, y0, p0.z))
		var b: Vector3 = to_world.call(Vector3(p0.x, y0, p0.z))
		var c: Vector3 = to_world.call(Vector3(p1.x, y1, p1.z))
		var d: Vector3 = to_world.call(Vector3(-p1.x, y1, p1.z))
		var q := [a, b, c, d]
		if (Vector3(q[1] - q[0])).cross(q[3] - q[0]).y < 0.0:
			q = [a, d, c, b]
		k.quad(q[0], q[1], q[2], q[3], deck_col, PolyKit.MATTE, P.PLANKS, Vector3.UP)
