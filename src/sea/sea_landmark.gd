class_name SeaLandmark
extends RefCounted
## The approach to Saltmere seen from the open-sea diorama: a rocky islet with
## a white lighthouse and the harbour breakwater (0.25 m voxels). It slides
## into the square as the yacht nears the harbour and is cut cleanly at the
## diorama's edges by the voxel shader's clip.

static var _mesh: ArrayMesh


static func mesh(mat: Material) -> ArrayMesh:
	if _mesh != null:
		return _mesh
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
	for yi in s.y:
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
	_mesh = buf.to_mesh(mat)
	return _mesh
