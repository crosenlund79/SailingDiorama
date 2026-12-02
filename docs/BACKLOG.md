# Deferred observations — not approved tasks

Record only observations found during approved work. An item here is **not** permission to implement or add to the current objective.

| Date | Observation | Context |
| --- | --- | --- |
| 2026-12-02 | VoxelRacing's tilt-shift (full-screen quad reading the screen texture) erases transparent geometry, because the screen copy is taken before transparents. Replaced here by camera depth of field. | Mission 001, water rendering |
| 2026-12-02 | No GPU timings yet: all measurements so far are on software Vulkan (llvmpipe). Get frame times on a real Windows GPU (F3 overlay) before any optimisation. | Mission 001, performance |
| 2026-12-02 | Only the leeward jib sheet is drawn; no lazy sheet, reefing or spinnaker. | Mission 001, rig detail |
| 2026-12-02 | No headless test framework (GUT/GdUnit4) chosen yet; Mission 001 uses a plain SceneTree check script by request. | Mission 001, tests |
| 2026-12-02 | The `custom/` asset resolver isn't implemented because Mission 001 has no file assets (everything is procedural). Needed once the first texture or sound file arrives. | Mission 001, assets |
| 2026-12-02 | Tag pushes and tag creation through the API are refused from this cloud session, so recovery points are backup branches (`claude/backup-m001-2170c5e`). | M002, source control |
| 2026-12-02 | The harbour camera can orbit behind the buildings, where they hide the quay. Consider limiting yaw or fading roofs when occluded. | M002, camera |
| 2026-12-02 | Clicks on a non-interactive building or the fishing boat are refused rather than walking to the nearest front point. | M002, point-and-click |
| 2026-12-02 | Harbour buildings at 0.125 m voxels push the frame to about 0.7 M primitives (shadows included). Fine for a GPU; consider coarser background houses if needed. | M002, performance |
| 2026-12-02 | Branch count is now 5 (main, M002 working branch, two backup branches, M002.1 branch), above guideline 5's three. Tags are refused from cloud sessions; `claude/backup-m001-2170c5e` is redundant (2170c5e is in history) and could be deleted with approval. | M002.1, source control |
| 2026-12-02 | Hybrid mode keeps the 0.1 m voxel superstructure, so the cabin base still steps where it meets the smooth deck. | M002.1, art |
| 2026-12-02 | Voxel mode's 0.05 m hull costs about 2.7 s to build in GDScript on first use. A native mesher or baked meshes would remove that if voxels are chosen. | M002.1, performance |
| 2026-12-02 | Traditional refinement, still weak: surface patterns are procedural, not painted textures. The fishing boat and wheelhouse are plain. Rigging shadows dither on the quay wall. Nothing animates in the harbour except water and flags (no gulls flying, no people). Water has no screen-space reflections. | Traditional refinement |
| 2026-12-02 | Not measured on a real GPU: the cost of SSAO, soft (angular) shadows and the vignette. Check with F3 on the Windows build. | Traditional refinement, performance |
