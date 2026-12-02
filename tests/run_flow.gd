extends SceneTree
## Headless check of the Mission 002 harbour loop, driven the way a player
## would: sail -> make landfall -> harbour loads with the yacht moored and the
## Captain aboard -> click the quay (disembark + walk) -> visit places ->
## sit at the cafe -> board via the gangway -> cast off -> back at sea.
##   godot --headless --path . --fixed-fps 60 -s tests/run_flow.gd

var _fails := 0
var _count := 0
var game: Game


func _check(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_fails += 1
		printerr("FAIL: ", what)
	else:
		print("ok   ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await process_frame
	return false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	game = load("res://src/game/game.tscn").instantiate()
	root.add_child(game)
	await _frames(70)
	var sea := game.current as SeaScene
	_check(sea != null, "game starts at sea")
	_check(sea.harbour_distance() > SeaScene.LANDFALL_RANGE, "starts out of landfall range (%.0f m)" % sea.harbour_distance())
	# Out of range: first L explains, second L (prototype shortcut) makes landfall.
	sea._try_landfall()
	_check(game.current == sea, "first L far away only gives directions")
	sea._try_landfall()
	var t0 := Time.get_ticks_msec()
	var ok := await _until(func() -> bool: return game.current is HarbourScene, 600)
	_check(ok, "transition to the harbour")
	var h := game.current as HarbourScene
	await _frames(120)
	print("harbour scene build %.0f ms (first visit), transition %d ms" % [h.build_ms, Time.get_ticks_msec() - t0])
	_check(h.yacht.global_position.distance_to(HarbourLayout.BERTH) < 0.5, "yacht moored at her berth")
	_check(h.aboard and h.captain.get_parent() == h.yacht, "Captain arrives aboard")

	# Art shootout (M002.1): every mode builds and swaps in place.
	for m in [ArtStyle.Mode.VOXEL, ArtStyle.Mode.TRADITIONAL, ArtStyle.Mode.HYBRID]:
		var t1 := Time.get_ticks_msec()
		await game.set_art_mode(m)
		await _frames(2)
		var shown := 0
		for k in h._art_nodes:
			if (h._art_nodes[k] as Node3D).visible:
				shown += 1
		_check(ArtStyle.mode == m and h._art == m and h.yacht.mode == m and h.captain.mode == m and shown == 1,
			"art mode %s shown (%d ms)" % [ArtStyle.NAMES[m], Time.get_ticks_msec() - t1])
	game.show_view(2)
	await _frames(2)
	_check(h.camera.pinned_focus != null and absf(h.camera.yaw - 90.0) < 0.1, "view 2 (yacht side) preset applied")

	# Click on the quay near the chandlery: disembark and walk there.
	var target := Vector3(10.0, HarbourLayout.LAND_Y, -4.6)
	_check(h.click_ground(target), "click on the quay accepted")
	ok = await _until(func() -> bool: return not h.aboard and not h.captain.is_busy() and h._pending == "", 2400)
	_check(ok and h.captain.get_parent() == h, "Captain went ashore over the gangway")
	_check(h.captain.global_position.distance_to(target) < 0.35, "reached the clicked spot (%.2f m off)" % h.captain.global_position.distance_to(target))

	# Invalid clicks fail gracefully.
	_check(not h.click_ground(Vector3(0.0, 0.0, 15.0)), "click on open water refused")
	_check(not h.click_ground(Vector3(-6.0, HarbourLayout.LAND_Y, -8.0)), "click inside a building refused")

	# Picking from the camera: a ray at the harbourmaster's door hits it.
	var cam := h.camera
	var door := Vector3(-6.25, 2.5, -5.6)
	var scr := cam.unproject_position(door)
	var it := h.pick_interactable(cam.project_ray_origin(scr), cam.project_ray_normal(scr))
	_check(not it.is_empty() and it.id == "harbourmaster", "mouse ray picks the harbourmaster (%s)" % str(it.get("id", "none")))

	# Visit the harbourmaster: walk there, panel opens.
	h._use(h._find("harbourmaster"))
	ok = await _until(func() -> bool: return h.hud.is_panel_open(), 2400)
	_check(ok, "harbourmaster panel opens on arrival")
	_check(h.captain.global_position.distance_to(Vector3(-6.25, 1.4, -4.85)) < 0.4, "Captain stands at the harbourmaster's door")
	h.hud.close_panel()

	# Cafe: sits down and the panel opens.
	h._use(h._find("cafe"))
	ok = await _until(func() -> bool: return h.captain.state == Captain.State.SIT, 2400)
	_check(ok and h.hud.is_panel_open(), "Captain sits at the cafe")
	h.hud.close_panel()

	# Board via the gangway.
	h._use(h._find("gangway"))
	ok = await _until(func() -> bool: return h.aboard and not h.captain.is_busy(), 3600)
	_check(ok and h.captain.get_parent() == h.yacht, "boarded the yacht")
	_check(h.captain.position.distance_to(HarbourScene.ABOARD_PATH[-1]) < 0.3, "Captain in the cockpit")

	# Helm: cast off -> back at sea, near the harbour.
	h._use(h._find("helm"))
	ok = await _until(func() -> bool: return h.hud.is_panel_open(), 600)
	_check(ok, "helm panel opens")
	h.cast_off_requested.emit()
	ok = await _until(func() -> bool: return game.current is SeaScene, 600)
	await _frames(30)
	var sea2 := game.current as SeaScene
	_check(ok and sea2 != null and sea2.harbour_distance() < 40.0, "cast off: back at sea just outside the harbour")
	_check(sea2.yacht.mode == ArtStyle.mode, "sea scene opens in the current art mode")
	await game.set_art_mode(ArtStyle.Mode.TRADITIONAL)
	await _frames(2)
	_check(sea2.yacht.mode == ArtStyle.Mode.TRADITIONAL and sea2.captain.mode == ArtStyle.Mode.TRADITIONAL, "sea scene switches art mode in place")
	game.show_view(4)
	await _frames(2)
	_check(game.current == sea2, "view 4 (sailing) stays at sea")
	print("%d checks, %d failed" % [_count, _fails])
	quit(1 if _fails > 0 else 0)
