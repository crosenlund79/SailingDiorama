# Sailing Diorama

A small, standalone Godot 4.7 prototype and a feasibility pilot for a possible
visual direction for *Between Horizons* (not a port of it):

* **Mission 001, *The Little Ocean*:** a semi-realistic voxel cruising yacht
  sailing on a square piece of sea, shown as a handcrafted diorama under a
  rotatable isometric-style camera.
* **Mission 002, *Making Landfall*:** sail up to Saltmere's lighthouse, make
  landfall, and arrive moored in a small harbour diorama. There you walk the
  Captain around with point-and-click, visit the harbourmaster, the chandlery
  and the café, then board again and cast off.

* **Traditional 3D refinement** (current lead direction, the default mode): golden-hour
  lighting with soft shadows and gentle AO, a warm studio backdrop and vignette, a teal
  sea and glassy harbour water, a clear-coated hull with gilt cove line and transom name,
  a sail cover, and a curated harbour palette with trees, bunting, shutters and planters.
  See [docs/traditional_refinement/](docs/traditional_refinement/).
* **Mission 002.1, *Art Direction Shootout*:** the same yacht and harbour in
  three modelling techniques, switchable live: **1 Voxel** (refined),
  **2 Hybrid** (smooth hull, spars and roofs on voxel buildings and props) and
  **3 Traditional 3D**. **F5–F8** are identical camera presets for comparing
  them. See [docs/mission002_1/REPORT.md](docs/mission002_1/REPORT.md).

![Default view](docs/mission001/01_default_view.jpg)
![Saltmere Harbour](docs/mission002/m2_02_harbour_overview.jpg)

## Run

* **Windows:** download the `SailingDiorama_Mission001_Windows_x64_<sha>` artifact
  from the *Windows build* GitHub Actions run, unzip, start `SailingDiorama.exe`.
* **Editor:** open the folder in Godot 4.7.x and press F5.

## Controls

| Sailing | | Camera | |
| --- | --- | --- | --- |
| A / D, ← / → | steer | mouse drag | orbit and tilt |
| W / S, ↑ / ↓ | trim sheets in / ease | wheel, + / − | zoom (all the way in and low = deck level) |
| T | tack | Q / E | orbit |
| J | jibe | R / V, PgUp / PgDn | tilt |
| Space | tack or jibe, whichever fits | C, Home | default view |
| M | engine (motor-sailing if sails are up) | H | hide / show the controls hint |
| F | furl / hoist sails | F3 | fps and draw-call overlay |
| X | drop / weigh anchor | F11 | fullscreen |
| [ ] / , . | wind strength / direction | Esc | quit |
| L | make landfall at Saltmere when close (orange compass dot) | | |
| 1 / 2 / 3 | art mode: Voxel / Hybrid / Traditional 3D | F5–F8 | comparison views: overview, yacht side, close-up, sailing |

**In harbour:**
* **Moving:** left-click to walk. WASD walks directly, to compare.
* **Places:** click a place marked ◆ to go there and use it.
* **Boarding:** the gangway takes you aboard; clicking the quay from aboard takes
  you ashore.
* **Leaving:** the helm casts off.
* **View:** right or middle drag turns the view; the wheel zooms.

## How it works

**Voxels: built from VoxelRacing's proven approach.** The yacht is built in code from a
dense `VoxelGrid` at 0.1 m voxels (spars at 0.08 m). A face-culling `VoxelMesher`
emits only exposed faces, bakes per-vertex ambient occlusion and stores each
face's corner in UV2, so one shader can bevel every voxel. The bevel fades out
when voxels get small on screen. Hull, deck, cabin, cockpit, keel, mast,
fittings and the standing rigging and lifelines (thin low-poly tubes) are merged
into **one mesh, one draw call, one material**. The mesh is built once at startup
(≈0.33 s) and never regenerated. Only the moving parts (boom, rudder, wheel)
have their own small meshes. There's no node per voxel, no physics bodies and no
per-frame geometry, which avoids the mistakes from VoxelRacing's early
prototypes. Greedy meshing was skipped on purpose: it fights baked AO, and the
hull is only about 17k faces.

**Sails: shader-driven cloth.** Each sail is a fixed 12×28 (u, v) grid. The
vertex shader computes every point from a few uniforms:

* a chord lofted between the luff and the leech;
* a cambered belly with its maximum depth at the draft position;
* twist that opens the head to leeward;
* roach on the mainsail;
* travelling luffing and flogging waves, plus a little leech flutter.

Normals come from finite differences of the same function. Per frame the CPU
only sets uniforms from `SailPose`:

* the boom and jib swing on damped springs (a jibe slams across and snubs on the
  sheet);
* the belly pops to the new side through a tack;
* depth, twist and luffing follow apparent wind and trim.

The mainsail drops onto the boom and the genoa rolls on its forestay when furled.

**Sailing model** (`src/sailing`). This reuses WorldSailorSim's knowledge:

* the polar shape: an angle-efficiency curve and the wind factor
  `1 − exp(−tws/scale)`;
