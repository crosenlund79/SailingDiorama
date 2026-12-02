# Mission 001: performance notes and known limitations

## What VoxelRacing taught, and what was reused

| VoxelRacing technique | Here |
| --- | --- |
| Dense `VoxelGrid` with an empty border cell (no bounds checks) | Reused as-is |
| Face-culled `VoxelMesher`, baked vertex AO, AO-aware quad split, UV2 bevel, per-voxel jitter | Reused, adapted to append into one `MeshBuffer` so several grids and the rigging tubes merge into one surface |
| One shared vertex-colour material for every voxel model | Reused (`voxel_model.gdshader`): hull, spars, fittings, rigging, plinth |
| Build meshes once and cache; never re-mesh per frame | Followed: every mesh is built at startup; per frame only transforms and uniforms change |
| No node per voxel; MultiMesh/instancing for many copies | Followed (only one yacht, so no MultiMesh needed) |
| Shadows, SSAO and glow were the measured costs | SSAO off (AO is baked); one sun with two shadow splits, distance follows the zoom; glow subtle |
| Greedy meshing for big heightfields | Not needed: the hull is about 17k faces, and greedy merging would fight the baked AO |
| Tilt-shift quad reading the screen texture | Rejected: the screen copy is taken before transparents, so it erased the transparent water. Camera depth of field gives the miniature look instead |

## Measurements

Environment: a cloud container with no GPU. Rendering ran on **software Vulkan
(Mesa llvmpipe)** on 4 Xeon cores at 2.3 GHz, at 1600×900 with 2× MSAA. Absolute
fps here says nothing about a gaming PC. The useful numbers are the draw calls,
the primitive counts, the CPU costs and the *relative* cost of each component.
**No Windows GPU test was done.** Press F3 in the game to see fps and draw calls
on real hardware.

| Item | Value |
| --- | --- |
| Startup scene build | 0.56–0.66 s (yacht ≈ 0.32 s, done once) |
| Hull mesh | 16,792 voxel faces + rigging tubes = 64,590 vertices, **1 draw call** |
| Draw calls per frame (all passes, incl. shadows and depth prepass) | 59 default view, 65 close up |
| Primitives per frame | ≈ 189k default view, ≈ 257k close up (shadow passes included) |
| Game logic (sailing, waves, pose, motion, uniforms, wake) | ≈ 0.06 ms per frame |
| Render-thread CPU | ≈ 0.35 ms per frame |

Relative cost on the software rasteriser (default view, total ≈ 436 ms "GPU" per frame):

| Removed | Frame drops by | Share |
| --- | --- | --- |
| Water surface (per-pixel Gerstner + detail + foam + depth read) | ≈ 170 ms | **≈ 39 %, the most expensive part** |
| Depth of field | ≈ 65 ms | ≈ 15 % |
| Sun shadows | ≈ 65 ms | ≈ 15 % |
| Whole yacht (hull, sails, rig) | ≈ 20 ms | ≈ 5 % |

So the pixel-heavy passes (water fragment shader, depth of field, shadows)
dominate. Geometry and draw calls are small. If a real GPU ever struggles, cut
in this order: depth of field, then shadow size/filter, then water detail
normals.

## Known limitations

* No real-GPU or Windows run has been possible here, so smoothness on a gaming
  PC is expected but not verified.
* Sails are kinematic (shader-shaped), not simulated cloth. There's no reefing,
  no spinnaker and no lazy jib sheet.
* The sailing model is tuned for feel, not validated against a real polar.
  Leeway and heel are simple.
* Wake and bow wave are stylised foam with no water displacement. The wake is
  clipped at the square's edges.
* Water transparency uses the depth buffer, so underwater parts fade by
  thickness. There's no refraction.
* Waves are five Gerstner components that scale with wind. There are no
  breaking waves or gust patches on the water.
* The sound is procedural and simple (wind, water, flutter, diesel), with no
  audio files.
* No `custom/` asset override resolver yet: there are no file assets to override
  (see `docs/BACKLOG.md`).
