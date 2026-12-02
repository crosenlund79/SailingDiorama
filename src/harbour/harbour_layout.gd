class_name HarbourLayout
extends RefCounted
## Where everything is in Saltmere Harbour, and where the Captain can walk.
## Pure data + logic (no nodes): surface heights, walkable regions, building
## and prop footprints, and grid pathfinding (AStarGrid2D on 0.25 m cells with
## line-of-sight smoothing). World metres; north = -Z; water level y = 0.

const X0 := -22.0
const X1 := 22.0
const Z0 := -18.0
const Z1 := 18.0
const CELL := 0.25
const LAND_Y := 1.4
const PONTOON_Y := 0.5
const QUAY_Z := -3.0                  ## quay wall face; water to the south
const WATER_DEPTH := 3.6

# Walkable areas: [x0, z0, x1, z1].
const LAND := Rect2(-21.6, -17.6, 43.2, 14.3)          # z -17.6 .. -3.3
const RAMP := Rect2(2.15, -3.3, 1.1, 3.9)               # quay -> pontoon
const RAMP_Z0 := -3.0
const RAMP_Z1 := 0.6
const PONTOON := Rect2(1.85, 0.6, 1.7, 12.6)
const FINGER := Rect2(-2.7, 11.65, 6.25, 1.1)

# Physical extents of the floating structures (for building and clicking).
const PONTOON_BOX := Rect2(1.6, 0.6, 2.2, 13.0)
const FINGER_BOX := Rect2(-3.0, 11.4, 4.6, 1.6)
const RAMP_BOX := Rect2(2.0, -3.0, 1.4, 3.6)

# Buildings: name -> [x0, z0, x1, z1, height].
const BUILDINGS := {
	"harbourmaster": [-9.5, -11.0, -3.0, -5.6, 6.6],
	"chandlery": [5.5, -10.6, 12.0, -5.6, 5.2],
	"cafe": [-17.5, -10.2, -11.5, -5.6, 4.6],
	"boatshed": [14.0, -15.5, 20.5, -8.0, 5.6],
	"cottage_w": [-21.0, -16.5, -17.5, -11.0, 4.8],
	"cottage_n": [-2.0, -17.0, 4.0, -13.5, 4.4],
}

# Small solid props on the quay: [x, z, radius].
const PROPS := [
	[-18.0, -3.55, 0.25], [-13.0, -3.55, 0.25], [-8.0, -3.55, 0.25], [-1.0, -3.55, 0.25],
	[6.0, -3.55, 0.25], [12.0, -3.55, 0.25], [17.0, -3.55, 0.25],      # bollards
	[-4.4, -3.8, 0.2], [4.6, -3.8, 0.2],                                # lamp posts
	[11.0, -4.4, 0.75], [13.2, -4.1, 0.55],                             # crates, barrels
	[0.6, -4.1, 0.45],                                                  # notice board
	[-0.8, -5.6, 0.6],                                                  # lobster pots
	[15.5, -5.0, 0.7],                                                  # dinghy on trestles
	[-15.4, -4.3, 0.42], [-12.9, -4.3, 0.42],                           # cafe tables
	[-5.5, -12.0, 0.25], [-9.5, -4.6, 0.3],                             # flagpole, life ring
	[-1.6, -11.6, 0.55], [9.2, -13.2, 0.55], [-14.8, -13.2, 0.55],      # trees
	[-7.2, -5.35, 0.22], [-5.3, -5.35, 0.22], [-11.85, -5.35, 0.22],    # potted plants
]

# Moorings and seats.
const BERTH := Vector3(6.0, 0.0, 6.2)            ## yacht centre (heading 0, bow north)
const GANGWAY_SHORE := Vector3(3.45, PONTOON_Y, 6.8)
const GANGWAY_BOAT_LOCAL := Vector3(-1.45, 1.12, 0.6)
const FISHING_BOAT := Vector3(-9.0, 0.0, -1.4)
const CAFE_SEATS := [
	[Vector3(-15.4, LAND_Y, -3.72), 0.0],        # [position, facing deg]
	[Vector3(-12.9, LAND_Y, -3.72), 0.0],
]

var astar := AStarGrid2D.new()
var nx := 0
var nz := 0


