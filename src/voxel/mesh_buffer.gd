class_name MeshBuffer
extends RefCounted
## Growing vertex arrays for ONE mesh surface. The voxel mesher and the thin
## rigging/rail builder both append here, so a whole model (hull, mast,
## fittings, standing rigging) ends up as a single draw call with one shared
## material.
##
## Vertex layout (read by voxel_model.gdshader):
##   COLOR.rgb = sRGB colour (face shade + jitter baked in), COLOR.a = AO
##   UV.x = material kind (0 matte, 1 gloss, 2 glass, 3 metal), UV.y = random
##   UV2  = face corner (0..1) for the voxel bevel; (0.5, 0.5) = no bevel.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array()
var inds := PackedInt32Array()


func vertex_count() -> int:
	return verts.size()


## A thin prism (n sides) from a to b: ropes, wires, rails. No bevel.
func add_tube(a: Vector3, b: Vector3, radius: float, c: Color, kind: float = 3.0, sides: int = 5) -> void:
	var axis := b - a
	if axis.length() < 0.0001:
		return
	var d := axis.normalized()
	var ref := Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT
	var u := d.cross(ref).normalized()
	var v := d.cross(u)
	var base := verts.size()
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var n := u * cos(ang) + v * sin(ang)
		for e in 2:
			verts.append((a if e == 0 else b) + n * radius)
			norms.append(n)
			cols.append(Color(c.r, c.g, c.b, 1.0))
			uvs.append(Vector2(kind, 0.5))
			uv2s.append(Vector2(0.5, 0.5))
	for i in sides:
		var i0 := base + i * 2
		var i1 := base + ((i + 1) % sides) * 2
		inds.append_array([i0, i0 + 1, i1, i1, i0 + 1, i1 + 1])


## A box (axis aligned in the given basis) without bevel: small fittings.
func add_box(center: Vector3, half: Vector3, c: Color, kind: float = 0.0, basis: Basis = Basis.IDENTITY) -> void:
	var dirs := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for n: Vector3 in dirs:
		var t := Vector3.UP if absf(n.y) < 0.5 else Vector3.RIGHT
		var b := n.cross(t)
		var base := verts.size()
		var corners := [-t - b, t - b, t + b, -t + b]
		for k in 4:
			var p: Vector3 = (n + corners[k]) * half
			verts.append(center + basis * p)
			norms.append((basis * n).normalized())
			cols.append(Color(c.r, c.g, c.b, 1.0))
			uvs.append(Vector2(kind, 0.5))
			uv2s.append(Vector2(0.5, 0.5))
		inds.append_array([base, base + 2, base + 1, base, base + 3, base + 2])


func to_mesh(material: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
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
	mesh.surface_set_material(0, material)
	return mesh
