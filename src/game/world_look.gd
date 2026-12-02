class_name WorldLook
extends RefCounted
## The shared look of every diorama: studio sky (also the reflections),
## warm sun with two-split shadows, AgX tonemap, soft glow, and a gentle
## depth-of-field band for the miniature feel when the whole piece is in view.


static var _voxel_mat: ShaderMaterial


## The one material every voxel model shares (so cached meshes stay valid).
static func voxel_material() -> ShaderMaterial:
	if _voxel_mat == null:
		_voxel_mat = ShaderMaterial.new()
		_voxel_mat.shader = load("res://src/voxel/voxel_model.gdshader")
	return _voxel_mat


static var _poly_mat: ShaderMaterial


## The material of conventionally modelled geometry (Hybrid / Traditional).
static func poly_material() -> ShaderMaterial:
	if _poly_mat == null:
		_poly_mat = ShaderMaterial.new()
		_poly_mat.shader = load("res://src/art/poly_model.gdshader")
	return _poly_mat


static func setup(parent: Node) -> DirectionalLight3D:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.52, 0.8)
	sky_mat.sky_horizon_color = Color(0.76, 0.84, 0.9)
	sky_mat.ground_horizon_color = Color(0.87, 0.86, 0.82)
	sky_mat.ground_bottom_color = Color(0.72, 0.73, 0.72)
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.03
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.35
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.2
	parent.add_child(sun)
	return sun


static func make_dof(camera: Camera3D) -> CameraAttributesPractical:
	var dof := CameraAttributesPractical.new()
	dof.dof_blur_amount = 0.05
	camera.attributes = dof
	return dof


## Per frame: DOF band around the focus when far out, shadow range by zoom.
static func update_view(camera: OrbitCamera, dof: CameraAttributesPractical, sun: DirectionalLight3D) -> void:
	var far := camera.closeness() < 0.5
	dof.dof_blur_far_enabled = far
	dof.dof_blur_near_enabled = far
	dof.dof_blur_far_distance = camera.dist + 14.0
	dof.dof_blur_far_transition = 30.0
	dof.dof_blur_near_distance = maxf(camera.dist - 22.0, 1.0)
	dof.dof_blur_near_transition = 18.0
	sun.directional_shadow_max_distance = clampf(camera.dist + 45.0, 50.0, 170.0)


static func stats_text() -> String:
	return "%d fps  %.2f ms  draw calls %d  primitives %d" % [
		Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
