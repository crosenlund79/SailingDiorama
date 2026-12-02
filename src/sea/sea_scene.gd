class_name SeaScene
extends Node3D
## The open-sea diorama (Mission 001, "The Little Ocean"). Composes ocean,
## yacht, wake, light, camera, HUD and sound and runs the per-frame loop:
## input -> sailing model -> sea offset & waves -> sail pose & boat motion ->
## visuals. The yacht stays at the origin; the sea moves past her.
## Mission 002: Saltmere Harbour lies at a fixed spot in the sea; its islet
## and breakwater slide into the square as she nears it, and close enough
## the Captain can make landfall (emits `landfall_requested`).

signal landfall_requested

const HARBOUR_SEA := Vector2(-185.0, -135.0)   ## harbour entrance, sea coordinates (m)
const LANDFALL_RANGE := 26.0
const LANDMARK_SHOW := 60.0

## Set by Game before adding the scene: start just outside the harbour.
var start_near_harbour := false
var wind_from := 40.0
var wind_kn := 12.0
var sea_pos := Vector2.ZERO                    ## where the yacht is in the sea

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
var _landmark: MeshInstance3D
var captain: Captain
var _fast_travel_t := -10.0
var _clock := 0.0
var _requested := false


func _ready() -> void:
	setup_input()
	var voxel_mat := WorldLook.voxel_material()

	sun = WorldLook.setup(self)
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
	captain = Captain.new()
	captain.name = "Captain"
	yacht.add_child(captain)
	captain.build(voxel_mat)
	captain.position = Vector3(0.0, 0.62, 4.0)
	_landmark = MeshInstance3D.new()
	_landmark.name = "Landmark"
	_landmark.mesh = SeaLandmark.for_mode(ArtStyle.mode)
	_landmark.extra_cull_margin = 40.0
	add_child(_landmark)

	camera = OrbitCamera.new()
	camera.name = "Camera"
	camera.water_height = waves.height
	add_child(camera)
	# Miniature look: a gentle depth-of-field band around the yacht when the
	# whole diorama is in view (post-process, so it includes the water).
	_dof = WorldLook.make_dof(camera)

	hud = Hud.new()
	add_child(hud)
	hud.landfall_pressed.connect(_try_landfall)
	ambience = Ambience.new()
	add_child(ambience)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 13)
	_stats.position = Vector2(20, 44)
	_stats.visible = false
	hud.add_child(_stats)

	# Start under way on a beam reach, sails drawing: out at sea heading for
	# the harbour, or just leaving it after casting off.
	model.wind.base_from_deg = wind_from
	model.wind.base_kn = wind_kn
	if start_near_harbour:
		sea_pos = HARBOUR_SEA + Vector2(16.0, 22.0)
		model.heading = 125.0
		model.speed = 3.0 * SailingModel.KN
		model.sheet = 0.4
	else:
		model.heading = 312.0
		model.speed = 5.2 * SailingModel.KN
		model.sheet = 0.36
	waves.set_direction_now(model.wind.base_from_deg)
	# Pre-roll 25 s so the first frame already shows a settled wake behind her.
	var keep := sea_pos
	for i in 1500:
		_simulate(1.0 / 60.0)
	sea_pos = keep


static func setup_input() -> void:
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
		KEY_L:
			_try_landfall()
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
	_clock += dt
	if ArtStyle.mode != _art:
		apply_art(ArtStyle.mode)
	_simulate(dt)
	hud.update(model, dt)
	var to_h := HARBOUR_SEA - sea_pos
	hud.set_harbour(to_h.length(), SailingModel.bearing_of(to_h), to_h.length() < LANDFALL_RANGE)
	ambience.set_levels(model, pose, waves.sea)
	WorldLook.update_view(camera, _dof, sun)
	if _stats.visible:
		_stats.text = WorldLook.stats_text()


var _art := ArtStyle.mode


## Show the sea diorama in another art mode (yacht, Captain, landmark,
## plinth); the water, light, camera and gameplay stay as they are.
func apply_art(m: int) -> void:
	_art = m
	yacht.apply_mode(m)
	captain.apply_mode(m)
	ocean.apply_mode(m)
	_landmark.mesh = SeaLandmark.for_mode(m)


## Comparison preset 4 (M002.1): the yacht underway from her starboard bow
## quarter, at the same angle relative to the boat whatever her heading.
func apply_view(n: int) -> void:
	if n == 4:
		camera.set_view(fposmod(120.0 - model.heading, 360.0), 9.0, 20.0, null)


func harbour_distance() -> float:
	return (HARBOUR_SEA - sea_pos).length()


## Close enough: make landfall. Far away: say where the harbour is; a second
## press within 3 s is a prototype shortcut that sails her straight in.
func _try_landfall() -> void:
	if _requested:
		return
	if harbour_distance() < LANDFALL_RANGE or _clock - _fast_travel_t < 3.0:
		_requested = true
		model.sails_wanted = false
		hud.message("Making landfall - Saltmere Harbour")
		landfall_requested.emit()
	else:
		_fast_travel_t = _clock
		hud.message("Saltmere is %d m away, bearing %03d°. Sail closer, or press L again to skip ahead." % [
			int(harbour_distance()), int(SailingModel.bearing_of(HARBOUR_SEA - sea_pos))])


func _simulate(dt: float) -> void:
	model.step(dt)
	var travel := model.velocity() * dt
	sea_pos += travel
	waves.step(dt, travel, model.wind.from_deg, model.wind.speed_kn)
	pose.step(model, dt)
	motion.step(model, waves, dt)
	yacht.update_pose(model, pose, motion)
	ocean.update(waves, travel, dt, model)
	wake.update(model, waves, travel, dt)
	if _landmark != null:
		var rel := HARBOUR_SEA - sea_pos
		_landmark.visible = rel.length() < LANDMARK_SHOW
		_landmark.position = Vector3(rel.x, 0.0, rel.y)
