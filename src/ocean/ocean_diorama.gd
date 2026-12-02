class_name OceanDiorama
extends Node3D
## A physical block of sea: wave surface, cut-away water walls and (for the
## open-sea diorama) a voxel wooden plinth with a seabed. Meshes are built
## once; per frame only shader uniforms change (wave phases, noise offsets,
## boat speed). The harbour reuses it with a rectangle, three walls (the quay
## closes the fourth side) and its own plinth.
## Draw calls: surface 1, walls 1, plinth 1.

const SIZE := 48.0
const DEPTH := 4.2
const SEGMENTS := 160
const PLINTH_VS := 0.6

## Water rectangle (x, z), depth, which walls to show [north, east, south, west].
var rect := Rect2(-SIZE * 0.5, -SIZE * 0.5, SIZE, SIZE)
var depth := DEPTH
var walls := [true, true, true, true]
var with_plinth := true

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
	surface_material.set_shader_parameter("bounds", Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	surface_material.set_shader_parameter("detail_a", detail_tex)
	surface_material.set_shader_parameter("foam_noise", foam_tex)
	var plane := PlaneMesh.new()
	plane.size = rect.size
	plane.center_offset = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	plane.subdivide_width = int(rect.size.x / SIZE * SEGMENTS) - 1
	plane.subdivide_depth = int(rect.size.y / SIZE * SEGMENTS) - 1
	plane.material = surface_material
	plane.custom_aabb = AABB(Vector3(rect.position.x, -2.0, rect.position.y), Vector3(rect.size.x, 4.0, rect.size.y))
	var surface := MeshInstance3D.new()
	surface.name = "Surface"
	surface.mesh = plane
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

	wall_material = ShaderMaterial.new()
	wall_material.shader = load("res://src/ocean/ocean_wall.gdshader")
	wall_material.set_shader_parameter("depth", depth)
	wall_material.set_shader_parameter("foam_noise", foam_tex)
	var walls := MeshInstance3D.new()
	walls.name = "Walls"
	walls.mesh = _wall_mesh()
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(walls)

	if with_plinth:
		_plinth = MeshInstance3D.new()
		_plinth.name = "Plinth"
		add_child(_plinth)
		apply_mode(ArtStyle.mode)


var _plinth: MeshInstance3D
static var _plinths := {}


## Walnut plinth: voxels in Voxel and Hybrid, modelled in Traditional.
func apply_mode(m: int) -> void:
	if _plinth == null:
		return
	var key := 1 if m == ArtStyle.Mode.TRADITIONAL else 0
	if not _plinths.has(key):
		if key == 0:
			_plinths[key] = _plinth_mesh(WorldLook.voxel_material())
		else:
			var k := PolyKit.new()
			var t := PLINTH_VS
			var h := SIZE * 0.5
			var y0 := -DEPTH - 2.0 * t
			var walnut := Color(0.33, 0.21, 0.13)
			k.box(Vector3(-h - t, y0, -h - t), Vector3(h + t, y0 + t, h + t), walnut, PolyKit.GLOSS, PolyKit.Pattern.PLANKS, 0.04)
			k.box(Vector3(-h - t + 0.02, y0 + t, -h - t + 0.02), Vector3(h + t - 0.02, y0 + t + 0.12, h + t - 0.02), Color(0.62, 0.5, 0.3), PolyKit.GLOSS, 0, 0.03)
			for e in [[Vector3(-h - t, 0, -h - t), Vector3(-h, 0, h + t)], [Vector3(h, 0, -h - t), Vector3(h + t, 0, h + t)],
					[Vector3(-h, 0, -h - t), Vector3(h, 0, -h)], [Vector3(-h, 0, h), Vector3(h, 0, h + t)]]:
				k.box(e[0] + Vector3(0, y0 + t, 0), e[1] + Vector3(0, y0 + 3.0 * t, 0), walnut, PolyKit.GLOSS, PolyKit.Pattern.PLANKS, 0.04)
			k.quad(Vector3(-h, -DEPTH, h), Vector3(h, -DEPTH, h), Vector3(h, -DEPTH, -h), Vector3(-h, -DEPTH, -h), Color(0.36, 0.34, 0.28), PolyKit.MATTE, PolyKit.Pattern.COBBLES, Vector3.UP)
			_plinths[key] = k.to_mesh(WorldLook.poly_material())
	_plinth.mesh = _plinths[key]


func _wall_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var inds := PackedInt32Array()
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	# Each side runs so that its outward normal is on the clockwise-front side.
	var all_sides := [
		[Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(0, 0, -1)],   # north
		[Vector3(x1, 0, z1), Vector3(x1, 0, z0), Vector3(1, 0, 0)],    # east
		[Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(0, 0, 1)],    # south
		[Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(-1, 0, 0)],   # west
	]
	for si in 4:
		if not walls[si]:
			continue
		var s: Array = all_sides[si]
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var n: Vector3 = s[2]
		var base := verts.size()
		var segs := int(a.distance_to(b) / SIZE * SEGMENTS)
		for i in segs + 1:
			var p := a.lerp(b, float(i) / segs)
			for row in 2:
				verts.append(p)
				norms.append(n)
				uvs.append(Vector2(float(i) / segs, float(row)))
		for i in segs:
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
	mesh.custom_aabb = AABB(Vector3(x0 - 1, -depth - 1, z0 - 1), Vector3(rect.size.x + 2, depth + 3, rect.size.y + 2))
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
