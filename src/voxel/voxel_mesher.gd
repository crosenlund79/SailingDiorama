class_name VoxelMesher
extends RefCounted
## Face-culled voxel mesher with baked per-vertex ambient occlusion.
## Adapted from VoxelRacing's VoxelMesher (proven there on cars and props):
## only exposed faces are emitted, every face carries 0fps-style vertex AO in
## COLOR.a, the quad is split along the diagonal that keeps the AO smooth, and
## UV2 holds the face corner so the shader can bevel each voxel.
##
## Differences from VoxelRacing: writes into a MeshBuffer (so several grids and
## thin tube geometry merge into ONE surface), material ids are the yacht's
## (matte, gloss paint/varnish, glass, metal) and no damage components.
##
## Meshes are built once at startup and never regenerated per frame.
## Directions: 0 +X, 1 -X, 2 +Y, 3 -Y, 4 +Z, 5 -Z.

const AIR := 0
const MATTE := 1
const GLOSS := 2
const GLASS := 3
const METAL := 4
const GLOW := 5

const AO_CURVE := [0.5, 0.68, 0.85, 1.0]
const NORMALS := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
const TAN_U := [Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0)]
const TAN_V := [Vector3i(0, 0, 1), Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)]
const NORMAL_I := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
const CORNER_UV := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
## Sideways / downward faces a little darker: the painted scale-model look.
const FACE_SHADE := [0.93, 0.93, 1.0, 0.7, 0.9, 0.9]


static func hash3(x: int, y: int, z: int) -> float:
	var h := (x * 374761393 + y * 668265263 + z * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


static func _delta(g: VoxelGrid, v: Vector3i) -> int:
	return v.x + v.z * g.sx + v.y * g.sx * g.sz


static func _corners() -> Array:
	var out := []
	for d in 6:
		var n := Vector3(NORMAL_I[d])
		var u := Vector3(TAN_U[d])
		var v := Vector3(TAN_V[d])
		var c := Vector3(0.5, 0.5, 0.5) + n * 0.5
		out.append([c - (u + v) * 0.5, c + (u - v) * 0.5, c + (u + v) * 0.5, c + (v - u) * 0.5])
	return out


static var _CORNERS := _corners()


## Appends every exposed face of `g` to `buf`; `pivot` is subtracted from
## every vertex. jitter: per-voxel brightness variation (0 = none).
## Returns the number of faces emitted.
static func append(g: VoxelGrid, buf: MeshBuffer, pivot: Vector3 = Vector3.ZERO, jitter: float = 0.05) -> int:
	var mat := g.mat
	var col := g.col
	var sx := g.sx
	var sz := g.sz
	var vs := g.vs
	var ao_curve := PackedFloat32Array(AO_CURVE)
	var dn := PackedInt32Array()
	var du := PackedInt32Array()
	var dv := PackedInt32Array()
	var corners := []
	for d in 6:
		dn.append(_delta(g, NORMAL_I[d]))
		du.append(_delta(g, TAN_U[d]))
		dv.append(_delta(g, TAN_V[d]))
		var cs := PackedVector3Array()
		for k in 4:
			cs.append(_CORNERS[d][k] * vs)
		corners.append(cs)
	var verts := buf.verts
	var norms := buf.norms
	var cols := buf.cols
	var uvs := buf.uvs
	var uv2s := buf.uv2s
	var inds := buf.inds
	var org := g.origin - pivot
	var nverts := verts.size()
	var faces := 0
	for y in range(1, g.sy - 1):
		for z in range(1, sz - 1):
			var row := (y * sz + z) * sx
			for x in range(1, sx - 1):
				var i := row + x
				var m := mat[i]
				if m == 0:
					continue
				var base := org + Vector3(x, y, z) * vs
				var rnd := hash3(x, y, z)
				var fuv := Vector2(float(m - 1), rnd)
				var c0 := Color.hex((col[i] << 8) | 0xff)
				var j := 1.0 + (rnd - 0.5) * 2.0 * jitter
				for d in 6:
					var ni := i + dn[d]
					if mat[ni] != 0:
						continue
					var sh: float = FACE_SHADE[d] * j
					var c := Color(c0.r * sh, c0.g * sh, c0.b * sh)
					var a := ni
					var u := du[d]
					var v := dv[d]
					var s_um := 1 if mat[a - u] != 0 else 0
					var s_up := 1 if mat[a + u] != 0 else 0
					var s_vm := 1 if mat[a - v] != 0 else 0
					var s_vp := 1 if mat[a + v] != 0 else 0
					var c_mm := 1 if mat[a - u - v] != 0 else 0
					var c_pm := 1 if mat[a + u - v] != 0 else 0
					var c_pp := 1 if mat[a + u + v] != 0 else 0
					var c_mp := 1 if mat[a - u + v] != 0 else 0
					var ao0 := 0 if (s_um and s_vm) else 3 - (s_um + s_vm + c_mm)
					var ao1 := 0 if (s_up and s_vm) else 3 - (s_up + s_vm + c_pm)
					var ao2 := 0 if (s_up and s_vp) else 3 - (s_up + s_vp + c_pp)
					var ao3 := 0 if (s_um and s_vp) else 3 - (s_um + s_vp + c_mp)
					var cs: PackedVector3Array = corners[d]
					var nrm: Vector3 = NORMALS[d]
					for k in 4:
						verts.append(base + cs[k])
						norms.append(nrm)
						uvs.append(fuv)
						uv2s.append(CORNER_UV[k])
					cols.append(Color(c.r, c.g, c.b, ao_curve[ao0]))
					cols.append(Color(c.r, c.g, c.b, ao_curve[ao1]))
					cols.append(Color(c.r, c.g, c.b, ao_curve[ao2]))
					cols.append(Color(c.r, c.g, c.b, ao_curve[ao3]))
					inds.append(nverts)
					if ao0 + ao2 >= ao1 + ao3:
						inds.append(nverts + 2)
						inds.append(nverts + 1)
						inds.append(nverts)
						inds.append(nverts + 3)
						inds.append(nverts + 2)
					else:
						inds.append(nverts + 3)
						inds.append(nverts + 1)
						inds.append(nverts + 1)
						inds.append(nverts + 3)
						inds.append(nverts + 2)
					nverts += 4
					faces += 1
	buf.verts = verts
	buf.norms = norms
	buf.cols = cols
	buf.uvs = uvs
	buf.uv2s = uv2s
	buf.inds = inds
	return faces
