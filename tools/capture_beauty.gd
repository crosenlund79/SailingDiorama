extends SceneTree
## Showcase shots of the Traditional 3D direction (development tool):
## xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 -s tools/capture_beauty.gd -- --out=/tmp/shots

var out := "/tmp/shots"
var game: Game


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot ", name)


func _run() -> void:
	ArtStyle.mode = ArtStyle.Mode.TRADITIONAL
	game = load("res://src/game/game.tscn").instantiate()
	root.add_child(game)
	await _wait(200)
	var sea := game.current as SeaScene
	sea.camera.reset_view()
	sea.camera.set_view(sea.camera.DEFAULT_YAW, sea.camera.DEFAULT_PITCH, sea.camera.DEFAULT_DIST, null)
	await _wait(10)
	await _shot("b1_sailing_default")
	sea.camera.set_view(fposmod(118.0 - sea.model.heading, 360.0), 5.0, 15.0, null)
	await _wait(8)
	await _shot("b2_yacht_beauty")
	sea.camera.set_view(fposmod(205.0 - sea.model.heading, 360.0), 16.0, 34.0, null)
	await _wait(8)
	await _shot("b3_sailing_quarter")
	game.show_view(1)
	for i in 600:
		await process_frame
		if game.current is HarbourScene and not game._busy:
			break
	await _wait(60)
	var h := game.current as HarbourScene
	h.captain.reparent(h, false)
	h.aboard = false
	h._refresh_ui()
	h.captain.position = Vector3(2.7, HarbourLayout.PONTOON_Y, 5.6)
	h.captain.facing = -90.0
	h.hud.message("", 0.0)
	h.camera.set_view(22.0, 32.0, 60.0, null)
	await _wait(10)
	await _shot("b4_harbour_overview")
	h.camera.set_view(28.0, 9.0, 25.0, Vector3(2.5, 2.8, 1.0))
	await _wait(8)
	await _shot("b5_harbour_hero")
	h.camera.set_view(-20.0, 16.0, 17.0, Vector3(-10.0, 2.6, -5.5))
	await _wait(8)
	await _shot("b6_quay_closeup")
	h.camera.set_view(95.0, 4.0, 15.0, Vector3(6.0, 1.6, 6.2))
	await _wait(8)
	await _shot("b7_yacht_moored")
	quit(0)
