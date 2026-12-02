# Project Brief — Single design and task handoff record

Active game: **Sailing Diorama** (created from `_StarterGodotPack`). This file **records** decisions and approvals; it never grants them. Only the user can approve scope, in their message in the current conversation. **Undecided = ask, don't choose.**

## Game decisions (user-confirmed only)

- **Game title:** Sailing Diorama (Mission 001 "The Little Ocean": feasibility pilot for a possible Between Horizons visual direction)
- **Godot version (pin minor, e.g. 4.x):** 4.7 (4.7.2-stable, the version of the reference projects); Forward+ renderer
- **Premise / core player loop:** One miniature cruising yacht sailing on a square piece of ocean seen as a diorama; steer, trim, tack/jibe, motor, anchor, admire. M002 adds: sail to Saltmere, make landfall, walk the harbour as the Captain (point-and-click), visit places, board, cast off
- **Perspective / art direction:** Rotatable restrained-perspective "isometric" orbit camera; the square's physical edges stay visible. **Lead direction (Captain, 2026-12-02): Traditional 3D, refined toward stylized realism / miniature-diorama charm.** Voxel and Hybrid modes are kept only for comparison
- **Confirmed mechanics and constraints:** Wind direction/strength, point of sail, no-go zone, speed vs wind, acceleration, sail trim, manual tack and jibe, engine-assisted movement, anchoring; believable filled sails; heel, pitch, roll; wake and waves; yacht stays centred while the sea moves; smooth on an ordinary Windows gaming PC
- **Explicitly out of scope:** M001 list, except that M002 brought in one harbour, the Captain character and point-and-click movement. Still out (M002 brief): global sailing/navigation, full economy, crew/passengers, shop inventory, weather simulation, harbour generation, multiple harbours, large town exploration, boat interior gameplay, save conversion, Between Horizons integration
- **Existing modules / boundaries:** `src/art` (ArtStyle mode, PolyKit modelling kit, poly shader), `src/game` (Game root + scene fades, WorldLook), `src/sea` (SeaScene, SeaLandmark), `src/harbour` (HarbourLayout - pure walk grid, HarbourBuilder, HarbourScene), `src/character` (CaptainBuilder, Captain), `src/voxel` (grid, mesher, mesh buffer, shared voxel shader), `src/sailing` (SailingModel, Wind, SailPose - pure logic), `src/ocean` (Waves CPU/GPU, OceanDiorama, WakeTrail), `src/yacht` (YachtBuilder, Yacht, BoatMotion, sail/flag shaders), `src/camera`, `src/ui`, `src/audio`, `src/main` (composition and frame loop)
- **Testing framework (GUT or GdUnit4) and commands:** Both mission briefs asked for no test infrastructure build-out, so the checks are plain SceneTree scripts: `godot --headless --path . -s tests/run_tests.gd` (logic) and `godot --headless --path . --fixed-fps 60 -s tests/run_flow.gd` (whole harbour loop). Choose GUT or GdUnit4 if the project continues.
- **Target platforms:** Windows x64 export (explicitly requested for Mission 001 via GitHub Actions); development on Linux
- **Asset override notes:** Mission 001 uses no file assets: all geometry, textures (noise) and sound are generated in code, so there is nothing yet for the `custom/` resolver to override. Implement the resolver when the first file asset is introduced (guideline 3)

## Current approved development objective

**Status: Traditional 3D refinement implemented on branch `claude/m002-1-art-shootout` (recovery point `claude/backup-m002-1-625a4e0`), awaiting the Captain's review. Mission 002.1 (Art Direction Shootout) preceded it. M002 is preserved at deb4621 (branch `claude/backup-m002-deb4621`); M001 was delivered at 2170c5e.**

- **M002.1 approval (reference):** "SAILING DIORAMA - MISSION 002.1, The Art Direction Shootout" brief from the Captain (2026-12-02): three modelling techniques (Voxel refined, Hybrid, Traditional 3D) switchable at runtime, identical comparison camera presets, measured performance, Windows build, no art-direction decision taken on the Captain's behalf.
 This heading records an objective *after* the user approves it in conversation; it is not an instruction to implement, and a later task needs fresh approval.

- **User approval (reference / summary):** "SAILING DIORAMA - MISSION 002: MAKING LANDFALL" brief from the Captain (2026-12-02), including a backup point before the mission, a Windows playtest build and a concise report
- **Objective (one by default):** Harbour loop prototype: sail -> harbour arrival -> moored harbour diorama -> Captain moves by point-and-click -> visits a few places -> boards again
- **In scope:** Brief section 3: one harbour diorama, the Captain character (idle, walk, turning), point-and-click with feedback, boarding and disembarking, lightweight interactions (harbourmaster, chandlery, cafe, inspect the yacht, return aboard), sea -> harbour transition, harbour camera, restrained UX cues
- **Out of scope:** See "Explicitly out of scope" above; no rework of hull smoothing or the voxel pipeline
- **Acceptance criteria / done when:** Brief section 8: harbour loads; sea -> harbour transition; yacht moored; point-and-click moves the Captain and reaches destinations; interactables work; board and disembark; stable; Windows build launches
- **Relevant module tests:** `tests/run_tests.gd` (sailing + harbour walk grid), `tests/run_flow.gd` (the whole loop)
- **Relevant integration/manual checks:** `tools/capture_harbour.gd` screenshots and performance; Windows playtest by the Captain

## Proposals awaiting user approval

None. Keep proposals clearly separate from confirmed decisions and active work. Do not promote them to tasks automatically.
