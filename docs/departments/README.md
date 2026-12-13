# Departments

Each department is its own Claude thread in Luke's project and owns a set of folders. Luke talks
to each one directly; the Integration lead merges everyone's work into `claude/godot-base`.
Work moves between departments as written handoffs (inbox notes), never as edits to another
department's files.

| Department (thread) | Owns | Delivers |
|---|---|---|
| [Integration & Systems](systems/README.md) ("Rebuild COMP assignment as Godot base") | `core/`, `systems/` (except `systems/rover/`), `tests/run_checks.gd`, `tools/bake_scenes.gd`, `project.godot`, `export_presets.cfg`, `world/planets/*/regions/*/trail_world_3d.*`, `ui/incident_report/incident_report.*`, `ui/hud/`, repo docs | Merges, the playable flow, builds, prototype releases, Luke's local folder |
| [Planets & Terrain](planets_terrain/README.md) ("Build Godot pixel planet solar system") | `world/solar_system/` (wall-screen planets, orbit view, globe, pixel planets, `PlanetTerrain3D`, `TerrainScatter`), `ui/incident_report/map_screen.*`, `world/planets/terra/polar_terrain.gd` | The wall screen's stages and the 3D terrain |
| [Camera & Rendering](camera_rendering/README.md) ("Build Macro and Micro cameras") | `world/render/camera_rig.gd`, `world/render/texel_shift.gdshader`, `tests/camera_check.gd` | Micro / Macro / Cabin shots, texel snapping |
| [Modelling](modelling/README.md) ("Build 3D-to-pixel character pipeline") | `source_art/`, `assets/models/`, `assets/sprites/`, `tools/character-pipeline/` | Crew, rover, props, depot as .glb/.tscn |
| [Art & Design](art_design/README.md) ("Create arctic environment art direction") | `assets/concepts/`, `docs/design/`, `ui/theme/`, `world/props/art_*`, palette | Style guide, design docs, prop look |
| [Narrative & Science](narrative_science/README.md) | `data/narrative/`, `data/landmark_templates/` text, event and quiz `.tres` content | Text in `.tres` files |
| [Rover & Inventory](rover_inventory/README.md) | `systems/rover/`, `data/rovers/`, `data/supplies/`, `ui/rover_diagnostics/` | RoverCargo, diagnostics screen, bidding hooks |
| [QA & Playtest](qa_playtest/README.md) ("Playtest and package the game build") | `tests/qa_playtest.gd`, `tests/qa_matrix.gd` | Bug sweeps, build smoke tests, fix PRs |

Shared, everyone reads: `assets/shaders/` (Luke's shader stack, use through `PixelMaterials`),
`docs/architecture.md`, [docs/workflow.md](../workflow.md) (branches, checks, builds, releases).

## Starting a fresh thread for a department

Read `docs/CONTEXT.md` and your guide below, then check your `inbox/`. Stop reading there:
open `docs/architecture.md`, `docs/workflow.md`, your report in `docs/reports/` or
`docs/backlog.md` only when the task needs them, and grep the code rather than the docs. Cut a
branch from `claude/godot-base`, run the checks, and work. Ask Luke questions as multiple-choice
cards. The department panel (see project memory) shows your section.

## Typical flow

1. Luke brings an idea or playtest feedback. The coordinator routes it to a department.
2. Art & Design writes a design doc from [the template](art_design/design_doc_template.md) in `docs/design/<area>/` when the idea needs a look.
3. Modelling builds assets, Narrative writes text, Systems / Rover add mechanics, Planets and Camera do their parts.
4. Each department opens a PR into `claude/godot-base` (or drops a git bundle, see workflow.md).
5. Integration merges, runs the checks, exports a build; QA smoke-tests it; Luke playtests.

## Handoff notes

To ask another department for something, add a short markdown note in
`docs/departments/<their folder>/inbox/`, named `YYYY-MM-DD_<topic>.md`: what you need, why,
which files, and a link to the design doc. The receiving department moves it to `done/` when
finished. For urgent cross-thread questions, message the thread too, but the note is the record.
