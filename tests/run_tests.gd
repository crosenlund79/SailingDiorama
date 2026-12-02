extends SceneTree
## Minimal headless checks of the sailing logic (no framework; Mission 001 is
## a visual pilot - see docs/PROJECT_BRIEF.md). Run:
##   godot --headless --path . -s tests/run_tests.gd

var _fails := 0
var _count := 0


func _check(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_fails += 1
		printerr("FAIL: ", what)


func _sail(m: SailingModel, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		m.step(1.0 / 60.0)
		t += 1.0 / 60.0


func _boat(heading: float, wind_from: float = 0.0, kn: float = 12.0) -> SailingModel:
	var m := SailingModel.new()
	m.wind.base_from_deg = wind_from
	m.wind.base_kn = kn
	m.heading = heading
	return m


func _init() -> void:
	# Polar shape and no-go zone.
	_check(SailingModel.polar_kn(12.0, 20.0) == 0.0, "no drive inside the no-go zone")
	_check(SailingModel.polar_kn(12.0, 110.0) > SailingModel.polar_kn(12.0, 50.0), "reaching faster than close-hauled")
	_check(SailingModel.polar_kn(20.0, 90.0) > SailingModel.polar_kn(8.0, 90.0), "more wind, more speed")
	_check(SailingModel.point_of_sail(-90.0) == "Beam reach", "point of sail naming")
	_check(SailingModel.point_of_sail(170.0) == "Running", "running")

	# Beam reach with well-trimmed sheet accelerates to a sensible speed.
	var m := _boat(90.0)
	m.sheet = SailingModel.boom_to_sheet(SailingModel.optimal_boom(70.0))
	_sail(m, 40.0)
	_check(m.speed_kn() > 4.5 and m.speed_kn() < 8.3, "beam reach speed %.2f kn" % m.speed_kn())
	_check(m.twa < 0.0, "wind from port on heading 90 with wind from north")
	_check(m.trim_status() == "Well trimmed", "trim status: %s" % m.trim_status())
	_check(absf(m.awa) < absf(m.twa), "apparent wind moves forward")
	var good := m.speed

	# Eased right out: luffs and slows.
	m.sheet = 1.0
	_sail(m, 30.0)
	_check(m.luff > 0.5 and m.speed < good * 0.7, "eased sheet luffs (%.2f) and slows" % m.luff)

	# Head to wind: stops.
	var irons := _boat(0.0)
	irons.speed = 3.0
	_sail(irons, 40.0)
	_check(irons.speed < 0.8, "in irons the boat stops (%.2f)" % irons.speed)

	# Tack from starboard close-hauled (wind from starboard, twa +45).
	var t := _boat(315.0)
	t.sheet = 0.05
	_sail(t, 30.0)
	var twa_before := t.twa
	_check(t.tack(), "tack accepted when close-hauled")
	_sail(t, 25.0)
	_check(t.manoeuvre == SailingModel.Manoeuvre.NONE, "tack completes")
	_check(signf(t.twa) == -signf(twa_before) and absf(t.twa) > 40.0,
		"tack mirrors the wind angle (%.1f -> %.1f)" % [twa_before, t.twa])
	_check(not t.jibe(), "jibe refused close-hauled")

	# Jibe from a broad reach.
	var j := _boat(160.0)
	j.sheet = 0.9
	_sail(j, 20.0)
	var jb := j.twa
	_check(j.jibe(), "jibe accepted on a broad reach")
	_sail(j, 20.0)
	_check(signf(j.twa) == -signf(jb), "jibe swaps the wind side")

	# Engine drives head to wind.
	var e := _boat(0.0)
	e.engine_on = true
	_sail(e, 40.0)
	_check(e.speed_kn() > 4.5, "motoring into the wind (%.2f kn)" % e.speed_kn())

	# Anchor: stops, furls, lies head to wind.
	var a := _boat(90.0)
	a.speed = 3.0
	a.set_anchor(true)
	_sail(a, 60.0)
	_check(a.speed < 0.1 and a.hoist < 0.01, "anchored, stopped and furled")
	_check(absf(a.twa) < 20.0, "lies head to wind at anchor (twa %.1f)" % a.twa)

	# Heel force: close-hauled presses harder than running.
	var up := _boat(45.0)
	up.sheet = 0.05
	_sail(up, 20.0)
	var dn := _boat(175.0)
	dn.sheet = 1.0
	_sail(dn, 20.0)
	_check(up.heel_force() > dn.heel_force() * 2.0, "heel upwind > downwind")

	# Sail pose: boom to leeward, jibe swings it across.
	var p := SailPose.new()
	var s := _boat(150.0)
	s.sheet = 0.8
	for i in 600:
		s.step(1.0 / 60.0)
		p.step(s, 1.0 / 60.0)
	_check(signf(p.boom) == -signf(s.awa), "boom lies to leeward")
	_check(signf(p.main_fill) == -signf(s.awa), "main bellies to leeward")

	# Waves: CPU height matches the analytic sum and phases stay wrapped.
	var w := Waves.new()
	w.set_direction_now(0.0)
	for i in 2000:
		w.step(1.0 / 60.0, Vector2(0.0, -0.05), 0.0, 12.0)
	var ok := true
	for ph in w.phases:
		ok = ok and ph >= 0.0 and ph <= TAU
	_check(ok, "wave phases stay wrapped")
	_check(absf(w.height(Vector2(3, 4))) < 1.0, "wave height bounded")

	# Voxel mesher: a single voxel has 6 faces; two touching voxels share none.
	var g := VoxelGrid.new(Vector3i(2, 1, 1), 1.0, Vector3.ZERO)
	g.set_v(0, 0, 0, 1, Color.WHITE)
	var b := MeshBuffer.new()
	_check(VoxelMesher.append(g, b) == 6, "one voxel = 6 faces")
	g.set_v(1, 0, 0, 1, Color.WHITE)
	b = MeshBuffer.new()
	_check(VoxelMesher.append(g, b) == 10, "two voxels = 10 faces")

	# Harbour walk grid: quay -> pontoon is reachable, buildings and water are not.
	var lay := HarbourLayout.new()
	_check(lay.is_walkable(0.0, -6.0) and lay.is_walkable(2.7, 6.0), "quay and pontoon are walkable")
	_check(not lay.is_walkable(-6.0, -8.0) and not lay.is_walkable(0.0, 10.0), "buildings and open water are not")
	var path := lay.find_path(Vector3(-15.0, 1.4, -4.0), HarbourLayout.GANGWAY_SHORE)
	_check(path.size() >= 2 and path[-1].distance_to(HarbourLayout.GANGWAY_SHORE) < 0.2, "path from the cafe to the gangway")
	var on_grid := true
	for i in range(1, path.size()):
		on_grid = on_grid and lay.line_clear(Vector2(path[i - 1].x, path[i - 1].z), Vector2(path[i].x, path[i].z))
	_check(on_grid, "every path segment stays on walkable ground")
	_check(absf(HarbourLayout.surface_y(2.7, -1.2) - lerpf(1.4, 0.5, 0.5)) < 0.01, "ramp height halfway down")
	_check(lay.find_path(Vector3(0, 1.4, -6), Vector3(0, 0, 10)).is_empty(), "no path into the water")

	print("%d checks, %d failed" % [_count, _fails])
	quit(1 if _fails > 0 else 0)
