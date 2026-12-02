extends SceneTree
## Mission 002 screenshots (development tool, not shipped):
## xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 -s tools/capture_harbour.gd -- --out=/tmp/shots [--perf]

var out := "/tmp/shots"
var perf := false
var game: Game


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--perf":
			perf = true
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _view(cam: OrbitCamera, yaw: float, pitch: float, dist: float) -> void:
	cam._yaw_t = yaw
	cam._pitch_t = pitch
	cam._dist_t = dist
	cam.yaw = yaw
	cam.pitch = pitch
	cam.dist = dist


func _measure(label: String, frames: int) -> void:
	var t0 := Time.get_ticks_usec()
	var gpu := 0.0
	var rid := root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in frames:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("PERF %-22s frame %6.1f ms  render-gpu %6.1f ms  draws %d  prims %d" % [label, ms, gpu / frames,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _run() -> void:
	game = load("res://src/game/game.tscn").instantiate()
	root.add_child(game)
	await _wait(60)
	# Approaching Saltmere: the islet, lighthouse and breakwater in the square.
	var sea := game.current as SeaScene
	sea.sea_pos = SeaScene.HARBOUR_SEA + Vector2(20.0, 12.0)
	sea.model.heading = 300.0
	await _wait(40)
	_view(sea.camera, 70.0, 30.0, 88.0)
	await _wait(20)
	await _shot("m2_01_sea_approach")
	if perf:
		await _measure("sea default view", 40)
	sea._try_landfall()
	for i in 600:
		await process_frame
		if game.current is HarbourScene:
			break
	await _wait(120)
	var h := game.current as HarbourScene
	print("harbour build %.0f ms" % h.build_ms)
	await _shot("m2_02_harbour_overview")
	if perf:
		await _measure("harbour default view", 40)
	# The yacht moored, from the water side.
	_view(h.camera, -35.0, 20.0, 30.0)
	await _wait(30)
	await _shot("m2_03_yacht_moored")
	# Captain ashore on the quay, walking.
	h.captain.reparent(h, false)
	h.aboard = false
	h._refresh_ui()
	h.captain.position = Vector3(2.7, HarbourLayout.LAND_Y, -6.0)
	h._walk_to(Vector3(-4.0, HarbourLayout.LAND_Y, -4.6), "", null, true)
	_view(h.camera, 30.0, 26.0, 18.0)
	await _wait(50)
	await _shot("m2_04_captain_on_quay")
	# On the pontoon by the yacht.
	h.captain.stop()
	h.captain.position = Vector3(2.7, HarbourLayout.PONTOON_Y, 5.0)
	h.captain.facing = 180.0
	h._walk_to(Vector3(2.7, HarbourLayout.PONTOON_Y, 9.0), "", null)
	_view(h.camera, 300.0, 24.0, 16.0)
	await _wait(40)
	await _shot("m2_05_captain_on_pontoon")
	# Harbourmaster interaction.
	h.captain.stop()
	h.captain.position = Vector3(-6.25, HarbourLayout.LAND_Y, -4.85)
	h.captain.facing = 0.0
	h._harbourmaster()
	_view(h.camera, 15.0, 30.0, 26.0)
	await _wait(30)
	await _shot("m2_06_harbourmaster")
	h.hud.close_panel()
	# Cafe: seated with a coffee.
	h._cafe()
	h._show_cup(true)
	_view(h.camera, -25.0, 18.0, 14.0)
	await _wait(60)
	await _shot("m2_07_cafe")
	h.hud.close_panel()
	h._cafe()
	h._show_cup(true)
	_view(h.camera, 282.0, 12.0, 19.0)
	await _wait(40)
	await _shot("m2_07b_cafe_watching_harbour")
	h.hud.close_panel()
	# Hover feedback over the chandlery from the default view.
	_view(h.camera, 16.0, 37.0, 66.0)
	await _wait(20)
	var scr := h.camera.unproject_position(Vector3(8.75, 3.2, -5.6))
	h._update_hover(scr)
	await _wait(5)
	await _shot("m2_08_hover_chandlery")
	quit(0)
