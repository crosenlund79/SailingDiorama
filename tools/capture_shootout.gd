extends SceneTree
## Mission 002.1 art-shootout capture (development tool, not shipped):
## the four comparison presets in each art mode, plus measurements.
## xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 -s tools/capture_shootout.gd -- --out=/tmp/shots [--perf]

var out := "/tmp/shots"
var perf := false
var only_sailing := false
var game: Game
var rows: Array[String] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--perf":
			perf = true
		elif a == "--sailing-only":
			only_sailing = true
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _measure(label: String, frames: int) -> void:
	var t0 := Time.get_ticks_usec()
	var gpu := 0.0
	var rid := root.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for i in frames:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / frames
	var line := "PERF %-34s frame %6.1f ms  render %6.1f ms  draws %3d  prims %7d  vmem %6.1f MB  buffers %6.1f MB" % [label, ms, gpu / frames,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0]
	print(line)
	rows.append(line)


func _run() -> void:
	game = load("res://src/game/game.tscn").instantiate()
	root.add_child(game)
	await _wait(60)
	# Build every mode first (measured), so the shots are back to back.
	for m in [0, 2, 1]:
		await game.set_art_mode(m)
		await _wait(2)
	if only_sailing:
		await _sailing()
		quit(0)
		return
	game.show_view(1)
	for i in 600:
		await process_frame
		if game.current is HarbourScene and not game._busy:
			break
	await _wait(60)
	var h := game.current as HarbourScene
	# Captain ashore by the harbourmaster's door for the close-up.
	h.captain.reparent(h, false)
	h.aboard = false
	h._refresh_ui()
	h.captain.position = Vector3(-7.4, HarbourLayout.LAND_Y, -4.4)
	h.captain.facing = 200.0
	for m in 3:
		await game.set_art_mode(m)
		await _wait(3)
		for v in [1, 2, 3]:
			h.apply_view(v)
			await _wait(4)
			await _shot("v%d_m%d" % [v, m])
		if perf:
			h.apply_view(1)
			await _wait(4)
			await _measure("harbour overview - %s" % ArtStyle.NAMES[m], 30)
	await _sailing()
	print("BUILD ", ArtStyle.build_ms)
	quit(0)


func _sailing() -> void:
	game.show_view(4)
	for i in 600:
		await process_frame
		if game.current is SeaScene and not game._busy:
			break
	await _wait(120)
	var sea := game.current as SeaScene
	for m in 3:
		await game.set_art_mode(m)
		sea.apply_view(4)
		await _wait(4)
		await _shot("v4_m%d" % m)
		if perf:
			await _measure("sailing - %s" % ArtStyle.NAMES[m], 30)
