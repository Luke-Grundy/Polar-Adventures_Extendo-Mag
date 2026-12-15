# Integration & Systems: system report (prototype-v2)

Thread: "Rebuild COMP assignment as Godot base". Covers the systems Integration built and owns:
the world seed, game state and saves, the game loop, the saved scenes, and builds/releases.
Prototype-v2 = commit `7d64300`, tag `prototype-v2`.

## 1. Universal world seed

**What it does.** One number builds the whole world. Same seed, same world: solar system, planet
looks, terrain, crash sites, report number, travel events, quiz order, crew lines, rover wear.

**How.**
- `WorldSeed` autoload (`core/world_seed.gd`): `world_seed`, `start_seed` (Inspector; 0 = random
  each launch), `seed_changed`, `set_seed(int)`, `set_seed_text(text)`, `reroll()`,
  `sub_seed(stream)`, `rng(stream)`, `label()`.
- `Seeds` (`core/seeds.gd`, static, works in tools/tests/editor): `derive(world_seed, stream)` =
  SplitMix64(world_seed XOR SplitMix64(FNV-1a(stream))). The mix is one-to-one, so different world
  seeds give different stream seeds for the same stream, and streams are independent. Also
  `rng()`, `parse()` (digits = number, any word = hashed), `shuffle(arr, rng)` (seeded
  Fisher-Yates), `fresh()`.
- Streams in use: `solar_system`, `planet:<id>`, `terrain:<id>`, `scatter:<id>`, `trail_map`,
  `report`, `events`, `quiz`, `narrative`, `rover`, `camera`.
- Incident report: **World seed** field (number or word, Enter applies), RESCAN = new seed. The
  survey, report number and wall-screen planets rebuild on `seed_changed`.

**Verified.** `run_checks`: derive stable, streams independent, 2000 seeds give 2000 distinct map
seeds, same seed gives identical events and quiz. Two separate launches with seed "aurora" gave the
same report number and crash sites. QA matrix: determinism across 46 seeds.

**Limits.** "Injective" holds for the 64-bit mix; typed words are hashed, so two different words
can in theory map to the same seed (about 1 in 2^64).

## 2. Game state and saves

- `GameState` (autoload): crew, role, season, `inventory` (a `RoverCargo`), planet/region,
  `world_seed`, per-run generators `events_rng`, `quiz_rng`, `narrative_rng`, current landmark,
  visited. `new_run(role, names, season, landing_site, map, seed)` starts a run.
- `SaveSystem`: `user://save.json`. Stores the seed and generator states (as strings, since
  64-bit ints rounded through JSON; fixed by QA), not the map: the trail map and rover wear are
  rebuilt from the seed on load, so a loaded run continues identically.

## 3. Game loop (trail world)

`trail_world_3d.gd` (`TrailWorld3D`, @tool):
1. Loading curtain, builds terrain (async on a worker thread), landmark props, rover, crew, routes.
2. Route choice (Macro camera aims at the options) -> drive with `RoverTravel` (events rolled per km
   from `events_rng`) -> arrive (rover settles on the stop's level pad, Cabin camera, crew walk out)
   -> arrival text (Narrative) -> repeat until the depot.
3. Expedition menu: quiz (pays once per stop), save, end. Tab/I: rover diagnostics.

Inspector groups: Travel, Arrival, Landmark props, Keep clear of scatter, Camera, Editor preview
(`preview_seed` = a world seed; "Regenerate preview" button builds the world in the editor).
Props with a `Rover_Stop` marker (depot megastructure) face their gate to the stop; scatter is
cleared over each prop's footprint.

## 4. Generated trail map

`TrailGenerator` with the region's landmark templates, from the `trail_map` stream: fuel depot on
the pole at the map centre (320, 200), crash sites on a seeded ring near the edge
(`ring_radius` 0.8, `ring_jitter` 0.35), points of interest on free cells whose biome matches,
one-way trails toward the depot (no loops, everything reaches the goal).

## 5. Saved scenes (legible in Godot)

Saved node trees: `incident_report.tscn`, `map_screen.tscn`, `trail_world_3d.tscn`,
`pixel_world_view.tscn`, `trail_hud.tscn`. Scripts find nodes by name / `%UniqueName` and only
build them when used without the scene. `tools/bake_scenes.gd` regenerates them from
`build_default_nodes()` (overwrites hand edits). Data, terrain, view and rig scripts are `@tool`
so the trail previews in the editor.

## 6. Builds and releases

- Windows export preset "Windows Desktop" (embedded pck + `libterrain` DLL), Godot 4.8.
- `convert_text_resources_to_binary=false` is required (binary conversion empties
  PackedStringArrays: quiz answers vanished in early builds).
- Builds in `/mnt/project-files/polar-godot-base/builds/`: `PolarAdventures_win64_489892a.zip`
  (previous) and `PolarAdventures_prototype-v2_win64_7d64300.zip`.
- Release recipe and Luke's local-folder update: `docs/workflow.md`.

## Merged into prototype-v2

Art (PR 2, 5), Modelling crew (PR 3), haul truck (PR 8), depot megastructure (PR 11), Narrative
(PR 6), Terrain rework + Terrain3D 1.1.0 (PR 7), rover cargo (PR 9, 10), QA fixes (PR 12),
Camera v2 + cabin view, Planets bundles (live screen, seeded system, orbit stage, wall-screen 2).

## HUD keeps the world view clear (Dec 13)

Stop panels (route choice, landmark arrival) covered the middle of the new cabin shot. Every
TrailHud popup now lives in the 640x120 band under the 640x360 world view: `Band > Status`
(heading, supplies, event) swaps for `Band > Panel` (Title, Body, Choices row). Text uses
`pixel_text_theme.tres` (Press Start 2P 8 titles/heading, Silkscreen 8 body), no size overrides.
Long text may rise up to `panel_max_rise` (40 px) over the cabin floor; today's longest landmark
fits the band. run_checks covers route and every landmark template.

## Route pathing (Dec 15, #32)

Trails no longer run in straight lines. `RoutePlanner` (systems/travel/) samples the site ground
(`PolarTerrain.region_sampler`, the same call as the 3D terrain and site map) on 8 px cells, costs
each by biome and slope (cliffs over 0.45 m/m cost 4x), blocks open water, adds a little seeded
wander ("route_paths" stream), runs `AStarGrid2D`, then shortcuts corners where the straight line
costs no more and rounds them (Chaikin). The finished road is checked every 2 px against the
real sampler and replanned if it clips water. Stops are only placed on ground a dry road joins to
the depot (`TrailGenerator.reachable`), so no stop sits on an island. Paths live on
`TrailEdge.path` (map px); `distance_km` is measured along them. The rover, the dashed route lines,
the scatter clearing and the terrain road grading (`grade_path`) all follow the path. Hand-made
maps without paths still drive straight (`TrailMap.path_of`). run_checks covers stop-to-stop
paths, km, no open water, bends and same seed = same paths. Tunables: top of `route_planner.gd`.

## Known issues and next

- Cloud only: Vulkan on llvmpipe segfaults in the 3D trail with perspective cameras (Terrain3D
  clipmap). Runs on real GPUs; Luke should eyeball the depot gate and cabin view.
- Luke's editor once wiped `question_bank.tres` choices; QA removed `@tool` from the quiz
  resources as the likely fix. Confirm by editing in Godot.
- Open question: keep the funds economy? (bidding stage hooks are ready in `RoverCargo`).
- Backlog: supply use while driving, season effects, crew specialties, bidding stage.
