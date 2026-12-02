class_name YachtBuilder
extends RefCounted
## Builds the 11 m cruising sloop from code: a voxel hull (0.1 m voxels) with
## deck, cabin, sprayhood, cockpit, keel and fittings, voxel spars (0.08 m),
## and thin low-poly tubes for standing rigging and lifelines. Everything
## fixed to the hull is merged into ONE mesh / ONE draw call; moving parts
## (boom, rudder, wheel) get their own small meshes. Built once at startup.
##
## Yacht space: metres, origin on the centreline at the waterline, bow -Z,
## starboard +X, up +Y.

const VS := 0.1
const SPAR_VS := 0.08
const Z_BOW := -5.55
const Z_STERN := 5.35
const LEN := Z_STERN - Z_BOW
const MAX_HB := 1.82

const MAST_Z := -1.25
const MAST_TOP := 15.6
const GOOSENECK := Vector3(0.0, 2.6, MAST_Z + 0.2)
const BOOM_LEN := 4.75
const RUDDER_Z := 4.3
const WHEEL_POS := Vector3(0.0, 1.38, 3.55)
const SPREADER_Y := 8.9

# Palette (sRGB).
const C_TOPSIDE := Color(0.9, 0.89, 0.84)
const C_BOOT := Color(0.09, 0.15, 0.27)
const C_ANTIFOUL := Color(0.4, 0.14, 0.11)
const C_TEAK := Color(0.6, 0.43, 0.27)
const C_VARNISH := Color(0.52, 0.31, 0.16)
const C_CABIN := Color(0.88, 0.87, 0.83)
const C_NONSKID := Color(0.8, 0.79, 0.75)
const C_GLASS := Color(0.07, 0.09, 0.11)
const C_CANVAS := Color(0.24, 0.31, 0.39)
const C_STEEL := Color(0.72, 0.74, 0.76)
const C_WIRE := Color(0.42, 0.43, 0.45)
const C_ROPE := Color(0.86, 0.84, 0.78)
const C_SPAR := Color(0.78, 0.8, 0.82)
const C_DARK := Color(0.16, 0.17, 0.18)
const C_LEAD := Color(0.3, 0.31, 0.32)

var faces := 0  ## voxel faces emitted (for the performance report)


static func t_of(z: float) -> float:
	return (z - Z_BOW) / LEN


static func sheer(t: float) -> float:
	return 1.0 + 0.4 * pow(1.0 - t, 2.4) + 0.05 * t * t


