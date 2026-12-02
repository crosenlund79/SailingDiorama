class_name ClothGrid
extends RefCounted
## A (u, v) grid mesh for the shader-driven sails and flag: positions are
## placeholders (the vertex shader computes them from UV), so the mesh is
## uploaded once and never touched again.

static func build(nu: int, nv: int, material: Material, aabb: AABB) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var inds := PackedInt32Array()
	for j in nv + 1:
		for i in nu + 1:
			var uv := Vector2(float(i) / nu, float(j) / nv)
			uvs.append(uv)
			verts.append(Vector3(0.0, uv.y, uv.x))
			norms.append(Vector3.RIGHT)
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			var b := a + 1
			var c := a + nu + 1
			var d := c + 1
			# Front face = the side the shader's cross(du, dv) normal points to.
			inds.append_array([a, c, b, b, c, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	mesh.custom_aabb = aabb
	return mesh
