# Sailing Diorama — Mission 001: *The Little Ocean*

A small, standalone Godot 4.7 prototype: one semi-realistic voxel cruising yacht
sailing on a square piece of sea, shown as a handcrafted diorama under a
rotatable isometric-style camera. It's a feasibility pilot for a possible visual
direction for *Between Horizons*. It is not a port of that game.

![Default view](docs/mission001/01_default_view.jpg)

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

## Layout

```
src/voxel    VoxelGrid, VoxelMesher, MeshBuffer, voxel_model.gdshader
src/sailing  SailingModel, Wind, SailPose          (pure logic, headless-testable)
src/ocean    Waves (+ .gdshaderinc), OceanDiorama, WakeTrail, surface/wall/wake shaders
src/yacht    YachtBuilder, Yacht, BoatMotion, ClothGrid, sail/flag shaders
src/camera   OrbitCamera          src/ui  Hud          src/audio  Ambience
src/main     main.tscn / main.gd: composition and the per-frame loop
tests        run_tests.gd         tools   capture.gd (screenshots + perf), windows/README.txt
```

## Checks

```
godot --headless --path . -s tests/run_tests.gd
xvfb-run godot --path . --rendering-driver vulkan -s tools/capture.gd -- --out=/tmp/shots --perf
```

Performance notes and known limitations are in [docs/mission001/NOTES.md](docs/mission001/NOTES.md).
Development rules are in `CLAUDE.md` and `docs/`.