static func half_beam(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < 0.56:
		var q := (0.56 - t) / 0.56
		return MAX_HB * pow(maxf(1.0 - q * q, 0.0), 0.72)
	var r := (t - 0.56) / 0.44
	return MAX_HB - 0.42 * r * r


## Bottom of the canoe body on the centreline.
static func keel_line(t: float) -> float:
	return -0.62 * pow(sin(PI * clampf(t * 1.02, 0.0, 1.0)), 0.55) + 0.24 * pow(t, 6.0)


## Hull half-width at station t and height y (0 outside the hull).
static func hull_half_width(t: float, y: float) -> float:
	var kb := keel_line(t)
	var sh := sheer(t)
	if y < kb or t <= 0.0:
		return 0.0
	var s := clampf((y - kb) / (sh - kb), 0.0, 1.0)
	var p := lerpf(1.2, 2.6, smoothstep(0.0, 0.45, t))
	p = lerpf(p, 3.4, smoothstep(0.65, 1.0, t))
	return half_beam(t) * (1.0 - pow(1.0 - s, p))


static func deck_y(t: float, x: float) -> float:
	var hb := maxf(half_beam(t), 0.01)
	return sheer(t) + 0.07 * (1.0 - clampf((x / hb) * (x / hb), 0.0, 1.0))


static func stem_z(y: float) -> float:
	return Z_BOW + 0.42 * pow(1.0 - clampf(y / 1.4, 0.0, 1.0), 1.3)


static func transom_z(y: float) -> float:
	return 4.95 + 0.4 * clampf((y - 0.2) / 1.1, 0.0, 1.0)


static func cabin_half(z: float) -> float:
	# Cabin trunk: rounded front, parallel sides.
	if z < -3.05 or z > 0.95:
		return 0.0
	var f := clampf((z + 3.05) / 0.9, 0.0, 1.0)
	return 1.15 * sqrt(f) * (0.75 + 0.25 * f)


static func _hash(x: int, y: int, z: int) -> float:
	return VoxelMesher.hash3(x, y, z)


## Which cells a voxel pass fills: everything (M002 baseline), only the hull
## body (hull, deck, toerail, keel; cockpit carved out), or only the
## superstructure (cabin, coamings, cockpit tub, deck gear).
enum Part { ALL, BODY, SUPER }

const TUB_X := 1.2          ## cockpit tub (super) / deck hole (smooth body)
const TUB_Z0 := 0.85
const TUB_Z1 := 4.3
const TUB_DEPTH := 0.6


static var _variants := {}


## The yacht's meshes in one art mode, built on first use and cached:
## {hull, boom, rudder, faces, build_ms, triangles}.
##  VOXEL:       hull body re-voxelised at 0.05 m (half the M002 step) +
##               0.1 m superstructure, voxel spars and rudder.
##  HYBRID:      smooth lofted hull, deck, keel, rudder and spars + the 0.1 m
##               voxel superstructure (cabin, cockpit, gear).
##  TRADITIONAL: everything modelled.
static func variant(mode: int) -> Dictionary:
	if _variants.has(mode):
		return _variants[mode]
	var t0 := Time.get_ticks_usec()
	var vmat := WorldLook.voxel_material()
	var pmat := WorldLook.poly_material()
	var b := YachtBuilder.new()
	var out := {}
	var hull := ArrayMesh.new()
	var rig := MeshBuffer.new()
	b._add_rigging(rig)
	if mode == ArtStyle.Mode.TRADITIONAL:
		var k := PolyKit.new()
		YachtSmooth.body(k)
		YachtSmooth.superstructure(k)
		YachtSmooth.mast(k)
		YachtSmooth.from_buffer(k, rig)
		k.to_mesh(pmat, hull)
	else:
		var buf := MeshBuffer.new()
		if mode == ArtStyle.Mode.VOXEL:
			var body := hull_grid(VS * 0.5)
			b._fill(body, Part.BODY)
			b._add_keel(body)
			b.faces += VoxelMesher.append(body, buf, Vector3.ZERO, 0.02)
		var sup := hull_grid(VS)
		b._fill(sup, Part.SUPER)
		b._add_deck_gear(sup)
		b.faces += VoxelMesher.append(sup, buf, Vector3.ZERO, 0.022)
		if mode == ArtStyle.Mode.VOXEL:
			b._voxel_mast(buf)
		buf.verts.append_array(rig.verts)
		var base := buf.norms.size()
		buf.norms.append_array(rig.norms)
		buf.cols.append_array(rig.cols)
		buf.uvs.append_array(rig.uvs)
		buf.uv2s.append_array(rig.uv2s)
		for i in rig.inds:
			buf.inds.append(base + i)
		hull = buf.to_mesh(vmat)
		if mode == ArtStyle.Mode.HYBRID:
			var k := PolyKit.new()
			YachtSmooth.body(k)
			YachtSmooth.mast(k)
			k.to_mesh(pmat, hull)
	out["hull"] = hull
	if mode == ArtStyle.Mode.VOXEL:
		out["boom"] = b.build_boom(vmat)
		out["rudder"] = b.build_rudder(vmat, VS * 0.5)
	else:
		var kb := PolyKit.new()
		YachtSmooth.boom(kb)
		out["boom"] = kb.to_mesh(pmat)
		var kr := PolyKit.new()
		YachtSmooth.rudder(kr)
		out["rudder"] = kr.to_mesh(pmat)
	out["faces"] = b.faces
	out["build_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	ArtStyle.add_build_ms("yacht_" + str(mode), out.build_ms)
	_variants[mode] = out
	return out


## M002 baseline: the whole hull at 0.1 m voxels, mast, rigging - one mesh.
func build_hull(material: Material) -> ArrayMesh:
	var buf := MeshBuffer.new()
	var g := hull_grid(VS)
	_fill(g, Part.ALL)
	_add_keel(g)
	_add_deck_gear(g)
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.022)
	_voxel_mast(buf)
	_add_rigging(buf)
	return buf.to_mesh(material)


static func hull_grid(vs: float) -> VoxelGrid:
	var n := Vector3i(int(round(4.0 / vs)), int(round(4.5 / vs)), int(round(11.4 / vs)))
	return VoxelGrid.new(n, vs, Vector3(-2.0, -2.1, -5.8))


## Fill the voxel hull grid `g` (any voxel size) with the chosen part.
func _fill(g: VoxelGrid, part: int) -> void:
	var vs := g.vs
	var size := g.size()
	for zi in size.z:
		var z := -5.8 + (zi + 0.5) * vs
		var t := t_of(z)
		var cab := cabin_half(z)
		var in_tub_z := z > TUB_Z0 and z < TUB_Z1
		for yi in size.y:
			var y := -2.1 + (yi + 0.5) * vs
			var hw := hull_half_width(t, y)
			for xi in size.x:
				var x := -2.0 + (xi + 0.5) * vs
				var ax := absf(x)
				var r := _hash(xi, yi, zi)
				var m := 0
				var c := Color()
				var dk := deck_y(t, x)
				var in_hull := hw > 0.0 and ax <= hw and z >= stem_z(y) and z <= transom_z(y) and y < dk
				# --- Hull body up to the deck.
				if in_hull and part != Part.SUPER:
					m = VoxelMesher.GLOSS
					if y < 0.0:
						c = C_ANTIFOUL
						m = VoxelMesher.MATTE
					elif y < 0.13:
						c = C_BOOT
					elif y > sheer(t) - 0.16 and y < sheer(t) - 0.07:
						c = C_BOOT  # sheer stripe
					else:
						c = C_TOPSIDE
					# Portlights: three long dark windows on the topsides.
					if y > 0.62 and y < 0.76 and ax > hw - 0.12:
						for wz in [-2.55, -1.55, -0.55]:
							if z > wz - 0.38 and z < wz + 0.38:
								c = C_GLASS
								m = VoxelMesher.GLASS
					# Deck surface: teak planks running fore and aft.
					if y > dk - vs:
						c = C_TEAK * (0.86 + 0.18 * _hash(int(x / 0.1 + 100.0), 0, int((z + 6.0) / 1.2)))
						c.a = 1.0
						m = VoxelMesher.MATTE
					if part == Part.ALL:
						# Cockpit well, benches and the transom step.
						if z > 1.0 and z < 4.15 and ax < 1.05 and y > dk - 0.5:
							if ax < 0.55 or y > dk - 0.12:
								m = 0
							else:
								c = C_TEAK * (0.9 + 0.14 * _hash(0, int(y / 0.1 + 50.0), int(z / 0.6 + 20.0)))
								c.a = 1.0
					elif in_tub_z and ax < TUB_X and y > dk - TUB_DEPTH:
						m = 0      # the tub comes from the superstructure pass
				elif in_hull and part == Part.SUPER and in_tub_z and ax < TUB_X and y > dk - TUB_DEPTH:
					# Cockpit tub: floor, benches, well walls.
					var wall := ax >= 1.05 or z < 1.0 or z > 4.15
					if wall or y < dk - 0.5 or (ax >= 0.55 and y < dk - 0.12):
						m = VoxelMesher.MATTE
						c = C_TEAK * (0.9 + 0.14 * _hash(0, int(y / 0.1 + 50.0), int(z / 0.6 + 20.0)))
						if wall and y > dk - 0.12:
							c = C_CABIN
							m = VoxelMesher.GLOSS
						c.a = 1.0
				# --- Toerail.
				elif part != Part.SUPER and hw > 0.0 and z > stem_z(y) + 0.05 and z < transom_z(y) - 0.05 and ax <= half_beam(t) and ax > half_beam(t) - 0.1 and y >= dk - 0.02 and y < sheer(t) + 0.12:
					m = VoxelMesher.GLOSS
					c = C_VARNISH
				# --- Cabin trunk.
				elif part != Part.BODY and cab > 0.0 and ax < cab and y >= sheer(t) and y < sheer(t) + 0.62 - 0.12 * clampf((ax - 0.6) / 0.55, 0.0, 1.0) - 0.15 * clampf((-2.6 - z) / 0.45, 0.0, 1.0):
					m = VoxelMesher.GLOSS
					c = C_CABIN
					var top := sheer(t) + 0.62 - 0.12 * clampf((ax - 0.6) / 0.55, 0.0, 1.0) - 0.15 * clampf((-2.6 - z) / 0.45, 0.0, 1.0)
					if y > top - vs:
						c = C_NONSKID * (0.96 + 0.05 * r)
						m = VoxelMesher.MATTE
					elif y > sheer(t) + 0.2 and y < sheer(t) + 0.4 and ax > cab - 0.12 and z > -2.7 and z < 0.55:
						c = C_GLASS
						m = VoxelMesher.GLASS
				# --- Cockpit coamings.
				elif part != Part.BODY and z > 0.95 and z < 4.15 and ax >= 1.05 and ax < 1.18 and y >= sheer(t) and y < sheer(t) + 0.26:
					m = VoxelMesher.GLOSS
					c = C_VARNISH if y > sheer(t) + 0.16 else C_CABIN
				if m != 0:
					g.set_v(xi, yi, zi, m, c)


func _voxel_mast(buf: MeshBuffer) -> void:
	# Mast: its own fine voxel column, merged into the same surface.
	var mast_base := sheer(t_of(MAST_Z)) + 0.6
	var mh := int((MAST_TOP - mast_base) / SPAR_VS)
	var mg := VoxelGrid.new(Vector3i(26, mh + 2, 5), SPAR_VS, Vector3(-13 * SPAR_VS, mast_base, MAST_Z - 2.5 * SPAR_VS))
	for yi in mh + 2:
		var y := mast_base + (yi + 0.5) * SPAR_VS
		for zi in 5:
			for xi in range(11, 15):
				if yi < mh and zi >= 1 and zi <= 4 and xi >= 12 and xi <= 13:
					mg.set_v(xi, yi, zi, VoxelMesher.METAL, C_SPAR)
		# Spreaders.
		if absf(y - SPREADER_Y) < SPAR_VS * 0.5:
			for xi in 26:
				mg.set_v(xi, yi, 2, VoxelMesher.METAL, C_SPAR)
	# Masthead crane and light.
	for xi in range(11, 15):
		for zi in 5:
			mg.set_v(xi, mh, zi, VoxelMesher.METAL, C_DARK)
	mg.set_v(12, mh + 1, 2, VoxelMesher.GLASS, Color(0.9, 0.9, 0.85))
	faces += VoxelMesher.append(mg, buf, Vector3.ZERO, 0.02)


func _add_keel(g: VoxelGrid) -> void:
	var size := g.size()
	var vs := g.vs
	for zi in size.z:
		var z := -5.8 + (zi + 0.5) * vs
		var kb := keel_line(t_of(z))
		for yi in size.y:
			var y := -2.1 + (yi + 0.5) * vs
			if y > kb + 0.05 or y < -1.98:
				continue
			# Swept fin: leading edge from z -0.95 (root) to -0.55 (tip).
			var f := clampf((kb - y) / (kb + 1.6), 0.0, 1.0)
			var le := lerpf(-0.95, -0.55, f)
			var te := lerpf(0.35, 0.3, f)
			var fin := z > le and z < te and y > -1.62
			# Lead bulb.
			var bz := (z - 0.0) / 0.85
			var by := (y + 1.78) / 0.2
			var bulb_r := 0.22 * sqrt(maxf(1.0 - bz * bz, 0.0))
			for xi in size.x:
				var x := -2.0 + (xi + 0.5) * vs
				if fin and absf(x) < 0.1:
					g.set_v(xi, yi, zi, VoxelMesher.MATTE, C_ANTIFOUL)
				elif absf(by) <= 1.0 and absf(x) < bulb_r * sqrt(maxf(1.0 - by * by * 0.5, 0.0)) + 0.02 and absf(bz) < 1.0:
					g.set_v(xi, yi, zi, VoxelMesher.MATTE, C_ANTIFOUL * 0.85)


func _top(g: VoxelGrid, xi: int, zi: int) -> int:
	var size := g.size()
	for yi in range(size.y - 1, -1, -1):
		if g.get_m(xi, yi, zi) != 0:
			return yi
	# Superstructure-only grid: sit on the (smooth or fine) deck instead.
	var x := -2.0 + (xi + 0.5) * VS
	var z := -5.8 + (zi + 0.5) * VS
	return _yi(deck_y(t_of(z), x)) - 1


func _xi(x: float) -> int:
	return int(floor((x + 2.0) / VS))


func _zi(z: float) -> int:
	return int(floor((z + 5.8) / VS))


func _yi(y: float) -> int:
	return int(floor((y + 2.1) / VS))


func _add_deck_gear(g: VoxelGrid) -> void:
	# Winches on the coamings and cabin top.
	for wz in [1.45, 2.85]:
		for sx in [-1, 1]:
			var x0 := _xi(sx * 1.12) - 1
			var z0 := _zi(wz) - 1
			var y0 := _top(g, x0 + 1, z0 + 1) + 1
			for dy in 2:
				for dx in 2:
					for dz in 2:
						g.set_v(x0 + dx, y0 + dy, z0 + dz, VoxelMesher.METAL, C_STEEL if dy == 1 else C_DARK)
	# Forward hatch (smoked acrylic) and a mid-cabin hatch.
	for h in [[-3.85, 0.35], [-1.95, 0.3]]:
		var zc: float = h[0]
		var half: float = h[1]
		for zi in range(_zi(zc - half), _zi(zc + half)):
			for xi in range(_xi(-half), _xi(half)):
				var y0 := _top(g, xi, zi) + 1
				var edge := zi == _zi(zc - half) or zi == _zi(zc + half) - 1 or xi == _xi(-half) or xi == _xi(half) - 1
				g.set_v(xi, y0, zi, VoxelMesher.GLOSS if edge else VoxelMesher.GLASS, C_CABIN if edge else C_GLASS)
	# Teak handrails on the cabin top.
	for sx in [-1, 1]:
		for zi in range(_zi(-2.4), _zi(0.3)):
			if zi % 5 == 0:
				continue
			var xi := _xi(sx * 0.82)
			g.set_v(xi, _top(g, xi, zi) + 1, zi, VoxelMesher.GLOSS, C_VARNISH)
	# Sprayhood (dodger) over the companionway: canvas arch with windows.
	for zi in range(_zi(0.3), _zi(1.0)):
		var z := -5.8 + (zi + 0.5) * VS
		var hgt := 0.5 * sqrt(clampf((z - 0.3) / 0.65, 0.0, 1.0))
		for xi in range(_xi(-0.95), _xi(0.95)):
			var x := -2.0 + (xi + 0.5) * VS
			var hx := hgt * sqrt(maxf(1.0 - pow(absf(x) / 0.95, 4.0), 0.0))
			var base := _top(g, xi, _zi(0.2))
			for k in int(hx / VS):
				var yi := base + 1 + k
				var front := zi <= _zi(0.3) + 2
				var win := front and k >= 2 and k <= 4 and absf(x) < 0.7 and absf(x) > 0.08
				g.set_v(xi, yi, zi, VoxelMesher.GLASS if win else VoxelMesher.MATTE, C_GLASS if win else C_CANVAS)
	# Helm pedestal and binnacle.
	var pz := _zi(WHEEL_POS.z)
	var floor_y := _yi(deck_y(t_of(WHEEL_POS.z), 0.0) - 0.5)
	for yi in range(floor_y, _yi(WHEEL_POS.y) + 1):
		for dx in 2:
			g.set_v(_xi(-0.05) + dx - 0 if dx == 0 else _xi(0.05), yi, pz - 1, VoxelMesher.METAL, C_STEEL)
	g.set_v(_xi(-0.05), _yi(WHEEL_POS.y) + 1, pz - 1, VoxelMesher.GLASS, C_DARK)
	g.set_v(_xi(0.05), _yi(WHEEL_POS.y) + 1, pz - 1, VoxelMesher.GLASS, C_DARK)
	# Bow roller and anchor at the stem head.
	var bz := _zi(-5.45)
	var by := _top(g, _xi(0.0), _zi(-5.2))
	for k in 4:
		g.set_v(_xi(-0.05), by + 1, bz + k, VoxelMesher.METAL, C_STEEL)
		g.set_v(_xi(0.05), by + 1, bz + k, VoxelMesher.METAL, C_STEEL)
	g.set_v(_xi(-0.05), by, bz - 1, VoxelMesher.METAL, C_LEAD)
	g.set_v(_xi(0.05), by, bz - 1, VoxelMesher.METAL, C_LEAD)
	g.set_v(_xi(-0.15), by - 1, bz - 1, VoxelMesher.METAL, C_LEAD)
	g.set_v(_xi(0.15), by - 1, bz - 1, VoxelMesher.METAL, C_LEAD)
	# Mooring cleats.
	for c in [Vector2(0.75, -4.6), Vector2(-0.75, -4.6), Vector2(1.2, 4.75), Vector2(-1.2, 4.75)]:
		var xi := _xi(c.x)
		var zi := _zi(c.y)
		var y0 := _top(g, xi, zi) + 1
		g.set_v(xi, y0, zi - 1, VoxelMesher.METAL, C_STEEL)
		g.set_v(xi, y0, zi + 1, VoxelMesher.METAL, C_STEEL)
		g.set_v(xi, y0, zi, VoxelMesher.METAL, C_STEEL)
	# Main traveller on the cockpit bridge and its car.
	var tz := _zi(1.05)
	for xi in range(_xi(-0.9), _xi(0.9)):
		var y0 := _top(g, xi, tz)
		g.set_v(xi, y0 + 1, tz, VoxelMesher.METAL, C_DARK)
	# Jib sheet lead blocks on the side decks.
	for sx in [-1, 1]:
		var xi := _xi(sx * 1.4)
		var zi := _zi(0.4)
		g.set_v(xi, _top(g, xi, zi) + 1, zi, VoxelMesher.METAL, C_DARK)
	# Furler drum at the tack.
	var fy := _top(g, _xi(0.0), _zi(-5.3))
	g.set_v(_xi(-0.05), fy + 1, _zi(-5.3), VoxelMesher.METAL, C_DARK)
	g.set_v(_xi(0.05), fy + 1, _zi(-5.3), VoxelMesher.METAL, C_DARK)


## Anchor points shared with the rig and the sails.
static func stem_head() -> Vector3:
	return Vector3(0.0, sheer(0.02) + 0.18, -5.32)


static func masthead() -> Vector3:
	return Vector3(0.0, MAST_TOP - 0.15, MAST_Z)


static func transom_top() -> Vector3:
	return Vector3(0.0, sheer(0.97) + 0.12, 5.1)


func _add_rigging(buf: MeshBuffer) -> void:
	var r := 0.017
	var mh := masthead()
	buf.add_tube(stem_head(), mh + Vector3(0, 0, -0.12), r, C_WIRE)            # forestay / furler
	buf.add_tube(transom_top(), mh + Vector3(0, 0.08, 0.12), r, C_WIRE)        # backstay
	var dk := sheer(t_of(MAST_Z))
	for sx in [-1.0, 1.0]:
		var chain := Vector3(sx * 1.58, dk + 0.08, MAST_Z + 0.05)
		var tip := Vector3(sx * 1.02, SPREADER_Y, MAST_Z)
		buf.add_tube(chain, tip, r, C_WIRE)                                    # cap shroud
		buf.add_tube(tip, Vector3(sx * 0.1, MAST_TOP - 0.5, MAST_Z), r, C_WIRE)
		buf.add_tube(Vector3(sx * 1.55, dk + 0.08, MAST_Z - 0.55), Vector3(sx * 0.1, SPREADER_Y - 0.05, MAST_Z - 0.1), r, C_WIRE)
		buf.add_tube(Vector3(sx * 1.55, dk + 0.08, MAST_Z + 0.55), Vector3(sx * 0.1, SPREADER_Y - 0.05, MAST_Z + 0.1), r, C_WIRE)
	# Stanchions, lifelines, pulpit and pushpit.
	var zs := [-4.15, -2.9, -1.65, -0.4, 0.85, 2.1, 3.35, 4.45]
	for sx in [-1.0, 1.0]:
		var prev_top := Vector3.ZERO
		var prev_mid := Vector3.ZERO
		for i in zs.size():
			var z: float = zs[i]
			var t := t_of(z)
			var x: float = sx * (half_beam(t) - 0.12)
			var base := Vector3(x, sheer(t) + 0.05, z)
			var top := base + Vector3(0, 0.62, 0)
			buf.add_tube(base, top, 0.016, C_STEEL)
			var mid := base + Vector3(0, 0.32, 0)
			if i > 0:
				buf.add_tube(prev_top, top, 0.009, C_ROPE * 0.95, 0.0, 4)
				buf.add_tube(prev_mid, mid, 0.009, C_ROPE * 0.95, 0.0, 4)
			prev_top = top
			prev_mid = mid
		# Pulpit leg up to the bow rail, pushpit around the stern.
		var bow := Vector3(sx * 0.32, sheer(0.03) + 0.7, -5.05)
		var bt := Vector3(sx * (half_beam(t_of(zs[0])) - 0.12), sheer(t_of(zs[0])) + 0.67, zs[0])
		buf.add_tube(bt, bow, 0.016, C_STEEL)
		buf.add_tube(Vector3(sx * 0.32, sheer(0.03) + 0.02, -5.05), bow, 0.016, C_STEEL)
		var st := Vector3(sx * 1.2, sheer(0.99) + 0.7, 4.95)
		buf.add_tube(prev_top, st, 0.016, C_STEEL)
		buf.add_tube(Vector3(sx * 1.2, sheer(0.99) + 0.05, 4.95), st, 0.016, C_STEEL)
		buf.add_tube(st, Vector3(sx * 0.35, sheer(0.99) + 0.7, 5.15), 0.016, C_STEEL)
	buf.add_tube(Vector3(-0.32, sheer(0.03) + 0.7, -5.05), Vector3(0.32, sheer(0.03) + 0.7, -5.05), 0.016, C_STEEL)
	buf.add_tube(Vector3(-0.35, sheer(0.99) + 0.7, 5.15), Vector3(0.35, sheer(0.99) + 0.7, 5.15), 0.016, C_STEEL)
	# Ensign staff on the stern.
	buf.add_tube(Vector3(0.6, sheer(0.99), 5.05), Vector3(0.75, sheer(0.99) + 1.2, 5.35), 0.014, C_VARNISH, 1.0)


## Boom (pivot space: origin at the gooseneck, boom along +Z), with the vang.
func build_boom(material: Material) -> ArrayMesh:
	var buf := MeshBuffer.new()
	var n := int(BOOM_LEN / SPAR_VS)
	var g := VoxelGrid.new(Vector3i(2, 3, n), SPAR_VS, Vector3(-SPAR_VS, -2.6 * SPAR_VS, 0.0))
	for zi in n:
		for yi in 3:
			for xi in 2:
				g.set_v(xi, yi, zi, VoxelMesher.METAL, C_SPAR if zi < n - 2 else C_DARK)
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.02)
	var mast_foot := Vector3(0.0, sheer(t_of(MAST_Z)) + 0.62 - GOOSENECK.y, -0.2)
	buf.add_tube(Vector3(0, -0.2, 0.95), mast_foot, 0.02, C_DARK)                     # vang
	buf.add_tube(Vector3(0, 0.02, BOOM_LEN - 0.05), Vector3(0, MAST_TOP - 0.4 - GOOSENECK.y, -0.2), 0.006, C_ROPE, 0.0, 3)  # topping lift
	return buf.to_mesh(material)


