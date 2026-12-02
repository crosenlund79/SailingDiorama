extends SceneTree
## Screenshot + performance capture (development tool, not shipped).
## xvfb-run godot --path . --rendering-driver vulkan -s tools/capture.gd -- --out=/tmp/shots [--perf]
## Shots: several camera angles after sailing for a while. --perf also logs
## frame times and render stats per view and with components toggled off.

var out := "/tmp/shots"
var perf := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--perf":
			perf = true
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _view(main: Node, yaw: float, pitch: float, dist: float) -> void:
	var cam: OrbitCamera = main.camera
	cam._yaw_t = yaw
	cam._pitch_t = pitch
	cam._dist_t = dist
	cam.yaw = yaw
	cam.pitch = pitch
	cam.dist = dist


func _measure(label: String, frames: int) -> void:
	var t0 := Time.get_ticks_usec()
	var cpu := 0.0
	var gpu := 0.0
	var proc := 0.0
	var rid := root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in frames:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	print("PERF %-24s frame %6.1f ms (%4.1f fps)  scripts %4.2f ms  render-cpu %4.2f ms  render-gpu %6.1f ms  draws %d  prims %d" % [
		label, ms, 1000.0 / ms, proc / frames, cpu / frames, gpu / frames,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _run() -> void:
	var t0 := Time.get_ticks_usec()
	var main: Node = load("res://src/sea/sea_scene.tscn").instantiate()
	root.add_child(main)
	await process_frame
	print("startup (scene build) %.0f ms; yacht build %.0f ms, %d voxel faces" % [
		(Time.get_ticks_usec() - t0) / 1000.0, main.yacht.build_ms, main.yacht.voxel_faces])
	var hull: MeshInstance3D = main.yacht.get_node("Hull")
	print("hull mesh vertices: %d" % hull.mesh.surface_get_array_len(0))
	await _wait(90)
	_view(main, 38.0, 31.0, 92.0)
	await _wait(30)
	await _shot("01_default_view")
	if perf:
		await _measure("default view", 60)
	_view(main, 140.0, 22.0, 40.0)
	await _wait(20)
	await _shot("02_three_quarter")
	_view(main, 200.0, 4.0, 16.0)
	await _wait(20)
	await _shot("03_deck_level_sails")
	if perf:
		await _measure("deck level (close)", 60)
	_view(main, 300.0, 12.0, 22.0)
	await _wait(20)
	await _shot("04_low_quarter")
	_view(main, 90.0, 70.0, 70.0)
	await _wait(20)
	await _shot("05_top_down")
	_view(main, 250.0, 9.0, 60.0)
	await _wait(20)
	await _shot("06_side_walls")
	# Tack and capture mid-manoeuvre.
	main.model.sheet = 0.08
	main.model.heading = 350.0
	await _wait(100)
	main.model.tack()
	_view(main, 120.0, 14.0, 26.0)
	await _wait(150)
	await _shot("07_tacking")
	await _wait(180)
	await _shot("08_after_tack")
	# Motoring with sails furled, then at anchor.
	main.model.engine_on = true
	main.model.sails_wanted = false
	_view(main, 60.0, 18.0, 30.0)
	await _wait(200)
	await _shot("09_motoring_furled")
	main.model.set_anchor(true)
	_view(main, 210.0, 25.0, 34.0)
	await _wait(260)
	await _shot("10_at_anchor")
	main.model.set_anchor(false)
	main.model.engine_on = false
	await _wait(120)
	if perf:
		_view(main, 38.0, 31.0, 92.0)
		await _wait(30)
		await _measure("baseline", 60)
		var ocean: Node3D = main.ocean
		ocean.get_node("Surface").visible = false
		await _wait(5)
		await _measure("without water surface", 60)
		ocean.get_node("Surface").visible = true
		main.sun.shadow_enabled = false
		await _wait(5)
		await _measure("without sun shadows", 60)
		main.sun.shadow_enabled = true
		main.yacht.visible = false
		await _wait(5)
		await _measure("without yacht", 60)
		main.yacht.visible = true
		main.set_process(false)
		main._dof.dof_blur_far_enabled = false
		main._dof.dof_blur_near_enabled = false
		await _wait(5)
		await _measure("without depth of field", 60)
		main.set_process(true)
	quit(0)
