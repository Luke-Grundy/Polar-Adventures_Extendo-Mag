# CONTEXT: read this, then your team guide, then code

The single source for the repo map, owners, conventions and recipes. Other docs point here instead
of repeating it. Read this and `docs/departments/<team>/README.md` up front, nothing else. Open
`docs/architecture.md` (how systems fit), `docs/workflow.md` (builds, releases, bundles) or
`docs/reports/<team>.md` (what shipped, why) only when the task touches that area.

## What the game is

Godot 4.8 (Forward+) base for all of Luke's games, starting with Polar Adventures (a COMP
assignment remade). Flow: main menu (`ui/main_menu/`: PLAY, SETTINGS, DEBUG, SYSTEMS) -> incident report (2D control room, wall screen narrows the landing site
System -> Orbit -> Planet -> Region -> Site) -> 3D trail world (isometric pixel-art 3D, rover drives
seeded trails to the fuel depot at the pole, events, quiz) -> journey end.
One universal world seed (`WorldSeed` autoload) builds everything deterministically.

## Map: where things live

| Area | Path | Key classes / files |
|---|---|---|
| Autoloads | `core/` | `WorldSeed`, `Seeds` (stream list), `GameState`, `EventBus`, `DataRegistry`, `SaveSystem`, `Debug`, `Settings` (user://settings.cfg) |
| Data types | `systems/` | `PlanetInfo` (`Look` enum), `RegionInfo`, `SeasonInfo` (`data/seasons/`), `Landmark`, `TrailMap`, `TrailGenerator`, `RoutePlanner` (trail roads: `TrailEdge.path`, `TrailMap.path_of`), `Inventory`, `SupplyType`, `CrewRole`, `EventDeck`, `QuestionBank`, `NarrativeFill`, `FieldJournal` (`GameState.journal`) |
| Rover | `systems/rover/`, `data/rovers/`, `ui/rover_diagnostics/` | `RoverCargo`, `RoverSpec`, `CargoBay`, `RoverCondition` |
| Game data | `data/`, `world/planets/<id>/planet.tres`, `.../regions/<id>/region.tres` | `.tres` only; `DataRegistry` loads them. Terra regions: `polar_trail` (North Pole), `fjord_peninsula`; all share `trail_world_3d.tscn` |
| Main menu | `ui/main_menu/` | `MainMenu` (entry scene; screens open in `%ScreenHolder` and close on `back_requested`/`closed`: `settings/`, `debug/`, `codex/`), `SettingsScreen` (General + Visuals tabs; Visuals sliders come from `core/visual_tuning.gd` `TUNERS`, add a tuner there + `VisualTuning.attach(self, target)` on the node; hover shows its description + live preview in `SettingsPreview`, right half; seed-or-pick settings are one list whose item 0 is `Seed driven`, saved as `*_mode` + pick key), `PauseMenu` (Esc; `open_settings`, `go_to_main_menu`) |
| Incident report | `ui/incident_report/` | `incident_report.tscn` (room, console, `%FormTabs`: REPORT form + SETTINGS tab = `settings_screen.tscn` with `docked` on, hover text on the console line), `map_screen.tscn` (`MapScreen`), `control_room_backdrop.gd`, `hologram_texture.gdshader` |
| Wall-screen space | `world/solar_system/` | `OrbitView` (SYSTEM, ORBIT and PLANET stages: one camera, one globe), `OrbitPathDraw`, `OrbitTrailDraw`, `AsteroidBelt` + `AsteroidBeltDraw`, `LensFlareDraw` (+ `LensFlareShape` presets in `flare_shapes/`, picked by Settings `sun_flare_mode`), `Starfield` (`starfield/` shader sky + `StarfieldStyle` presets, Settings `starfield_mode`), `StarSprite`, `PlanetSprite` (Deep-Fold `pixel_planets/`), `PlanetGlobe`, `PlanetLighting` (`lighting/planet_lighting.tres`: 3D sun phases, `PlanetRimLight` rim/corona, Settings `planet_light_mode`), `SolarSystemGen`, `RegionMap` |
| Celestial data | `world/solar_system/celestial/` | `Body` tree (galaxy to moon), shared `BodyType` `.tres` (`data/types/`), `BodyGenerator` + `GenerationRule`, `Orbit`/`OrbitalGroup`, `PositionCalculator`, `ScaleManager` (`data/scale/`, real km to view units), `BodyRenderer` bench; `CelestialBridge` feeds `MapScreen.system_body` / `OrbitView` (README there) |
| 3D sky renderer | `world/solar_system/celestial_render/` | Second renderer beside `OrbitView` (#165): `CelestialRenderer`, `RenderContext`, `RenderSpace`, `VisualRegistry` + handlers, `OrbitPathRenderer`, `CelestialSystemView`; compare bench = debug launcher 3D SKY (NEW) (README there) |
| Terrain | `world/solar_system/world/`, `.../terrain/`, `addons/terrain_3d/` (1.1.0) | `PlanetTerrain3D`, `TerrainScatter`, `TerrainGenerator.sample(lon, lat)`, `PolarTerrain` |
| 3D trail | `world/planets/terra/regions/polar_trail/trail_world_3d.tscn`, `world/render/` | `PixelWorldView` (640x360 SubViewport), `CameraRig` (Micro/Macro/Cabin), `PixelMaterials` |
| Props/models | `assets/models/`, `world/props/`, `assets/sprites/icons/` | `PropFactory` (drop `assets/models/props/<icon>.tscn`), `CrewModel`, rover.tscn, depot.tscn, locations (`build_locations.py`, icons via `render_locations.gd`) |
| HUD | `ui/hud/trail_hud.tscn` | `TrailHud`: all text and popups live in the 640x120 band under the world view (at most `panel_max_rise` px over it) |
| Systems codex | `ui/main_menu/codex/`, `data/codex/*.tres` | `CodexScreen` (main menu's Systems page, emits `closed`), `CodexPage` with blocks `CodexText` / `CodexTable` (`a \| b` rows) / `CodexBars` / `CodexFlow` (`Title: detail` steps) / `CodexStats`; look in `codex_look.tres`. Field guide pages (animals, fossils) are `fg_*.tres`, category `Field guide`, owned by Narrative |
| Shaders | `assets/shaders/` (Luke's toon/outline/water), `world/solar_system/shaders/` | only via `PixelMaterials` |
| Fonts | `assets/fonts/`, `ui/theme/pixel_text_theme.tres` | Silkscreen 8 body (theme default), Press Start 2P 8 headings via type variations `Heading` / `HeadingButton`; native 8 px, no size overrides |
| Debug launcher | `ui/main_menu/debug/` | `DebugLauncher` (main menu DEBUG, or F6), `DebugSession` (stub run, F7 camera F8 hold F9 relaunch F10 back), `DebugLaunchConfig` (saved to `user://debug_launch.tres`), HUD and wall-screen benches. New part = `Target` value + `TARGET_SCENES` entry; rebake with its `bake_debug_scenes.gd`, check with `debug_launcher_check.gd` |
| Tests | `tests/run_checks.gd` (must pass), `tests/qa_matrix.gd`, `world/solar_system/tests/solar_system_check.gd`, `world/solar_system/celestial/tests/celestial_check.gd`, `world/solar_system/celestial_render/tests/celestial_render_check_main.gd`, `tests/camera_check.gd` (Vulkan) | |
| Profiling | `tools/perf_probe.gd` | frame/script/GPU ms per stage, see `docs/departments/performance/` |
| Repo docs | `README.md` (public face), `docs/WALKTHROUGH.md` (full tour; update your chapter when you ship), `docs/README.md` (docs index), `docs/media/` (README images, `.gdignore`), `docs/wiki/` (wiki tab pages, synced by `.github/workflows/wiki-sync.yml`) | `tools/readme_shots.gd` re-renders them (Vulkan, see Cloud setup) |

## Teams and what they own

Each team is a Claude thread; restart one by opening a thread that follows its guide.

| Team | Guide | Owns |
|---|---|---|
| Integration & Systems | `systems/` | `core/`, `systems/` (not rover), `tests/run_checks.gd`, `tools/bake_scenes.gd`, `project.godot`, `export_presets.cfg`, trail world scene/script, `incident_report.*`, `ui/hud/`, repo docs. Merge gate for `claude/godot-base` |
| Planets & Terrain | `planets_terrain/` | `world/solar_system/`, `ui/incident_report/map_screen.*`, `world/planets/terra/polar_terrain.gd`, `addons/terrain_3d/` |
| Camera & Rendering | `camera_rendering/` | `world/render/camera_rig.gd`, `texel_shift.gdshader`, `tests/camera_check.gd`; shares `pixel_world_view.*` |
| Modelling | `modelling/` | `source_art/`, `assets/models/`, `assets/sprites/`, `tools/character-pipeline/` |
| Art & Design | `art_design/` | `assets/concepts/`, `docs/design/`, `ui/theme/`, `world/props/art_*`, palette |
| Narrative & Science | `narrative_science/` | text fields in `data/narrative/`, `data/landmark_templates/`, `data/crew_roles/`, events, quiz |
| Rover & Inventory | `rover_inventory/` | `systems/rover/`, `data/rovers/`, `data/supplies/` numbers, `ui/rover_diagnostics/` |
| Performance | `performance/` | `tools/perf_probe.gd`, frame budget; perf fixes in others' files via reviewed PRs |
| QA & Playtest | `qa_playtest/` | `tests/qa_playtest.gd`, `tests/qa_matrix.gd`, build smoke tests |

Shared by all: `assets/shaders/`, `docs/architecture.md`. Cross-team asks: open an issue with the
owner's team label (below); for detail, also leave a note in
`docs/departments/<team>/inbox/YYYY-MM-DD_topic.md` (what, why, files, design doc link); the
owner moves it to `done/`. Message the thread too if urgent; the note is the record.

## Issues (how work is tracked)

Every thread opens an issue for its work, or links the existing one, before it starts. Labels:
one or more `team: <name>` (integration, planets-terrain, camera-rendering, modelling, art-design,
narrative-science, rover-inventory, performance, qa-playtest), a type (`feature`, `bug`,
`playtest-feedback`), and `needs-luke` while waiting on his check or choice. Progress and
questions go in issue comments. PR bodies say `Closes #N`; GitHub only auto-closes on merges to
`main`, so whoever merges into `claude/godot-base` closes the issue by hand. Luke's playtest notes
become one issue per problem. Label `good-for-local-ai` = one-file tasks for Luke's local Qwen agent
(`docs/LOCAL_AI_PROMPT.md`); its PRs come from `qwen/issue-N` branches and get reviewed like any other. The wiki (`docs/wiki/`, edit there, not on GitHub) is the short tour.

## Wall screen in one paragraph

`MapScreen` (400x300 SubViewport) shows five stages. SYSTEM and ORBIT are the same `OrbitView`:
SYSTEM holds its perspective camera at the *overview* pose, REFINE flies it to the *lock* pose
(no rebuild), then *approach* hands over to PLANET (`PlanetGlobe`, a 3D layered sphere). REGION
(every region outlined; click to pick, again or REFINE to land) and SITE are 2D maps from `RegionMap`. Pixel density rule: nothing is ever scaled; every body is
redrawn with `set_diameter(px)` where px = focal * true_diameter / camera distance. Depth order =
z_index from distance (all > 0, above the screen backing). Text uses `MapScreen.heading_font` (Press Start 2P 8:
headers, BEACON, FUEL DEPOT) and `screen_font` (Silkscreen 8: body) at native size. The map grid is a uniform on the screen material (no overlay nodes, no static between stages).

## Conventions (the rules that bite)

- **Seeds:** never `randi()/randf()/shuffle()` for content. `WorldSeed.rng("stream")` at runtime,
  `Seeds.derive(seed, "stream")` in tools/tests. Add new stream names to the list in `core/seeds.gd`.
  Same seed = same world; saves store only the seed.
- **Legible in Godot:** saved `.tscn` node trees, clear node names, grouped `@export` tunables
  with `##` doc comments, short "why" comments.
- **Scenes:** main scenes (`incident_report`, `map_screen`, `trail_world_3d`, `pixel_world_view`,
  `trail_hud`) are saved trees; scripts find nodes by name / `%Unique` and only build them when
  used without the scene. Runtime content goes under the saved holder nodes.
  `tools/bake_scenes.gd` regenerates scenes from `build_default_nodes()` and overwrites hand
  edits: change the build function with the scene. Revert scenes whose diff is only `unique_id`.
- **Data, not code:** new content = new `.tres`, not new `if` branches. Cross-scene talk via `EventBus`.
  New mechanic = resource/component in `systems/` + `EventBus` signal if needed + a run_checks check.
- **Pixel art:** nearest filtering, one texel = one screen pixel, no sprite scaling, whole-pixel
  positions. Control room 640x480 (integer stretch). 3D trail: 640x360 render, 30° pitch,
  48 px/m, 76 px crew (locked until next playtest).
- **3D materials:** `PixelMaterials` (world/render/pixel_materials.gd) only; no StandardMaterial3D
  or new toon/outline shaders for world content.
- **Coordinates:** lon in [-PI, PI) east = +x; lat in [-PI/2, PI/2] north = up.
- **Enums in saved resources:** append new values at the end (`.tres` store the number).

## Gotchas

- Keep `[editor] export/convert_text_resources_to_binary=false` in `project.godot`: binary
  export empties PackedStringArrays (quiz answers vanish). Revert editor churn in `project.godot`
  and `*.import` you didn't mean.
- `-s` scripts compile before autoloads register: don't statically type classes whose scripts
  mention an autoload (`TrailHud`, `RoverTravel`); `WorldSeed._ready` runs after `_initialize`,
  so set seeds a frame later.
- `pixel_planet.gdshader` needs `effect_map` and `marker_map` or renders washed-out white; use
  `PlanetSprite`.
- Cloud Vulkan on llvmpipe can segfault in the 3D trail when Terrain3D is seen through a moving
  perspective camera (Macro, Cabin). Not a game bug: capture with Micro or `opengl3`.
- The cloud proxy refuses tag pushes; tags go from Luke's PC (see workflow.md).

## Work loop

```
git fetch origin claude/godot-base && git checkout -b <branch> FETCH_HEAD
godot --headless --path . --import                      # after new class_name / assets
godot --headless --path . -s tests/run_checks.gd        # must print "All checks passed."
```
PR into `claude/godot-base`; Integration merges (a thread may merge its own work when Luke asked).
Can't push: git bundle, see workflow.md. Then Integration updates Luke's folder
`F:\Projects\Polar-Adventures` (recipe in workflow.md; never delete his stashes).

## Cloud setup and screenshots

```
curl -sSL -o /tmp/g.zip https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip -o /tmp/g.zip -d /tmp && mv /tmp/Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot
apt-get install -y mesa-vulkan-drivers xvfb
xvfb-run -a godot --path . --rendering-driver vulkan --resolution 400x300 --fixed-fps 30 -s <script.gd>
```
A throwaway `extends SceneTree` script: instance the scene, count frames in `_process`, save
`root.get_texture().get_image()`. `tools/readme_shots.gd` is a worked example (one seeded run,
Micro camera for the trail). When a feature visibly changes, re-run it and update `README.md`.

## Working with Luke

- Questions as multiple-choice cards. Playtest feedback arrives in chunks; route by area.
- Open work: GitHub issues (`docs/backlog.md` maps the old list). When you ship, update your `docs/reports/<team>.md` and your system's page in `data/codex/` (duplicate a page `.tres` to add one; run_checks validates them).
- Keep this file under ~150 lines: edit the line that changed rather than appending.