* the 35° no-go zone;
* the point-of-sail thresholds;
* the signed wind-angle convention.

It adds what WorldSailorSim didn't have:

* apparent wind;
* a sheet-limited boom with angle of attack and luffing;
* trim efficiency;
* momentum (time constants of about 7 s to speed up and 14 s to slow down);
* steerage-dependent turning;
* tack and jibe autopilot manoeuvres;
* motor-sailing;
* anchoring (she lies head to wind);
* heel force and leeway.

**Sea.** The yacht stays at the origin and the sea moves past her:

* **Waves:** five Gerstner waves running downwind. The CPU owns their phases
  (advanced by boat travel and time, wrapped to 0..2π), so the CPU motion and
  the GPU surface agree, and precision never degrades however far she sails.
* **Surface:** per-pixel wave normals, detail normals, depth-based colour and
  transparency (the keel fades into the water), crest foam, hull-contact foam
  and a speed-dependent bow wave.
* **Walls:** the four side walls follow the same surface and show the depth.
* **Plinth:** a voxel walnut base frames the block.
* **Wake:** a 9-vertex-wide ribbon dropped at the stern every 0.6 m. It's rebuilt
  only when a point is added, and widens into Kelvin arms with a turbulent
  centre wash.
* **Hull motion:** heel, pitch, roll and heave are damped springs driven by rig
  pressure and the waves sampled under bow, stern and both sides.

**Atmosphere:** sun with two-split shadows, a procedural sky for reflections,
gentle depth of field for the miniature look, and procedural audio with no files:
wind, water, sail flutter and diesel.

## Mission 002: how the harbour works

* **Scene flow:** `src/game/game.gd` is the root.
  * It fades between `SeaScene` and `HarbourScene`, with a caption.
  * It keeps the state that carries across: wind and harbour errands.
* **Approach:** Saltmere sits at a fixed point in the sea.
  * Its voxel islet, lighthouse and breakwater (`SeaLandmark`) slide into the
    square as you near it. The voxel shader clips them at the diorama's edges.
  * Within 26 m the HUD offers *Make landfall*.
* **Harbour diorama** (`src/harbour`):
  * `HarbourLayout` is pure data: surfaces, footprints, berths, and an
    AStarGrid2D walk grid on 0.25 m cells with line-of-sight smoothing.
  * `HarbourBuilder` builds the voxels once and caches them: a land block with a
    cut-away earth section, a granite quay, a timber pontoon, ramp and finger,
    six buildings, props and a fishing boat.
  * The water is the same `OceanDiorama` with three walls; the quay closes the
    fourth side.
* **Point-and-click:**
  * **Picking:** the mouse ray is tested against each place's boxes first, then
    marched to the walking surface.
  * **Snapping:** clicks snap to walkable ground within 0.9 m. Water, buildings
    and unreachable spots show a red ring and a short message.
  * **Walking:** the Captain follows the smoothed path, turning and easing in
    and out. Paths include ramp heights.
* **Captain** (`src/character`): eight voxel parts on joints.
  * The walk is procedural, with hip and knee swing, a 2 cm bob and counter-swung
    arms.
  * He also has an idle with breathing and glancing about, and a seated pose.
* **Boarding:** the walk from the shore end of the gangway continues aboard, in
  the yacht's own space: gangway, side deck, over the coaming, into the cockpit.
  Going ashore runs the same path backwards.

## Layout

```
src/voxel    VoxelGrid, VoxelMesher, MeshBuffer, voxel_model.gdshader
src/sailing  SailingModel, Wind, SailPose          (pure logic, headless-testable)
src/ocean    Waves (+ .gdshaderinc), OceanDiorama, WakeTrail, surface/wall/wake shaders
src/yacht    YachtBuilder, Yacht, BoatMotion, ClothGrid, sail/flag shaders
src/sea      SeaScene (open-sea diorama loop), SeaLandmark (Saltmere's lighthouse islet)
src/harbour  HarbourLayout (walk grid), HarbourBuilder (voxels), HarbourScene (point-and-click)
src/character CaptainBuilder (voxel parts), Captain (path following + animation)
src/game     Game (root, fades between scenes, art/view selector), WorldLook (sky, sun, DOF, shared materials)
src/art      ArtStyle (current mode), PolyKit (bevelled boxes, cylinders, roofs, lofts), PolyGrid, poly_model.gdshader
src/camera   OrbitCamera          src/ui  Hud, HarbourHud          src/audio  Ambience
tests        run_tests.gd (logic), run_flow.gd (the whole harbour loop, headless)
tools        capture.gd, capture_harbour.gd (screenshots + perf), windows/README.txt
```

## Checks

```
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . --fixed-fps 60 -s tests/run_flow.gd
xvfb-run godot --path . --rendering-driver vulkan -s tools/capture.gd -- --out=/tmp/shots --perf
```

Performance notes and known limitations are in [docs/mission001/NOTES.md](docs/mission001/NOTES.md).
Development rules are in `CLAUDE.md` and `docs/`.
