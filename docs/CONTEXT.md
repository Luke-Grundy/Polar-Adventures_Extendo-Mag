# CONTEXT: read this, then your team guide, then code

The one-page map of the repo. A fresh thread reads `CLAUDE.md` (auto-loaded), this file and its
own guide in `docs/departments/<team>/README.md`, and nothing else up front. Open
`docs/architecture.md`, `docs/workflow.md` or a report in `docs/reports/` only when the task
touches that area; search code with `grep -rn` instead of reading docs.

## What the game is

Godot 4.8 (Forward+) base for all of Luke's games, starting with Polar Adventures (a COMP
assignment remade). Flow: incident report (2D control room, wall screen narrows the landing site
System -> Orbit -> Planet -> Region -> Site) -> 3D trail world (isometric pixel-art 3D, rover drives
seeded trails to the fuel depot at the pole, events, quiz) -> journey end.
One universal world seed (`WorldSeed` autoload) builds everything deterministically.

## Map: where things live

| Area | Path | Key classes / files |
|---|---|---|
| Autoloads | `core/` | `WorldSeed` (world_seed.gd), `Seeds` (stream derivation, stream list), `GameState`, `EventBus`, `DataRegistry`, `SaveSystem`, `Debug` |
| Data types | `systems/` | `PlanetInfo` (systems/world/planet_info.gd, `Look` enum), `RegionInfo`, `Landmark`, `TrailMap`, `TrailGenerator`, `Inventory`, `SupplyType`, `CrewRole`, `EventDeck`, `QuestionBank`, `NarrativeFill` |
| Rover | `systems/rover/`, `data/rovers/`, `ui/rover_diagnostics/` | `RoverCargo`, `RoverSpec`, `CargoBay`, `RoverCondition` |
| Game data | `data/`, `world/planets/<id>/planet.tres`, `.../regions/<id>/region.tres` | `.tres` only; `DataRegistry` loads them all |
| Incident report | `ui/incident_report/` | `incident_report.tscn/.gd` (room, console, form), `map_screen.tscn/.gd` (`MapScreen`: wall screen stages), `control_room_backdrop.gd`, `hologram_texture.gdshader` (screen material: grid, static) |
| Wall-screen space | `world/solar_system/` | `OrbitView` (one space camera for SYSTEM + ORBIT), `OrbitPathDraw`, `OrbitTrailDraw`, `AsteroidDrift`, `LensFlareDraw`, `StarSprite`, `PlanetSprite` (Deep-Fold Pixel Planets in `pixel_planets/`), `PlanetGlobe` (globe/), `SolarSystemGen`, `RegionMap` (map/) |
| Terrain | `world/solar_system/world/`, `world/solar_system/terrain/` | `PlanetTerrain3D` (Terrain3D addon), `TerrainScatter`, `TerrainGenerator.sample(lon, lat)`, `PolarTerrain` |
| 3D trail | `world/planets/terra/regions/polar_trail/trail_world_3d.tscn/.gd`, `world/render/` | `trail_world_3d.gd`, `PixelWorldView` (640x360 SubViewport), `CameraRig` (Micro/Macro/Cabin), `PixelMaterials` |
| Props/models | `assets/models/`, `world/props/` | `PropFactory` (drop `assets/models/props/<icon>.tscn`), `CrewModel`, rover.tscn, depot.tscn |
| HUD | `ui/hud/trail_hud.tscn` | `TrailHud` |
| Shaders | `assets/shaders/` (Luke's toon/outline/water), `world/solar_system/shaders/` | use via `PixelMaterials`; no StandardMaterial3D |
| Fonts | `assets/fonts/`, `ui/theme/pixel_text_theme.tres` | Silkscreen 8 body (theme default), Press Start 2P 8 headings via type variations `Heading` / `HeadingButton`; native 8 px only, no size overrides |
| Tests | `tests/run_checks.gd` (must pass), `tests/qa_matrix.gd`, `world/solar_system/tests/solar_system_check.gd`, `tests/camera_check.gd` | |

## Wall screen in one paragraph

`MapScreen` (400x300 SubViewport) shows five stages. SYSTEM and ORBIT are the same `OrbitView`:
SYSTEM holds its perspective camera at the *overview* pose, REFINE flies it to the *lock* pose
(no rebuild), then *approach* hands over to PLANET (`PlanetGlobe`, a 3D layered sphere). REGION
and SITE are 2D maps from `RegionMap`. Pixel density rule: nothing is ever scaled; every body is
redrawn with `set_diameter(px)` where px = focal * true_diameter / camera distance. Depth order =
z_index from distance (all > 0, above the screen backing). Text uses `MapScreen.screen_font` at its
native size. Effects are uniforms on the screen material, not overlay nodes.

## Conventions (the rules that bite)

- **Seeds:** never `randi()/randf()/shuffle()` for content. `WorldSeed.rng("stream")` at runtime,
  `Seeds.derive(seed, "stream")` in tools/tests. Add new stream names to the list in `core/seeds.gd`.
- **Legible in Godot:** Luke edits in the editor. Saved `.tscn` node trees, clear node names,
  grouped `@export` tunables with `##` doc comments, short "why" comments.
- **Scenes:** scripts find nodes by name / `%Unique` and only build them without the scene.
  `tools/bake_scenes.gd` regenerates scenes from `build_default_nodes()` and overwrites hand edits.
- **Data, not code:** new content = new `.tres`, not new `if` branches. Cross-scene talk via `EventBus`.
- **Pixel art:** nearest filtering, one texel = one screen pixel, no sprite scaling, whole-pixel
  positions. 3D trail: 640x360 render, 30° pitch, 48 px/m (locked until next playtest).
- **Coordinates:** lon in [-PI, PI) east = +x; lat in [-PI/2, PI/2] north = up.
- **Enums in saved resources:** append new values at the end (`.tres` store the number).
- **Settings:** keep `[editor] export/convert_text_resources_to_binary=false` (binary empties
  PackedStringArrays). Revert editor churn in `project.godot` and `*.import` you didn't mean.

## Work loop

```
git fetch origin claude/godot-base && git checkout -b <branch> origin/claude/godot-base
godot --headless --path . --import                      # after new class_name / assets
godot --headless --path . -s tests/run_checks.gd        # must print "All checks passed."
```
Branch per change, PR into `claude/godot-base` (Integration merges; a thread may merge its own
work when Luke asked for it). Then update Luke's folder `F:\Projects\Polar-Adventures` (a clone on
`claude/godot-base`): stash tracked changes with a named message, `git pull --ff-only`, pop, keep
the `godot_ai` and `terrain_3d` plugins enabled. Never delete his stashes.

## Cloud setup and screenshots

```
curl -sSL -o /tmp/g.zip https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip -o /tmp/g.zip -d /tmp && mv /tmp/Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot
apt-get install -y mesa-vulkan-drivers
xvfb-run -a godot --path . --rendering-driver vulkan --resolution 400x300 --fixed-fps 30 -s <script.gd>
```
A throwaway `extends SceneTree` script: instance the scene, count frames in `_process`, save
`root.get_texture().get_image()`. In `-s` scripts don't statically type classes that mention an
autoload; `WorldSeed._ready` runs after `_initialize`, so set seeds a frame later. Vulkan on
llvmpipe can segfault in the 3D trail under moving perspective cameras (use Micro or opengl3).
Tags can't be pushed from the cloud (proxy 403).

## Where to ask / record

- Luke's questions: multiple-choice cards. Playtest feedback arrives in chunks; route by area.
- Cross-team asks: a note in `docs/departments/<team>/inbox/YYYY-MM-DD_topic.md`.
- Open work: `docs/backlog.md`. System reports per team: `docs/reports/` (update yours when you ship).
- Keep this file under ~150 lines: when you change a path or convention above, edit the line.
