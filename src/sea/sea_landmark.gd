class_name SeaLandmark
extends RefCounted
## The approach to Saltmere seen from the open-sea diorama: a rocky islet with
## a white lighthouse and the harbour breakwater (0.25 m voxels). It slides
## into the square as the yacht nears the harbour and is cut cleanly at the
## diorama's edges by the voxel shader's clip.

static var _mesh: ArrayMesh
static var _modes := {}
static var _vclip: ShaderMaterial
static var _pclip: ShaderMaterial


## The landmark in an art mode (cached), cut at the sea square's edges:
## Voxel - all voxels; Hybrid - voxel islet and breakwater, turned tower;
## Traditional - all modelled.
static func for_mode(m: int) -> ArrayMesh:
	if _modes.has(m):
		return _modes[m]
	var t0 := Time.get_ticks_usec()
	if _vclip == null:
		_vclip = ShaderMaterial.new()
		_vclip.shader = WorldLook.voxel_material().shader
		_vclip.set_shader_parameter("clip_half", OceanDiorama.SIZE * 0.5)
		_pclip = ShaderMaterial.new()
		_pclip.shader = WorldLook.poly_material().shader
		_pclip.set_shader_parameter("clip_half", OceanDiorama.SIZE * 0.5)
	var out: ArrayMesh
	if m == ArtStyle.Mode.TRADITIONAL:
		var k := PolyKit.new()
		_poly_islet(k)
		_poly_tower(k)
		out = k.to_mesh(_pclip)
	else:
		out = _voxel(_vclip, m == ArtStyle.Mode.VOXEL)
		if m == ArtStyle.Mode.HYBRID:
			var k := PolyKit.new()
			_poly_tower(k)
			k.to_mesh(_pclip, out)
	ArtStyle.add_build_ms("landmark_" + str(m), (Time.get_ticks_usec() - t0) / 1000.0)
	_modes[m] = out
	return out


static func _poly_tower(k: PolyKit) -> void:
	var white := Color(0.93, 0.92, 0.88)
	var red := Color(0.72, 0.15, 0.12)
	var r := func(y: float) -> float: return 1.35 - 0.04 * (y - 1.2)
	k.cylinder(Vector3(0, 0.6, 0), 0.6, 1.6, 1.5, Color(0.42, 0.39, 0.35), PolyKit.MATTE, 24)
	for seg in [[1.2, 5.0, white], [5.0, 6.4, red], [6.4, 8.5, white]]:
		var y0: float = seg[0]
		var y1: float = seg[1]
		k.cylinder(Vector3(0, y0, 0), y1 - y0, r.call(y0), r.call(y1), seg[2], PolyKit.GLOSS, 24)
	k.cylinder(Vector3(0, 8.5, 0), 0.3, 1.25, 1.25, Color(0.15, 0.15, 0.16), PolyKit.METAL, 24)
	k.cylinder(Vector3(0, 8.8, 0), 1.0, 0.85, 0.85, Color(1.0, 0.86, 0.55), PolyKit.GLOW, 16)
	k.cylinder(Vector3(0, 9.8, 0), 0.9, 0.95, 0.12, red, PolyKit.GLOSS, 16)
	for i in 8:
		var a := TAU * i / 8.0
		k.tube(Vector3(cos(a) * 1.22, 8.8, sin(a) * 1.22), Vector3(cos(a) * 1.22, 9.3, sin(a) * 1.22), 0.025, Color(0.15, 0.15, 0.16), PolyKit.METAL, 4)


