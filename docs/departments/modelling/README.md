# Modelling

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `source_art/` (.blend sources), `assets/models/` (.glb), `assets/sprites/` (renders and sheets).

**Job:** build assets from design docs in `docs/design/`, to the spec in `docs/pipeline/asset_spec.md`.

- Work from your inbox: each note links a design doc.
- Blender 5.2 LTS, 1 unit = 1 m. Commit the `.blend` with every export.
- When an asset is done, run the handoff checklist in the asset spec and send a note to World & Level.

**Current state (prototype-v2):** crew (`assets/models/crew/`, `CrewModel`), haul-truck rover
with cabin (`assets/models/props/rover.tscn`, about 14 x 8 x 7.5 m, faces +Z, origin at ground
centre; markers `Cam_Interior`, `Cam_Interior_Target`, `Door_Exit`, `Seat_*`, `Screen_*`), depot
megastructure (`depot.tscn`, about 394 m tall, `Rover_Stop` gate marker on +Z, `LandingPad_0..3`),
landmark props (`<icon>.tscn`, picked up by `PropFactory` with no code change). Build scripts
live in `tools/character-pipeline/` (Blender bpy). Report: `docs/reports/modelling.md`.

**Rules:** props use `palette_prop.gd` / `PixelMaterials` (no StandardMaterial3D); keep the
marker names stable, other teams read them; tell Integration when a footprint changes (stop
set-back and scatter clearing use it). Luke follows a Blender learning plan: when he finishes a
level asset, build variations of it.

**Inbox:** `2026-12-13_arctic_locations.md` (five locations from Art & Design).