func _init() -> void:
	nx = int((X1 - X0) / CELL)
	nz = int((Z1 - Z0) / CELL)
	astar.region = Rect2i(0, 0, nx, nz)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for j in nz:
		for i in nx:
			var p := cell_center(Vector2i(i, j))
			astar.set_point_solid(Vector2i(i, j), not _walkable_raw(p.x, p.y))


func cell_of(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor((x - X0) / CELL)), int(floor((z - Z0) / CELL)))


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(X0 + (c.x + 0.5) * CELL, Z0 + (c.y + 0.5) * CELL)


static func _in(r: Rect2, x: float, z: float) -> bool:
	return x >= r.position.x and x <= r.end.x and z >= r.position.y and z <= r.end.y


func _walkable_raw(x: float, z: float) -> bool:
	if _in(LAND, x, z):
		for k in BUILDINGS:
			var b: Array = BUILDINGS[k]
			if x > b[0] - 0.3 and x < b[2] + 0.3 and z > b[1] - 0.3 and z < b[3] + 0.3:
				return false
		for p in PROPS:
			if Vector2(x - p[0], z - p[1]).length() < p[2] + 0.22:
				return false
		return true
	return _in(RAMP, x, z) or _in(PONTOON, x, z) or _in(FINGER, x, z)


func is_walkable(x: float, z: float) -> bool:
	var c := cell_of(x, z)
	if not astar.is_in_boundsv(c):
		return false
	return not astar.is_point_solid(c)


## Height of whatever surface is at (x, z): quay, ramp, pontoon or water.
static func surface_y(x: float, z: float) -> float:
	if _in(RAMP_BOX, x, z):
		return lerpf(LAND_Y, PONTOON_Y, clampf((z - RAMP_Z0) / (RAMP_Z1 - RAMP_Z0), 0.0, 1.0))
	if z < QUAY_Z and x > X0 and x < X1 and z > Z0:
		return LAND_Y
	if _in(PONTOON_BOX, x, z) or _in(FINGER_BOX, x, z):
		return PONTOON_Y
	return 0.0


## Nearest walkable point within `radius` m, or null.
func nearest_walkable(x: float, z: float, radius: float) -> Variant:
	if is_walkable(x, z):
		return Vector2(x, z)
	var c := cell_of(x, z)
	var r := int(ceil(radius / CELL))
	var best: Variant = null
	var best_d := INF
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var cc := c + Vector2i(i, j)
			if not astar.is_in_boundsv(cc) or astar.is_point_solid(cc):
				continue
			var p := cell_center(cc)
			var d := p.distance_to(Vector2(x, z))
			if d < best_d and d <= radius:
				best_d = d
				best = p
	return best


## Smoothed walking path (3D points incl. heights), empty if unreachable.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a: Variant = nearest_walkable(from.x, from.z, 1.5)
	var b: Variant = nearest_walkable(to.x, to.z, 0.01)
	if a == null or b == null:
		return out
	var ca := cell_of(a.x, a.y)
	var cb := cell_of(b.x, b.y)
	var ids := astar.get_id_path(ca, cb)
	if ids.is_empty():
		return out
	# String-pull: keep only the turning points the Captain cannot see past.
	var pts: Array[Vector2] = [Vector2(a.x, a.y)]
	for c in ids:
		pts.append(cell_center(c))
	pts.append(Vector2(b.x, b.y))
	var keep: Array[Vector2] = [pts[0]]
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not line_clear(pts[i], pts[j]):
			j -= 1
		keep.append(pts[j])
		i = j
	for p in keep:
		out.append(Vector3(p.x, surface_y(p.x, p.y), p.y))
	# Add intermediate points on slopes so the height follows the ramp.
	var dense := PackedVector3Array()
	for k in out.size():
		if k > 0:
			var p0 := out[k - 1]
			var p1 := out[k]
			var n := int(Vector2(p1.x - p0.x, p1.z - p0.z).length() / 0.5)
			for s in range(1, n):
				var q := p0.lerp(p1, float(s) / n)
				dense.append(Vector3(q.x, surface_y(q.x, q.z), q.z))
		dense.append(out[k])
	return dense


func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var n := int(d / (CELL * 0.4)) + 1
	for s in n + 1:
		var p := a.lerp(b, float(s) / n)
		if not is_walkable(p.x, p.y):
			return false
	return true
