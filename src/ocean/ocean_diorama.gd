class_name OceanDiorama
extends Node3D
## The physical square of sea: wave surface, four cut-away water walls and a
## voxel wooden plinth with a seabed. Meshes are built once; per frame only
## shader uniforms change (wave phases, noise offsets, boat speed).
## Draw calls: surface 1, walls 1, plinth 1.

const SIZE := 48.0
const DEPTH := 4.2
const SEGMENTS := 160
const PLINTH_VS := 0.6

var surface_material: ShaderMaterial
var wall_material: ShaderMaterial
var detail_tex: NoiseTexture2D
var foam_tex: NoiseTexture2D
var _detail_a := Vector2.ZERO
var _detail_b := Vector2.ZERO
var _foam_sea := Vector2.ZERO  ## sea offset wrapped to the foam noise period (9 m)


func build(voxel_material: Material) -> void:
	detail_tex = NoiseTexture2D.new()
	detail_tex.width = 256
	detail_tex.height = 256
	detail_tex.seamless = true
	detail_tex.as_normal_map = true
	detail_tex.bump_strength = 6.0
	var dn := FastNoiseLite.new()
	dn.frequency = 0.035
	dn.fractal_octaves = 4
	detail_tex.noise = dn
	foam_tex = NoiseTexture2D.new()
	foam_tex.width = 256
	foam_tex.height = 256
	foam_tex.seamless = true
	var fnz := FastNoiseLite.new()
	fnz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnz.frequency = 0.02
	fnz.fractal_type = FastNoiseLite.FRACTAL_FBM
	fnz.fractal_octaves = 5
	fnz.fractal_gain = 0.55
	foam_tex.noise = fnz

	surface_material = ShaderMaterial.new()
	surface_material.shader = load("res://src/ocean/ocean_surface.gdshader")
	surface_material.set_shader_parameter("half_size", SIZE * 0.5)
	surface_material.set_shader_parameter("detail_a", detail_tex)
	surface_material.set_shader_parameter("foam_noise", foam_tex)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.subdivide_width = SEGMENTS - 1
	plane.subdivide_depth = SEGMENTS - 1
	plane.material = surface_material
	plane.custom_aabb = AABB(Vector3(-SIZE * 0.5, -2.0, -SIZE * 0.5), Vector3(SIZE, 4.0, SIZE))
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = plane
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

	wall_material = ShaderMaterial.new()
	wall_material.shader = load("res://src/ocean/ocean_wall.gdshader")
	wall_material.set_shader_parameter("depth", DEPTH)
	wall_material.set_shader_parameter("foam_noise", foam_tex)
	var walls := MeshInstance3D.new()
	walls.name = "Walls"
	walls.mesh = _wall_mesh()
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(walls)

	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	plinth.mesh = _plinth_mesh(voxel_material)
	add_child(plinth)


func _wall_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	var h := SIZE * 0.5
	# Each side runs so that its outward normal is on the clockwise-front side.
	var sides := [
		[Vector3(-h, 0, h), Vector3(h, 0, h), Vector3(0, 0, 1)],
		[Vector3(h, 0, h), Vector3(h, 0, -h), Vector3(1, 0, 0)],
		[Vector3(h, 0, -h), Vector3(-h, 0, -h), Vector3(0, 0, -1)],
		[Vector3(-h, 0, -h), Vector3(-h, 0, h), Vector3(-1, 0, 0)],
	]
	for s in sides:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var n: Vector3 = s[2]
		var base := verts.size()
		for i in SEGMENTS + 1:
			var p := a.lerp(b, float(i) / SEGMENTS)
			for row in 2:
				verts.append(p)
				norms.append(n)
				uvs.append(Vector2(float(i) / SEGMENTS, float(row)))
		for i in SEGMENTS:
			var t0 := base + i * 2
			var t1 := t0 + 2
			inds.append_array([t0, t1, t0 + 1, t1, t1 + 1, t0 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = inds
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, wall_material)
	mesh.custom_aabb = AABB(Vector3(-h - 1, -DEPTH - 1, -h - 1), Vector3(SIZE + 2, DEPTH + 3, SIZE + 2))
	return mesh


func _plinth_mesh(voxel_material: Material) -> ArrayMesh:
	# Walnut base with a raised rim framing the water block; seabed on top.
	var n := int(SIZE / PLINTH_VS) + 2
	var g := VoxelGrid.new(Vector3i(n, 4, n), PLINTH_VS, Vector3(-SIZE * 0.5 - PLINTH_VS, -DEPTH - 2.0 * PLINTH_VS, -SIZE * 0.5 - PLINTH_VS))
	var walnut := Color(0.33, 0.21, 0.13)
	var trim := Color(0.62, 0.5, 0.3)
	for z in n:
		for x in n:
			var rim := x == 0 or z == 0 or x == n - 1 or z == n - 1
			var r := VoxelMesher.hash3(x, 7, z)
			g.set_v(x, 0, z, VoxelMesher.GLOSS, walnut * (0.9 + 0.12 * VoxelMesher.hash3(x / 3, 1, z)))
			g.set_v(x, 1, z, VoxelMesher.GLOSS, trim if rim else walnut)
			if rim:
				g.set_v(x, 2, z, VoxelMesher.GLOSS, walnut * (0.92 + 0.1 * r))
			else:
				# Seabed: sand and dark rock, barely seen through the water.
				var sand := Color(0.42, 0.4, 0.33) * (0.75 + 0.3 * r)
				g.set_v(x, 1, z, VoxelMesher.MATTE, sand)
				if VoxelMesher.hash3(x / 2, 3, z / 2) > 0.93:
					g.set_v(x, 2, z, VoxelMesher.MATTE, Color(0.2, 0.22, 0.2))
	var buf := MeshBuffer.new()
	VoxelMesher.append(g, buf, Vector3.ZERO, 0.04)
	return buf.to_mesh(voxel_material)


func update(waves: Waves, travel: Vector2, dt: float, boat: SailingModel) -> void:
	var a := waves.uniforms_a()
	var b := waves.uniforms_b()
	# Detail ripples drift with the water past the boat plus a slow wind drift.
	var wind := boat.wind.velocity() * 0.02
	_detail_a = (_detail_a + (travel + wind * dt) / 17.0).posmod(1.0)
	_detail_b = (_detail_b + (travel + wind * dt * 1.6) / 6.5).posmod(1.0)
	_foam_sea = (_foam_sea + travel).posmod(9.0)
	for m in [surface_material, wall_material]:
		m.set_shader_parameter("wave_a", a)
		m.set_shader_parameter("wave_b", b)
	surface_material.set_shader_parameter("detail_off_a", _detail_a)
	surface_material.set_shader_parameter("detail_off_b", Vector2(-_detail_b.y, _detail_b.x))
	surface_material.set_shader_parameter("sea", waves.sea)
	surface_material.set_shader_parameter("boat_speed", boat.speed)
	surface_material.set_shader_parameter("boat_fwd", SailingModel.heading_vector(boat.heading))
	surface_material.set_shader_parameter("foam_sea", _foam_sea)
	wall_material.set_shader_parameter("foam_sea", _foam_sea)