static func _poly_islet(k: PolyKit) -> void:
	# Rock dome as a smooth noisy heightfield, grass on the crown.
	var n := 36
	var span := 7.5
	var hts := []
	for j in n + 1:
		var row := []
		for i in n + 1:
			var x := lerpf(-span, span, float(i) / n)
			var z := lerpf(-span, span, float(j) / n)
			var r := sqrt(x * x + z * z)
			var nz := (sin(x * 1.3) * cos(z * 1.1) + sin(x * 2.9 + z * 2.3) * 0.5) * 0.18
			row.append(maxf(1.6 * (1.0 - pow(r / 6.5, 2.0)) + nz, -2.5))
		hts.append(row)
	var base := k.verts.size()
	for j in n + 1:
		for i in n + 1:
			var x := lerpf(-span, span, float(i) / n)
			var z := lerpf(-span, span, float(j) / n)
			var h: float = hts[j][i]
			var hx: float = hts[j][mini(i + 1, n)] - hts[j][maxi(i - 1, 0)]
			var hz: float = hts[mini(j + 1, n)][i] - hts[maxi(j - 1, 0)][i]
			var nrm := Vector3(-hx, 2.0 * (2.0 * span / n), -hz).normalized()
			var col := Color(0.42, 0.39, 0.35)
			if h > 0.7:
				col = Color(0.38, 0.47, 0.28)
			elif h < 0.1 and h > -0.5:
				col = Color(0.22, 0.27, 0.21)
			k._v(Vector3(x, h, z), nrm, col, PolyKit.MATTE, 0, Vector2.ZERO)
	for j in n:
		for i in n:
			var a := base + j * (n + 1) + i
			var b := a + 1
			var c := a + n + 2
			var d := a + n + 1
			k.inds.append_array([a, b, c, a, c, d])
	# Breakwater: dressed granite blocks on the old curve.
	var x := 5.5
	var i := 0
	while x < 25.5:
		var zc := 0.5 * sin((x + 0.75) * 0.15)
		var top := 1.1 + (0.25 if i % 2 == 0 else 0.0)
		k.box(Vector3(x + 0.02, -2.5, zc - 1.6), Vector3(x + 1.48, top, zc + 1.6), Color(0.6, 0.59, 0.56) * (0.85 + 0.15 * VoxelMesher.hash3(i, 2, 0)), PolyKit.MATTE, PolyKit.Pattern.STONE, 0.05)
		x += 1.5
		i += 1


static func mesh(mat: Material) -> ArrayMesh:
	if _mesh != null:
		return _mesh
	_mesh = _voxel(mat, true)
	return _mesh


static func _voxel(mat: Material, with_tower: bool) -> ArrayMesh:
	var vs := 0.25
	var g := HarbourBuilder.grid(Vector3(-8.0, -4.0, -8.0), Vector3(26.0, 12.0, 8.0), vs)
	var s := g.size()
	var o := g.origin + Vector3.ONE * vs
	for zi in s.z:
		var z := o.z + (zi + 0.5) * vs
		for xi in s.x:
			var x := o.x + (xi + 0.5) * vs
			var r := sqrt(x * x + z * z)
			var n := VoxelMesher.hash3(xi / 3, 0, zi / 3)
			# Islet: a low dome of rock with ragged edges.
			var top := 1.6 * (1.0 - pow(r / 6.5, 2.0)) + (n - 0.5) * 0.6
			# Breakwater arm running east: granite blocks above the water.
			var bw := x > 3.0 and x < 25.5 and absf(z - 0.5 * sin(x * 0.15)) < 1.6
			if bw:
				top = maxf(top, 1.1 + (0.25 if (int(x / 1.5) % 2 == 0) else 0.0))
			for yi in s.y:
				var y := o.y + (yi + 0.5) * vs
				if y > top:
					break
				var c := Color(0.42, 0.39, 0.35) * (0.8 + 0.3 * VoxelMesher.hash3(xi, yi, zi))
				if y < 0.1 and y > -0.5:
					c = Color(0.22, 0.27, 0.21)
				if bw and r > 6.0:
					c = Color(0.6, 0.59, 0.56) * (0.82 + 0.2 * VoxelMesher.hash3(int(x / 1.5), yi / 2, 0))
				if y > top - vs and not bw and r < 6.0 and top > 0.6:
					c = Color(0.38, 0.47, 0.28) * (0.85 + 0.25 * VoxelMesher.hash3(xi, yi, zi))   # grass
				g.set_v(xi, yi, zi, VoxelMesher.MATTE, c)
	# Lighthouse: white tower with a red band, lantern and dome.
	for yi in (s.y if with_tower else 0):
		var y := o.y + (yi + 0.5) * vs
		if y < 1.2 or y > 11.0:
			continue
		var rad := 1.35 - 0.04 * (y - 1.2)
		var c := Color(0.93, 0.92, 0.88)
		if y > 5.0 and y < 6.4:
			c = Color(0.72, 0.15, 0.12)
		var m := VoxelMesher.GLOSS
		if y > 8.8 and y < 9.8:
			rad = 0.85
			c = Color(1.0, 0.86, 0.55)
			m = VoxelMesher.GLOW
		elif y >= 9.8:
			rad = 0.95 - (y - 9.8) * 0.7
			c = Color(0.72, 0.15, 0.12)
		elif y > 8.5:
			rad = 1.25
			c = Color(0.15, 0.15, 0.16)
		for zi in s.z:
			var z := o.z + (zi + 0.5) * vs
			for xi in s.x:
				var x := o.x + (xi + 0.5) * vs
				if x * x + z * z < rad * rad:
					g.set_v(xi, yi, zi, m, c)
	var buf := MeshBuffer.new()
	VoxelMesher.append(g, buf, Vector3.ZERO, 0.03)
	return buf.to_mesh(mat)
