# Mission 002.1: Art Direction Shootout

Switch modes live with **1 / 2 / 3** (or the top-right selector). The comparison
views are **F5–F8**: overview, yacht side, harbour close-up, sailing. Each view
uses identical camera numbers in every mode, and orbiting or zooming releases it.

| | Voxel (refined) | Hybrid | Traditional 3D |
|---|---|---|---|
| **Yacht hull** | Re-voxelised at 0.05 m (half the M002 step). Superstructure stays 0.1 m. | Lofted smooth hull, deck, keel, rudder and spars, from the same hull lines. Voxel superstructure. | Everything modelled, including cabin, cockpit, sprayhood and fittings. |
| **Roofs** | Tile slabs of voxels laid on the roof pitch (a rotated grid), so there's no staircase. | Polygon roofs with straight slopes, ridge cap and eaves, on voxel walls. | Polygon roofs on modelled walls. |
| **Harbour** | M002 voxels | Voxel walls, land, pontoon and props. The fishing boat hull is smooth. | Polygons and bevelled boxes. Bollards, lamps, barrels and piles are turned (round). |
| **Captain** | Voxel | Voxel | Modelled, tapered forms on the same joints |

The water, light, camera, palette, layout, sails and rigging are shared, and so
is the gameplay.

![Overview](view1_overview.jpg)
![Yacht side](view2_yacht_side.jpg)
![Close-up](view3_closeup.jpg)
![Sailing](view4_sailing.jpg)

## Measurements

These were taken on software Vulkan (llvmpipe, no GPU), 1600×900. Only the
relative numbers are meaningful.

| | Voxel | Hybrid | Traditional 3D |
|---|---|---|---|
| Harbour overview: frame time | 641 ms | 547 ms | 416 ms |
| Harbour overview: draw calls / primitives per frame | 110 / 1.03 M | 114 / 0.66 M | 103 / 0.11 M |
| Sailing: frame time | 422 ms | 372 ms | 339 ms |
| Sailing: draw calls / primitives per frame | 104 / 0.66 M | 110 / 0.37 M | 104 / 0.13 M |
| Triangles: yacht / harbour / whole set | 121 k / 376 k / 545 k | 26 k / 286 k / 358 k | 17 k / 24 k / 46 k |
| Geometry memory (estimated from vertices and indices) | ~56 MB | ~36 MB | ~4 MB |
| Build on first use: yacht / harbour | 2.6 s / 1.36 s | 0.25 s / 1.18 s | 0.02 s / 0.03 s |

Notes on the numbers:
- Primitives per frame include the shadow and depth passes.
- Video memory reported by the engine is about 372–375 MB in every mode. It's
  dominated by render targets and doesn't separate the modes.
