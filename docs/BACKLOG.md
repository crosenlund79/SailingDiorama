# Deferred observations — not approved tasks

Record only observations found during approved work. An item here is **not** permission to implement or add to the current objective.

| Date | Observation | Context |
| --- | --- | --- |
| 2026-12-02 | VoxelRacing's tilt-shift (full-screen quad reading the screen texture) erases transparent geometry, because the screen copy is taken before transparents. Replaced here by camera depth of field. | Mission 001, water rendering |
| 2026-12-02 | No GPU timings yet: all measurements so far are on software Vulkan (llvmpipe). Get frame times on a real Windows GPU (F3 overlay) before any optimisation. | Mission 001, performance |
| 2026-12-02 | Only the leeward jib sheet is drawn; no lazy sheet, reefing or spinnaker. | Mission 001, rig detail |
| 2026-12-02 | No headless test framework (GUT/GdUnit4) chosen yet; Mission 001 uses a plain SceneTree check script by request. | Mission 001, tests |
| 2026-12-02 | The `custom/` asset resolver isn't implemented because Mission 001 has no file assets (everything is procedural). Needed once the first texture or sound file arrives. | Mission 001, assets |