## Spade rudder (pivot space: origin on the stock at the hull bottom).
func build_rudder(material: Material, vs: float = VS) -> ArrayMesh:
	var buf := MeshBuffer.new()
	var ny := int(round(1.3 / vs))
	var nz := int(round(0.6 / vs))
	var nx := int(round(0.2 / vs))
	var g := VoxelGrid.new(Vector3i(nx, ny, nz), vs, Vector3(-0.1, -1.3, -0.12))
	for yi in ny:
		var f := float(yi) / (ny - 1)
		var chord := int(round(lerpf(0.4, 0.6, f) / vs))
		for zi in chord:
			for xi in nx:
				g.set_v(xi, yi, zi, VoxelMesher.MATTE, C_ANTIFOUL)
	faces += VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	return buf.to_mesh(material)


## Steering wheel (pivot space: hub at origin, wheel in the XY plane).
func build_wheel(material: Material) -> ArrayMesh:
	var buf := MeshBuffer.new()
	var n := 20
	var rad := 0.46
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		buf.add_tube(Vector3(cos(a0), sin(a0), 0) * rad, Vector3(cos(a1), sin(a1), 0) * rad, 0.022, C_STEEL)
	for i in 6:
		var a := TAU * float(i) / 6.0
		buf.add_tube(Vector3.ZERO, Vector3(cos(a), sin(a), 0) * rad, 0.012, C_STEEL)
	buf.add_box(Vector3.ZERO, Vector3(0.05, 0.05, 0.06), C_DARK, 3.0)
	return buf.to_mesh(material)


## Masthead wind indicator (pivot at the masthead; arrow points into the wind).
func build_windex(material: Material) -> ArrayMesh:
	var buf := MeshBuffer.new()
	buf.add_tube(Vector3(0, 0, 0), Vector3(0, 0.25, 0), 0.008, C_DARK)
	buf.add_tube(Vector3(0, 0.25, -0.22), Vector3(0, 0.25, 0.3), 0.008, C_DARK)
	buf.add_box(Vector3(0, 0.25, 0.28), Vector3(0.004, 0.06, 0.05), Color(0.85, 0.2, 0.12), 1.0)
	return buf.to_mesh(material)
