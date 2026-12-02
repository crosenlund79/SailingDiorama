class_name WakeTrail
extends MeshInstance3D
## Trailing wake: drops a point at the stern every ~0.6 m (or 0.4 s) in sea
## coordinates and rebuilds a small ribbon mesh only then (~75 x 9 vertices);
## between rebuilds the shader slides it with the sea, ages it and widens it.

const MAX_AGE := 30.0
const STEP_M := 0.6
const STEP_S := 0.4
const STERN := 5.0
const ACROSS := 9   ## vertices across the ribbon (it follows the waves)

var _pts: Array[Dictionary] = []
var _anchor := Vector2.ZERO   ## sea offset at the last rebuild
var _offset := Vector2.ZERO   ## total sea offset (boat travel), CPU double precision
var _clock := 0.0
var _last_drop := -10.0
var _mat: ShaderMaterial
var _amesh := ArrayMesh.new()


func setup(foam: Texture2D) -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://src/ocean/wake.gdshader")
	_mat.set_shader_parameter("foam_noise", foam)
	_mat.set_shader_parameter("light", 0.9)
	_mat.render_priority = 1
	mesh = _amesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 60.0


func set_light(v: float) -> void:
	_mat.set_shader_parameter("light", v)


func update(boat: SailingModel, waves: Waves, travel: Vector2, dt: float) -> void:
	_clock += dt
	_offset += travel
	var fwd := SailingModel.heading_vector(boat.heading)
	var stern_sea := -fwd * STERN + _offset
	var drop := _pts.is_empty()
	if not drop:
		var last: Vector2 = _pts[-1].p
		drop = last.distance_to(stern_sea) > STEP_M or _clock - _last_drop > STEP_S
	if drop:
		var strength := smoothstep(0.4, 3.2, boat.speed)
		_pts.append({"p": stern_sea, "t": _clock, "s": strength, "spread": clampf(boat.speed * 0.36, 0.05, 1.4)})
		_last_drop = _clock
		while not _pts.is_empty() and _clock - float(_pts[0].t) > MAX_AGE:
			_pts.pop_front()
		_rebuild()
	_mat.set_shader_parameter("now", _clock)
	_mat.set_shader_parameter("shift", Vector2(_offset - _anchor))
	_mat.set_shader_parameter("wave_a", waves.uniforms_a())
	_mat.set_shader_parameter("wave_b", waves.uniforms_b())


func _rebuild() -> void:
	_amesh.clear_surfaces()
	var n := _pts.size()
	if n < 2:
		return
	_anchor = _offset
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var norms := PackedVector3Array()
	var inds := PackedInt32Array()
	for i in n:
		var p: Vector2 = _pts[i].p
		var a: Vector2 = _pts[maxi(i - 1, 0)].p
		var b: Vector2 = _pts[mini(i + 1, n - 1)].p
		var d := (b - a)
		if d.length() < 0.001:
			d = Vector2(0, 1)
		d = d.normalized()
		var side := Vector2(-d.y, d.x)
		var c := p - _anchor
		var s: float = _pts[i].s
		var fade_head := clampf(float(n - 1 - i) / 2.0, 0.0, 1.0)
		for k in ACROSS:
			var e := -1.0 + 2.0 * float(k) / float(ACROSS - 1)
			verts.append(Vector3(c.x, 0.0, c.y))
			uvs.append(Vector2(e, _pts[i].t))
			uv2s.append(Vector2(s * fade_head, _pts[i].spread))
			norms.append(Vector3(side.x, 0.0, side.y))
	for i in n - 1:
		for j in ACROSS - 1:
			var k := i * ACROSS + j
			var k2 := k + ACROSS
			inds.append_array([k, k + 1, k2, k2, k + 1, k2 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = inds
	_amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_amesh.surface_set_material(0, _mat)
	_amesh.custom_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 6, 60))
	_mat.set_shader_parameter("anchor_mod", _anchor.posmod(9.0))
	_mat.set_shader_parameter("shift", Vector2.ZERO)
