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


## The art-directed look (after M002.1): a warm, low late-afternoon sun with
## soft-edged shadows against a cool sky fill, a warm studio backdrop around
## the diorama, gentle ambient occlusion to seat objects on their surfaces,
## restrained glow on sun glints, slightly richer colour and a soft vignette.
static func setup(parent: Node) -> DirectionalLight3D:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.34, 0.54, 0.8)
	sky_mat.sky_horizon_color = Color(0.9, 0.86, 0.78)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_horizon_color = Color(0.9, 0.85, 0.77)
	sky_mat.ground_bottom_color = Color(0.58, 0.55, 0.52)
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 24.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.6, 0.7, 0.86)
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.5
	env.ssao_power = 1.3
	env.ssao_detail = 0.5
	env.ssao_light_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-31.0, -46.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.74)
	sun.light_energy = 1.7
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.35
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.6
	parent.add_child(sun)
	_vignette(parent)
	return sun


## A soft photographic vignette over the 3D view (under the HUD).
static func _vignette(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	parent.add_child(layer)
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.04, 0.03, 0.0))
	g.set_color(1, Color(0.05, 0.04, 0.03, 0.42))
	g.add_point(0.62, Color(0.05, 0.04, 0.03, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.08, 1.08)
	tex.width = 256
	tex.height = 256
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)


static func make_dof(camera: Camera3D) -> CameraAttributesPractical:
	var dof := CameraAttributesPractical.new()
	dof.dof_blur_amount = 0.065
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
