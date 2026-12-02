extends Node3D
## Mission 001 - The Little Ocean. Composes the diorama (ocean, yacht, wake,
## light, camera, HUD, sound) and runs the per-frame loop:
## input -> sailing model -> sea offset & waves -> sail pose & boat motion ->
## visuals. The yacht stays at the origin; the sea moves past her.

var model := SailingModel.new()
var pose := SailPose.new()
var motion := BoatMotion.new()
var waves := Waves.new()

var ocean: OceanDiorama
var yacht: Yacht
var wake: WakeTrail
var camera: OrbitCamera
var hud: Hud
var ambience: Ambience
var sun: DirectionalLight3D
var _dof: CameraAttributesPractical
var _stats: Label
var _sheet_hold := 0.0


func _ready() -> void:
	_setup_input()
	var voxel_mat := ShaderMaterial.new()
	voxel_mat.shader = load("res://src/voxel/voxel_model.gdshader")

	_setup_world()
	ocean = OceanDiorama.new()
	ocean.name = "Ocean"
	add_child(ocean)
	ocean.build(voxel_mat)
	yacht = Yacht.new()
	yacht.name = "Yacht"
	add_child(yacht)
	yacht.build(voxel_mat)
	wake = WakeTrail.new()
	wake.name = "Wake"
	add_child(wake)
	wake.setup(ocean.foam_tex)

	camera = OrbitCamera.new()
	camera.name = "Camera"
	camera.water_height = waves.height
	add_child(camera)
	# Miniature look: a gentle depth-of-field band around the yacht when the
	# whole diorama is in view (post-process, so it includes the water).
	_dof = CameraAttributesPractical.new()
	_dof.dof_blur_amount = 0.05
	camera.attributes = _dof

	hud = Hud.new()
	add_child(hud)
	ambience = Ambience.new()
	add_child(ambience)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 13)
	_stats.position = Vector2(20, 44)
	_stats.visible = false
	hud.add_child(_stats)

	# Start under way on a starboard beam reach, sails drawing.
	model.wind.base_from_deg = 40.0
	model.wind.base_kn = 12.0
	model.heading = 312.0
	model.speed = 5.2 * SailingModel.KN
	model.sheet = 0.36
	waves.set_direction_now(model.wind.base_from_deg)
	for i in 240:
		_simulate(1.0 / 60.0)


func _setup_input() -> void:
	var map := {
		"steer_left": [KEY_A, KEY_LEFT], "steer_right": [KEY_D, KEY_RIGHT],
		"trim_in": [KEY_W, KEY_UP], "trim_out": [KEY_S, KEY_DOWN],
		"cam_left": [KEY_Q], "cam_right": [KEY_E],
		"cam_up": [KEY_R, KEY_PAGEUP], "cam_down": [KEY_V, KEY_PAGEDOWN],
		"cam_in": [KEY_EQUAL, KEY_KP_ADD], "cam_out": [KEY_MINUS, KEY_KP_SUBTRACT],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in map[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _setup_world() -> void:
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
	add_child(we)

	sun = DirectionalLight3D.new()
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
	add_child(sun)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_T:
			hud.message("Ready about... Lee-ho!" if model.tack() else "Tack from close-hauled or a reach")
		KEY_J:
			hud.message("Stand by to jibe... Jibe-ho!" if model.jibe() else "Jibe from a broad reach or a run")
		KEY_SPACE:
			if absf(model.twa) < 90.0:
				hud.message("Ready about... Lee-ho!" if model.tack() else "")
			else:
				hud.message("Stand by to jibe... Jibe-ho!" if model.jibe() else "")
		KEY_M:
			if not model.anchored:
				model.engine_on = not model.engine_on
				hud.message("Engine on - motor-sailing" if model.engine_on and model.sails_wanted else ("Engine on" if model.engine_on else "Engine off"))
		KEY_F:
			if not model.anchored:
				model.sails_wanted = not model.sails_wanted
				hud.message("Hoisting sails" if model.sails_wanted else "Furling sails")
		KEY_X:
			model.set_anchor(not model.anchored)
			hud.message("Anchor down - lying head to wind" if model.anchored else "Anchor up - making sail")
		KEY_H:
			hud.toggle_help()
		KEY_F3:
			_stats.visible = not _stats.visible
		KEY_BRACKETLEFT:
			model.wind.base_kn = clampf(model.wind.base_kn - 2.0, 2.0, 26.0)
			hud.message("Wind %d kn" % int(model.wind.base_kn))
		KEY_BRACKETRIGHT:
			model.wind.base_kn = clampf(model.wind.base_kn + 2.0, 2.0, 26.0)
			hud.message("Wind %d kn" % int(model.wind.base_kn))
		KEY_COMMA:
			model.wind.base_from_deg = fposmod(model.wind.base_from_deg - 15.0, 360.0)
		KEY_PERIOD:
			model.wind.base_from_deg = fposmod(model.wind.base_from_deg + 15.0, 360.0)
		KEY_F11:
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			get_tree().quit()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	model.helm = Input.get_axis("steer_left", "steer_right")
	var trim := Input.get_axis("trim_in", "trim_out")
	if trim != 0.0:
		model.sheet = clampf(model.sheet + trim * SailingModel.SHEET_RATE * dt, 0.0, 1.0)
	_simulate(dt)
	hud.update(model, dt)
	ambience.set_levels(model, pose, waves.sea)
	var c := camera.closeness()
	var far := c < 0.5
	_dof.dof_blur_far_enabled = far
	_dof.dof_blur_near_enabled = far
	_dof.dof_blur_far_distance = camera.dist + 14.0
	_dof.dof_blur_far_transition = 30.0
	_dof.dof_blur_near_distance = maxf(camera.dist - 22.0, 1.0)
	_dof.dof_blur_near_transition = 18.0
	sun.directional_shadow_max_distance = clampf(camera.dist + 45.0, 50.0, 170.0)
	if _stats.visible:
		_stats.text = "%d fps  %.2f ms  draw calls %d  primitives %d  objects %d" % [
			Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]


func _simulate(dt: float) -> void:
	model.step(dt)
	var travel := model.velocity() * dt
	waves.step(dt, travel, model.wind.from_deg, model.wind.speed_kn)
	pose.step(model, dt)
	motion.step(model, waves, dt)
	yacht.update_pose(model, pose, motion)
	ocean.update(waves, travel, dt, model)
	wake.update(model, waves, travel, dt)
