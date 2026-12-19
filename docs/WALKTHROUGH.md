# Polar Adventures: full game walkthrough

A guided tour of every system and file in the game as of Dec 15, 2026 (branch
`claude/project-thread-hk1mmc`, the combined tree that matches Luke's PC `test/solar-system`).
Each chapter has the same parts:

- **What it is**, with pictures of it running.
- **Files**: every file, what it does, and what it talks to.
- **Concepts**: the ideas underneath, so you can reason about changes yourself.
- **Decisions** (marked ⚖️): choices a team made that you may disagree with, and where to flip them.
- **Extend here** (marked ➕): the intended places to add features.

Diagrams are Mermaid, so they render on GitHub. Screenshots are in `docs/media/` (Godot ignores it).

---

## Contents

1. [The big picture](#1-the-big-picture)
2. [Core: autoloads and the world seed](#2-core-autoloads-and-the-world-seed)
3. [Main menu, settings, pause, codex, debug launcher](#3-main-menu-settings-pause-codex-debug-launcher)
4. [Incident report and the wall screen](#4-incident-report-and-the-wall-screen)
5. [Space: solar system, orbit view, sun, stars, lighting](#5-space-solar-system-orbit-view-sun-stars-lighting)
6. [Planets, terrain generator and region maps](#6-planets-terrain-generator-and-region-maps)
7. [Game data and the trail rules](#7-game-data-and-the-trail-rules)
8. [The 3D trail world](#8-the-3d-trail-world)
9. [Rendering and cameras](#9-rendering-and-cameras)
10. [Terrain3D ground, roads and scatter](#10-terrain3d-ground-roads-and-scatter)
11. [Props, models and the Blender pipeline](#11-props-models-and-the-blender-pipeline)
12. [Rover, inventory and diagnostics](#12-rover-inventory-and-diagnostics)
13. [Trail HUD, narrative and quiz](#13-trail-hud-narrative-and-quiz)
14. [Art direction](#14-art-direction)
15. [Tests, tools and performance](#15-tests-tools-and-performance)
16. [Repo, teams and docs](#16-repo-teams-and-docs)
17. [Decision index and feature map](#17-decision-index-and-feature-map)

---

## 1. The big picture

Polar Adventures started as COMP 1405 Assignment 6 (a text adventure: drive supplies to the
North Pole). This repo rebuilds it in Godot 4.8 (Forward+) as the base for all your games. A run
goes: main menu, then a 2D control room where you fill in an incident report while the wall
screen zooms from a solar system down to a crash site, then a 3D pixel-art world where the
rover drives a generated trail to the fuel depot at the pole.

```mermaid
flowchart LR
    MM["Main menu<br/>ui/main_menu/"] -->|PLAY| IR["Incident report<br/>ui/incident_report/"]
    MM -->|SETTINGS| ST[Settings screen]
    MM -->|DEBUG| DL[Debug launcher]
    MM -->|SYSTEMS| CX[Systems codex]
    IR --> WS["Wall screen (MapScreen)<br/>SYSTEM → ORBIT → PLANET → REGION → SITE"]
    WS -->|pick crash site + SUBMIT| TW["3D trail world<br/>trail_world_3d.tscn"]
    TW -->|fork| RC[Route choice in HUD]
    RC --> DR[Drive leg: RoverTravel + events]
    DR --> AR[Arrive: journal text, quiz, cabin cam]
    AR -->|not at depot| RC
    AR -->|depot| END[Finish screen]
    DL -.->|stub run| TW
    DL -.-> WS
```

### Layers of the world

```mermaid
flowchart TB
    S["Solar system<br/>SolarSystemGen (seed)"] --> P["Planet<br/>world/planets/&lt;id&gt;/planet.tres (PlanetInfo)"]
    P --> R["Region<br/>regions/&lt;id&gt;/region.tres (RegionInfo)"]
    R --> T["Trail map<br/>TrailGenerator → TrailMap (Landmark + TrailEdge)"]
    T --> L["Landmark scenes (later)<br/>Landmark.scene_path"]
```

### The four rules everything follows

| Rule | Why | Where it lives |
|---|---|---|
| One **world seed** builds everything | Same seed = same world; saves store only the seed | `core/world_seed.gd`, `core/seeds.gd` |
| **Data, not code**: content is `.tres` | Drop a file in, no code change | `core/data_registry.gd`, `data/` |
| **Pixel density**: nothing scaled, 1 texel = 1 px | Crisp pixel art at every zoom | every renderer; see ch. 5 and 9 |
| **Legible in Godot**: saved `.tscn` trees, grouped `@export` tunables | You edit in the editor | `tools/bake_scenes.gd`, every main scene |

---

## 2. Core: autoloads and the world seed

**What it is.** Singletons registered in `project.godot` that every scene can reach.

```mermaid
flowchart LR
    WSd[WorldSeed] -->|rng stream| everything((every generator))
    DR[DataRegistry] -->|loads data/*.tres + planets| GS[GameState]
    GS --> SV[SaveSystem<br/>user://save.json]
    EB[EventBus] -. signals .- scenes((scenes))
    SET[Settings<br/>user://settings.cfg] --> VT[VisualTuning sliders]
    DBG[Debug<br/>F3 overlay]
```

| File | Does | Talks to |
|---|---|---|
| `core/world_seed.gd` (autoload `WorldSeed`) | Holds the one seed. Accepts a number or a word ("aurora" is a valid seed). `WorldSeed.rng("stream")` hands out a generator per stream. | Every system with randomness |
| `core/seeds.gd` (`Seeds`) | Derives a stable 64-bit seed per named stream: SplitMix64 of (world seed, FNV-1a hash of the name). Holds the **list of stream names**. | Tools and tests call `Seeds.derive` directly |
| `core/game_state.gd` | The current run: crew role and names, season, inventory (`RoverCargo`), rover id + `condition`, `journal`, planet/region, world seed, saved RNG states for events/quiz/narrative, trail map, current landmark, visited list. `is_trail_known()` hides routes until you've reached their start. | HUD, trail world, diagnostics, saves |
| `core/event_bus.gd` | Game-wide signals: `planet_selected`, `region_entered`, `landmark_reached`, `travel_event`, `journey_finished`, `cargo_overflowed`. | Decouples teams' scenes |
| `core/data_registry.gd` | Loads every `.tres` under `data/` and every `world/planets/*/planet.tres` once; serves them by id. | Everything that reads content |
| `core/save_system.gd` | Writes `GameState` to `user://save.json`. Trail map and rover wear are rebuilt from the seed on load. | GameState |
| `core/settings.gd` | Player settings: `SETTINGS` dict of key → [section, default]. `set_value` saves and applies at once and emits `changed`. Some keys are session-only. | Settings screen, renderers |
| `core/visual_tuning.gd` (`VisualTuning`) | `TUNERS`: one entry per Visuals slider (42 entries: group, id, label, range, target, preview). `VisualTuning.attach(self, target)` lets a node receive its sliders. | Settings > Visuals, OrbitView, globe, lighting, camera |
| `core/debug.gd` | The assignment's DEBUG_MODE: `-- --debug-mode`, F3, or the Settings toggle. | Overlay |

**Concepts.**
- *Streams.* Each random system asks for its own named stream, so adding a new random thing
  never changes the old ones. Current streams: `solar_system`, `planet:<id>`, `terrain:<id>`,
  `scatter:<id>`, `trail_map`, `route_paths`, `report`, `events`, `quiz`, `narrative`, `camera`,
  `rover`, `asteroids`, `asteroids:large`, `sun_flare`, `starfield`, `menu_backdrop`.
- *Saved RNG state.* Events, quiz and narrative keep their generator state in the save, so a
  loaded run continues exactly where it left off.

⚖️ **Decisions.**
- Saves store only the seed plus RNG states, not the world. Small and cheat-resistant, but any
  change to a generator changes old saves' worlds. If you want saves to survive generator
  updates, store the generated `TrailMap` too.
- `menu_backdrop` uses a fixed seed (same sky every launch), not the world seed.
- `SaveSystem` is deliberately minimal (one slot, JSON). There is no Load/Continue button yet (#34).

➕ **Extend here.** New random system: add its stream name to the list in `core/seeds.gd`, call
`WorldSeed.rng("name")`. New setting: one line in `Settings.SETTINGS` + a case in `_apply`. New
look slider: one entry in `VisualTuning.TUNERS` and `VisualTuning.attach` on the node. New
cross-scene message: a signal in `EventBus`.

---

## 3. Main menu, settings, pause, codex, debug launcher

| Main menu | Settings > Visuals | Pause |
|---|---|---|
| ![Main menu](media/walkthrough/menu.png) | ![Visuals tab](media/walkthrough/settings_visuals_tab_x2.png) | ![Pause](media/walkthrough/pause.png) |

| Debug launcher | HUD bench | Systems codex |
|---|---|---|
| ![Launcher](media/walkthrough/launcher.png) | ![HUD bench](media/walkthrough/hud_bench.png) | ![Codex](media/walkthrough/codex_game_flow_x2.png) |

```mermaid
flowchart LR
    MM[MainMenu<br/>%ScreenHolder] -->|open| SS[SettingsScreen]
    MM -->|open| DLx[DebugLauncher]
    MM -->|open| CS[CodexScreen]
    SS & DLx & CS -->|back_requested / closed| MM
    SS -->|hover| PV[SettingsPreview<br/>live preview, right half]
    DLx -->|DebugLaunchConfig| DS[DebugSession<br/>F7 cam, F8 hold, F9 relaunch, F10 back]
    DS --> TRAIL[trail / cabin / HUD / wall screen parts]
```

| File | Does |
|---|---|
| `ui/main_menu/main_menu.gd/.tscn` | Entry scene: PLAY, SETTINGS, DEBUG, SYSTEMS, QUIT. Screens open inside `%ScreenHolder` and close on their signal. |
| `ui/main_menu/menu_backdrop.gd` | Night sky, aurora and ice horizon drawn at whole pixels (no textures). |
| `ui/main_menu/settings/settings_screen.gd/.tscn` | General + Visuals tabs. Visuals has subtabs (Sun, Stars, Light, Orbits, Camera, Planet) built from `VisualTuning.TUNERS`. Every control writes straight to `Settings`. |
| `ui/main_menu/settings/settings_preview.gd` | Right half: hover a setting to see its name, description and a small live preview. |
| `ui/main_menu/pause/pause_menu.gd/.tscn` | Esc menu for scenes without their own: RESUME, SETTINGS, MAIN MENU, QUIT. Pauses the tree. |
| `ui/main_menu/codex/codex_screen.gd/.tscn` | In-game Systems codex: reads every `data/codex/*.tres`. |
| `ui/main_menu/codex/codex_page.gd` | `CodexPage`: category, order, team, summary, files, blocks. |
| `ui/main_menu/codex/blocks/*.gd` | Block types: `CodexText`, `CodexTable` (`a \| b` rows), `CodexBars` (with marker line), `CodexFlow` (`Title: detail` boxes and arrows), `CodexStats` (big numbers). |
| `ui/main_menu/codex/views/*.gd` | One view per block; `CodexBlockView.make` picks it. |
| `ui/main_menu/codex/codex_look.gd` + `.tres` | Colours and spacing for the whole codex. |
| `ui/main_menu/debug/debug_launcher.gd/.tscn` | Pick a part (`Target`: FULL_GAME, WALL_SCREEN, TRAIL, cabin, HUD...), seed, stub crew/season/cargo/start stop, toggles. |
| `ui/main_menu/debug/debug_launch_config.gd` | The launch settings, saved to `user://debug_launch.tres`. |
| `ui/main_menu/debug/debug_session.gd/.tscn` | Lives on the root during a debug run; F7-F10 keys. |
| `ui/main_menu/debug/hud_bench.gd/.tscn` | The trail HUD alone: step through events, arrivals, quiz without 3D. |
| `ui/main_menu/debug/wall_screen_bench.gd/.tscn` | The wall screen alone at 400x300 with console buttons. |
| `ui/main_menu/debug/bake_debug_scenes.gd`, `debug_launcher_check.gd` | Rebake the debug scenes; headless check that every part launches. |
| `data/codex/*.tres` | 36 pages: 19 system pages (game flow, world seed, terrain, camera rig, rover cargo...) and 15 `fg_*` field-guide pages (animals, fossils). |

⚖️ **Decisions.** The codex is charts and tables, not devlogs (your ask). Settings choices you
picked are in memory `main-menu.md`. The debug launcher fakes a run (stubbed `GameState`) rather
than loading a save, so it can start anywhere instantly.

➕ **Extend here.** New debug part: a `Target` value + `TARGET_SCENES` entry, rebake. New codex
page: duplicate a `.tres` in `data/codex/` (run_checks validates it). New codex block type: a
`CodexBlock` subclass + a view in `views/` + a case in `CodexBlockView.make`.

---

## 4. Incident report and the wall screen

![Incident report](media/06_report.png)

| SYSTEM | ORBIT | PLANET | REGION | SITE |
|---|---|---|---|---|
| ![](media/01_system.png) | ![](media/02_orbit.png) | ![](media/03_planet.png) | ![](media/04_region.png) | ![](media/05_site.png) |

![Region pick](media/walkthrough/region_pick.png)

```mermaid
stateDiagram-v2
    [*] --> SYSTEM: OrbitView at overview pose
    SYSTEM --> ORBIT: REFINE / click beacon<br/>same camera flies to lock pose
    ORBIT --> PLANET: approach hands over to PlanetGlobe
    PLANET --> REGION: RegionMap polar image,<br/>every region outlined
    REGION --> SITE: click region again / REFINE
    SITE --> [*]: pick crash site, SUBMIT
    SITE --> SITE: RESCAN = new seed
```

| File | Does |
|---|---|
| `ui/incident_report/incident_report.gd/.tscn` | The opening scene: 640x480 room, wall screen on the left, report form on the right (name, role, season, crew, **World seed**, RESCAN). SUBMIT fills `GameState`, zooms into the screen and loads the region scene. |
| `ui/incident_report/control_room_backdrop.gd` | Placeholder room: wall panels, desk, projector. Blinking lights removed on your ask (they become cockpit panels). |
| `ui/incident_report/map_screen.gd/.tscn` (`MapScreen`) | The 400x300 SubViewport wall screen. Owns the five stages, BEACON/FUEL DEPOT labels, the map grid (a material uniform, not nodes), fonts `heading_font`/`screen_font`. |
| `ui/screen/crt_overlay.gd/.gdshader` | Grid, scanlines, vignette and transition static. |
| `ui/screen/hologram_texture.gdshader`, `hologram_group.gdshader`, `hologram.gdshaderinc` | The see-through cyan hologram look (scanlines, travelling band, flicker, glitch rows). |
| `ui/screen/map_icons.gd` | Pixel icons per place (crash, depot, station, herd, cliff...), drawn with primitives. |
| `systems/world/grid_ref.gd` | Lettered grid coordinates (A1...). Trail map is 16 x 10 cells of 40 px. |

**Concepts.**
- *One camera for SYSTEM and ORBIT.* It's a single 3D-projected scene; REFINE moves the camera
  from the *overview* pose to the *lock* pose, then *approach* hands over to the globe. No
  rebuild, so the fly-in is continuous.
- *Pixel density rule.* Bodies are never scaled. Each frame a body's diameter is computed as
  `focal × true_diameter / distance` and the sprite is **redrawn** at that pixel size.
  Depth order is `z_index` from distance.

⚖️ **Decisions.**
- Landing is always on Terra (North Pole or Fjord Peninsula). Other planets show a scan note.
- The trail map shows places but hides routes until reached (your Dec 13 ask).
- BACK jumps to the previous stage instead of flying the camera in reverse.
- The control room is a code-drawn placeholder; a painted room or 3D room is future work.

➕ **Extend here.** New stage: add to `MapScreen`'s stage list. Painted room: replace
`control_room_backdrop.gd`. Icon art: swap `MapIcons` for a sprite atlas keyed by the same names.

---

## 5. Space: solar system, orbit view, sun, stars, lighting

| Asteroid belt and orbit lock | Sun flare presets | Starfield presets | Planet lighting phases |
|---|---|---|---|
| ![](media/walkthrough/belt_overview_and_lock.png) | ![](media/walkthrough/flare_presets_x2.png) | ![](media/walkthrough/presets_x2.png) | ![](media/walkthrough/lighting_bench_x2.png) |

```mermaid
flowchart TB
    SEED[world seed] -->|solar_system| SSG[SolarSystemGen<br/>star + planets, small → large outward,<br/>Terra always included]
    SSG --> OV[OrbitView<br/>3D projection each frame]
    OV --> OPD[OrbitPathDraw<br/>orbit lines]
    OV --> OTD[OrbitTrailDraw<br/>Terra's wind streak]
    OV --> ABD[AsteroidBeltDraw ← AsteroidBelt]
    OV --> PS[PlanetSprite × n<br/>Deep-Fold pixel_planets]
    OV --> STS[StarSprite]
    OV --> LFD[LensFlareDraw ← LensFlareShape preset]
    OV --> SF[Starfield ← StarfieldStyle]
    PL[PlanetLighting<br/>planet_lighting.tres] --> PS & PG[PlanetGlobe] & RIM[PlanetRimLight<br/>rim + eclipse corona]
```

| File | Does |
|---|---|
| `world/solar_system/solar_system_gen.gd` | Picks the planets from the `solar_system` stream. |
| `world/solar_system/orbit_view.gd` | SYSTEM and ORBIT stages: projects every body, orbit, rock and flare each frame; the draw nodes only draw. |
| `orbit_path_draw.gd`, `orbit_trail_draw.gd` | Dotted orbit lines; Terra's motion streak. |
| `asteroid_belt.gd`, `asteroid_belt_draw.gd` | Seeded belt of real orbiting rocks (+ a few large selectable ones). Replaced the old screen-edge drift. |
| `star_sprite.gd`, `shaders/star.gdshader` | The star's boiling surface and corona. |
| `lens_flare_draw.gd`, `flare_shapes/lens_flare_shape.gd` (+ `.tres` presets, `flare_preview.tscn`) | Glow + shape (rays, halo, dashes, sparkles). Preset seeded or picked in Settings (`sun_flare_mode`). |
| `starfield/starfield.gd/.gdshader`, `starfield_style.gd` (+ presets, preview) | Stars planted in 3D space so they turn with the camera; twinkle. Settings `starfield_mode`. |
| `planet_sprite.gd` | One planet drawn live at any pixel size. Earth-like uses `shaders/pixel_planet.gdshader` sampling the real terrain map; others use a Deep-Fold type. |
| `pixel_planets/*` | Vendored [Deep-Fold Pixel Planets](https://github.com/Deep-Fold/PixelPlanets) (MIT): DryTerran, GasPlanet, GasPlanetLayers, IceWorld, LandMasses, LavaWorld, NoAtmosphere, Rivers, Star, Asteroids. |
| `shaders/pixel_variant.gdshader` | Variants of the pixel planet look. |
| `globe/planet_globe.gd` + `globe_*.gdshader` | PLANET stage: real 3D layered spheres (surface, atmosphere, grid, outline, flight path), rendered as pixel art. `globe_check.gd` screenshots it. |
| `lighting/planet_lighting.gd` + `.tres`, `planet_rim_light.gd`, `planet_rim.gdshader`, `lighting_preview.tscn` | How the star lights planets: 3D sun phase, rim light, eclipse corona. Settings `planet_light_mode`. |
| `world/planets/{cinder,dust,rime,vesta_major,terra}/planet.tres` | `PlanetInfo` per planet (look enum, system seed/index, regions). |
| `tools/build_solar_system.gd` | Rewrites the starting planets' `.tres` files. |

⚖️ **Decisions.**
- Planets ordered smallest to largest outward, which usually makes Terra the outer rocky planet.
  If you want Terra in a temperate middle slot, change the rule in `SolarSystemGen`.
- The lens flare is a 2D overlay and isn't hidden when Terra passes in front of the sun.
- Only background planets vary Pixel Planets types; all are meant to be visitable later.
- Lighting "cheats" (e.g. *Close-up light* `planet_stage_min_z`) bend physics for readability.

➕ **Extend here.** New flare or sky: save a new `LensFlareShape`/`StarfieldStyle` `.tres`. New
planet kind: a `PlanetInfo.Look` value (append at the end) + a `PlanetSprite` branch. Make another
planet landable: give its `planet.tres` a region (see ch. 6).

---

## 6. Planets, terrain generator and region maps

| Terrain pipeline concept | Region overview (150 m) |
|---|---|
| ![](media/walkthrough/concepts_terrain_pipeline_7.png) | ![](media/walkthrough/terrain_overview_150m.png) |

```mermaid
flowchart LR
    PP[PlanetProfile<br/>sea level, continents, climate, ice] --> TG["TerrainGenerator.sample(lon, lat)<br/>height + biome"]
    SEED[terrain:&lt;id&gt; stream] --> TG
    TG --> TM[TerrainMap<br/>equirectangular grid] --> PS[PlanetSprite texture]
    TG --> PT[PolarTerrain<br/>azimuthal pole view]
    TG --> RM[RegionMap<br/>REGION + SITE images]
    TG --> P3[PlanetTerrain3D<br/>3D ground]
    BI[Biomes table] -.-> TG & P3 & RM
```

| File | Does |
|---|---|
| `world/solar_system/terrain/terrain_generator.gd` | Samples an Earth-like surface on the unit sphere: `sample(lon, lat)` → height, biome. The single truth for terrain. |
| `terrain/planet_profile.gd` | The planet's terrain recipe. |
| `terrain/terrain_map.gd` | A sampled grid (lon/lat cells) used for textures. |
| `terrain/biomes.gd` | Shared biome constants so a biome looks and behaves the same everywhere. |
| `world/planets/terra/polar_terrain.gd` | Top-down view of the north pole from the same generator. |
| `world/solar_system/map/region_map.gd`, `map_check.gd` | Wall-screen REGION and SITE images. |
| `systems/world/planet_info.gd` | Links generator and game: look, seed/index, regions. |
| `systems/world/region_info.gd` | A playable area: lon/lat, short name, scene, landmark templates, `generated` toggle, `make_trail_map(planet, seed)`. |
| `systems/world/season_info.gd` + `data/seasons/*.tres` | Spring/summer/fall/winter: sun and sky, event shifts (polar night, midnight sun). |
| `world/planets/terra/regions/polar_trail/region.tres`, `.../fjord_peninsula/region.tres` | Terra's two regions; both use `trail_world_3d.tscn`. |

**Concepts.** *Same ground everywhere.* The spinning planet, the polar map, the site map and the
3D world all sample one `TerrainGenerator`, so they agree. Coordinates: lon in [-π, π) east = +x,
lat in [-π/2, π/2] north = up.

⚖️ **Decisions.** All planet profiles are Earth-like for now. `RegionMap` copies the height
formula instead of calling a shared `ground_at` (a known duplication to remove). "Terrain comes
first": landmarks fit around generated lakes and features, not the other way round.

➕ **Extend here.** New region: a folder under `world/planets/<planet>/regions/<id>/` with a
`region.tres` (lon/lat, templates); it appears on the REGION map. New planet profile: a
`PlanetProfile` with different numbers. Seasons affecting gameplay: read `GameState.season`
in `RoverTravel`/`EventDeck` (backlog).

---

## 7. Game data and the trail rules

![Site map before and after route pathing](media/walkthrough/site_map_before_after_seed42_x2.png)

```mermaid
classDiagram
    class RegionInfo {
        landmark templates
        generated
        make_trail_map()
    }
    class TrailGenerator {
        build(seed)
    }
    class LandmarkTemplate {
        name icon biomes text
    }
    class TrailMap {
        places
        edges
        path_of(edge)
    }
    class Landmark {
        id icon grid pos description scene_path
    }
    class TrailEdge {
        from to distance_km path
    }
    class RoutePlanner {
        A* over slope + biome cost
    }
    class EventDeck {
        chance per km
        events
    }
    class TravelEvent {
        text with crew
        weight
        biome filter
        supply effects
    }
    class QuestionBank {
        questions
        reward
    }
    RegionInfo --> TrailGenerator
    TrailGenerator --> LandmarkTemplate
    TrailGenerator --> TrailMap
    TrailMap "1" *-- "many" Landmark
    TrailMap "1" *-- "many" TrailEdge
    RoutePlanner --> TrailEdge : fills path
    EventDeck *-- TravelEvent
```

| File | Does |
|---|---|
| `systems/travel/trail_generator.gd` | Depot at the pole (map centre), crash sites on a seeded ring near the edge, points of interest on free cells whose biome matches a template. Each place gets 1-3 one-way trails to places closer to the depot: no loops; everything reaches the goal. |
| `systems/travel/route_planner.gd` | Plans each trail's road: A* (`AStarGrid2D`) over a cost grid of slope and biome (cliffs > 0.45 m/m cost 4x, open water blocked), seeded wander (`route_paths`), then corner shortcuts. Tunables at the top of the file. |
| `systems/travel/trail_map.gd`, `landmark.gd`, `trail_edge.gd` | The assignment's adjacency list as data, validated for loops and dead ends. |
| `systems/travel/landmark_template.gd` + `data/landmark_templates/*.tres` (18) | Kinds of place: depot, 4 crash biomes, ice shelf, herds (walrus, caribou, muskox, seals), research station, valley, cliff, ravine, fossil bed, dome habitat, fjord fuel cache, frozen lake. |
| `systems/travel/rover_travel.gd` | Drives one leg along `TrailEdge.path`, rolls the event deck once per km, emits `arrived`. Pure logic. |
| `systems/events/event_deck.gd`, `travel_event.gd`, `.../polar_trail/event_deck.tres` | Weighted events; chance per km (assignment's 1/40 per 2 km = 1/80 per km). |
| `systems/quiz/question_bank.gd`, `quiz_question.gd`, `.../polar_trail/question_bank.tres` | 32 questions; 10 food + 5 water per correct, +1 equipment for perfect (from the assignment). |
| `systems/inventory/inventory.gd`, `supply_type.gd`, `data/supplies/*.tres` | Food, water, fuel, oxygen, equipment: amount, bulk, price, colour. |
| `systems/crew/crew_role.gd`, `data/crew_roles/*.tres` | Scientist, Historian, Ship Engineer (starting funds kept for the economy). |
| `systems/crew/field_journal.gd` | The run's journal (`GameState.journal`): sightings, finds, repairs. |
| `.../polar_trail/trail_map.tres`, `landmarks/` | The original hand-made assignment map (used when `RegionInfo.generated` is off). |
| `tools/port_assignment.gd` | Rebuilt these resources from the Assignment 6 source. |

⚖️ **Decisions.**
- **One-way trails toward the depot.** Guarantees a finishable run with no loops, but you can
  never backtrack. To allow exploring, relax the "closer to depot" rule in `TrailGenerator`.
- **Driving doesn't use supplies and there's no fail state yet.** Supplies change only through
  events and the quiz. This is the biggest gameplay gap (on the backlog as supply drain).
- **The shop is parked**; a bidding stage will replace it. `price` and `starting_funds` are kept.
- Quiz rewards copied 1:1 from the assignment.

➕ **Extend here.** Supply drain: use `RoverSpec.fuel_per_km` and daily rations in `RoverTravel`,
emit a fail signal on `EventBus`. Role-specific events: add a `roles` filter to `TravelEvent`.
New place type: a `LandmarkTemplate` `.tres` (+ optional `assets/models/props/<icon>.tscn`).

---

## 8. The 3D trail world

| At a stop (Micro) | Macro route choice | Graded road |
|---|---|---|
| ![](media/07_trail.png) | ![](media/walkthrough/macro_route_choice.png) | ![](media/walkthrough/trail3d_road_1.png) |

![Fjord Peninsula trail](media/walkthrough/fjord_trail_3d.png)

```mermaid
sequenceDiagram
    participant TW as trail_world_3d.gd
    participant TM as TrailMap
    participant HUD as TrailHud
    participant RT as RoverTravel
    participant CAM as CameraRig
    TW->>TM: trails out of current place
    alt several trails
        TW->>CAM: Macro (look at choices)
        TW->>HUD: ask route
        HUD-->>TW: chosen edge
    end
    TW->>CAM: travel camera
    TW->>RT: drive(edge)
    loop each km
        RT->>RT: roll EventDeck
        RT-->>HUD: travel_event toast, supplies change
    end
    RT-->>TW: arrived
    TW->>CAM: Cabin / stop camera
    TW->>HUD: arrival text (NarrativeFill), quiz offer
    TW->>TW: depot? finish : next leg
```

| File | Does |
|---|---|
| `world/planets/terra/regions/polar_trail/trail_world_3d.gd/.tscn` | The region scene. Builds terrain, props, rover and crew under saved holder nodes; runs the loop (`_next_leg`, `_drive`, `_on_arrived`). Camera group exports: `travel_camera` etc. |
| `.../polar_trail/polar_trail.gd/.tscn` | The older 2D hologram-map version of the same loop, kept for reference. |
| `world/terrain/region_terrain_3d.gd` | Fallback ground mesh when the Terrain3D extension isn't loaded. Same API (`height_at`, `map_to_world`, `px_per_m`, `keep_clear`). |

⚖️ **Decisions.** Region is 2.56 x 1.6 km at people scale (your "orders of magnitude bigger"
ask), so legs are hundreds of metres to kilometres; drive speed and framing at that scale are
still to be tuned. Same isometric angle for driving and future character scenes ("one iso
angle, two observers").

➕ **Extend here.** Landmark interiors: set `Landmark.scene_path` and load it on arrival.
Second game loop (on-foot crew): reuse `PixelWorldView` + `CameraRig` with a crew controller.

---

## 9. Rendering and cameras

| Micro camera | Texel snapping / cabin | Crew in game |
|---|---|---|
| ![](media/walkthrough/report_r_micro.png) | ![](media/12_cabin.png) | ![](media/10_crew.png) |

```mermaid
flowchart LR
    W[3D world under PixelWorldView.world] --> SV[SubViewport 640x360<br/>Forward+]
    CR[CameraRig<br/>Micro / Macro / Cabin] --> SV
    SV --> OUT[outline_material quad<br/>1 px depth outline + normal highlight]
    OUT --> TS[texel_shift.gdshader<br/>sub-texel offset]
    TS --> UP[shown 1:1, nearest,<br/>integer window scale]
    PM[PixelMaterials] -->|toon_shader, Shadow_grass, Water2| W
```

| File | Does |
|---|---|
| `world/render/pixel_world_view.gd/.tscn` (`PixelWorldView`) | Renders the world into a 640x360 SubViewport, nearest filter, no scaling. 48 px/m at zoom 1 (trail drives at zoom 2). HUD in the 120 px band below. |
| `world/render/camera_rig.gd` (`CameraRig`) | **Micro**: close orthographic iso (pitch -30°, yaw 45°). **Macro**: wide perspective travel shot orbit-locked to the rover, facing the next objective (starts as a 2° lens far away and dolly-zooms in). **Cabin**: drops through the open roof to the rover's `Cam_Interior`. Valley clipping (`clip_in_front`, `clip_margin_m`) cuts ridges between the camera and the rover. |
| `world/render/texel_shift.gdshader` | Camera snaps to whole texels; the leftover sub-texel offset is applied in screen space so motion stays smooth without shimmer. |
| `world/render/pixel_materials.gd` | The only way world content gets materials: wraps your shaders. |
| `assets/shaders/toon_shader`, `outline_material`, `Shadow_grass`, `Water2` (+ `Water`, `grass`, `wind`, `pixelate.tres` unused yet) | Your shader stack (3-cut toon, outline, grass billboards, toon water with shore foam). |
| `tests/camera_check.gd` | Micro/Macro shots, blend, snapping (Vulkan). |

**Concepts.** *3D pixel art* (after davidhol.land): low-poly models, flat/toon lighting, render at
low resolution, upscale with no filtering, outline from depth. *Texel snapping*: an orthographic
camera moving by fractions of a texel makes every edge crawl; snapping to whole texels removes
it, and the shift shader hides the steps.

⚖️ **Decisions (locked until your next playtest).** 640x360 render, 30° pitch, 48 px/m, 76 px
crew; stretch mode `canvas_items` with integer scale. Open: the 14 m haul truck overfills Micro
at zoom 1 (#43), cabin framing mostly shows a dark wall (#42), Macro looks at the end of the leg
rather than a few hundred metres along a curving road.

➕ **Extend here.** New shot: add a mode to `CameraRig` and a hook in `trail_world_3d.gd`.
New post effect: a pass in `PixelWorldView`, applied through `PixelMaterials`.

---

## 10. Terrain3D ground, roads and scatter

| File | Does |
|---|---|
| `world/solar_system/world/planet_terrain_3d.gd` (`PlanetTerrain3D`) | Builds the region as [Terrain3D](https://github.com/TokisanGames/Terrain3D) 1.1.0 ground on a worker thread from Terra's polar terrain. `keep_clear` levels pads at stops; `grade_path` grades roads along `RoutePlanner` polylines. Gives Terrain3D a stand-in camera focus so the ground under the rover isn't drawn at the coarsest LOD. |
| `world/solar_system/world/terrain_scatter.gd` | Trees, rocks, grass and snow tufts streamed in rings around `focus_point()`. |
| `world/solar_system/world/terrain_style.gd` | Art & Design's terrain look as data: texture slots, 4-step colour ramps, biome mapping. |
| `world/solar_system/world/prop_meshes.gd` | Code-built low-poly rocks/trees for scatter. |
| `world/solar_system/tests/planet_terrain_check.gd` | Headless terrain + scatter check. |
| `addons/terrain_3d/` | The vendored plugin (111 files). |

⚖️ **Decisions.** Polar balance snow 55 / sea ice 15 / tundra 20 / rock 10, near-flat biome
textures (fixes the "camo" look QA saw). Scatter still uses leafy tufts; snow and lichen tufts
are planned.

➕ **Extend here.** Lake ice textures for generated lakes, snow/lichen tufts in `TerrainScatter`,
weather and whiteout (scene lighting), seasonal ground via `SeasonInfo`.

---

## 11. Props, models and the Blender pipeline

| Crew (8 directions) | Rover cutaway | Fuel depot |
|---|---|---|
| ![](media/walkthrough/previews_crew3d_8dir_x3.png) | ![](media/walkthrough/previews_rover_cutaway_x2.png) | ![](media/11_depot.png) |

```mermaid
flowchart LR
    DOC[Art & Design design doc<br/>docs/design/polar_trail/*.md] --> PY[Blender Python<br/>tools/character-pipeline/build_*.py]
    PY --> BL[source_art/*.blend]
    PY --> GLB[assets/models/props/*_mesh.glb<br/>+ _TEX_*.png]
    GLB --> TSCN["&lt;icon&gt;.tscn (palette_prop.gd)"]
    TSCN --> PF[PropFactory: icon → model,<br/>else primitive / ArtProps]
    PF --> TW[trail world]
```

| File | Does |
|---|---|
| `world/props/prop_factory.gd` | One prop per landmark icon. Uses `assets/models/props/<icon>.glb/.tscn` if it exists, else a primitive stand-in. |
| `world/props/art_props.gd`, `art_palette.gd` | Palette-true primitive props from the design docs; the 33-colour master palette (`ArtPalette.CRATES` = supply colours). |
| `assets/models/props/*.tscn` + `*_mesh.glb` | Depot megastructure + outbuilding, landing site, research station, dome habitat, frozen lake, rover; primitive wrappers for cliff, crash, herd, ice shelf, ravine, valley. |
| `assets/models/props/palette_prop.gd`, `rover_model.gd`, `art_prop.gd` | Give every surface the shared toon material in its palette colour; `Light_<COLOUR>_<n>` markers become lights; rover has `set_cab_open`. Rover gate turns to `Rover_Stop`. |
| `assets/models/crew/crew_model.gd` + `*.glb` | `CrewModel`: loads a role's glb (Quaternius base), toon material, idle/walk/run loops. |
| `tools/character-pipeline/` | `build_crew.py`, `build_rover.py`, `build_depot.py`, `build_locations.py`, `build_stub.py`, `render_pixel.py` (8-dir sprite sheets), `render_locations.gd` (map icons), helpers. README has the recipe. |
| `source_art/` (`.gdignore`) | `.blend` sources for crew, rover, depot, locations. |
| `docs/pipeline/asset_spec.md` | Budgets and naming for models. |

⚖️ **Decisions.** Every model is generated by code (edit + re-run), not hand-sculpted, so it's
reproducible but less organic. Crew bodies per role are a guess (female Scientist, bearded male
Historian, male Engineer). The depot is a storm-hidden megastructure. Rover blueprint in the
diagnostics is still the older 5 m truck.

➕ **Extend here.** Any new prop: drop `assets/models/props/<icon>.tscn`, no code. Settlement
ruins (dome, cylinder habitat, brutalist blocks) are designed but not modelled. Polar bear rig +
walk cycle. Project the diagnostics UI onto the cabin's `Screen_Diag` quad.

---

## 12. Rover, inventory and diagnostics

![Rover diagnostics](media/09_diagnostics.png)

```mermaid
classDiagram
    Inventory <|-- RoverCargo
    RoverCargo --> RoverSpec : bays from
    RoverSpec *-- CargoBay
    RoverCondition ..> RoverSpec : roll(spec, seed)
    class Inventory {
        add()
        remove()
        totals
    }
    class RoverCargo {
        bay_of()
        space_for()
        fits(lot)
        stow_lot(lot)
        value_of(lot)
        bay_changed
    }
    class RoverSpec {
        bays
        speed
        fuel_per_km
        seats
        rations
        battery
        heater
        radio
    }
    class CargoBay {
        id
        capacity
        accepts
        priority
    }
    class RoverCondition {
        wheel wear_x8
        hull
        battery
        call sign
    }
```

| File | Does |
|---|---|
| `systems/rover/rover_spec.gd` + `data/rovers/expedition_8x8.tres` | Bays (galley, water tank, O2 rack, port/starboard fuel, equipment bay, roof rack) and capabilities. |
| `systems/rover/cargo_bay.gd` | One bay: capacity, accepted supplies, fill priority. |
| `systems/rover/rover_cargo.gd` | Totals fill bays by priority; removals empty the roof rack first. `enforce_capacity` turns supplies away and fires `EventBus.cargo_overflowed`. Bidding hooks: `space_for`, `fits`, `lot_overflow`, `stow_lot`, `value_of`. |
| `systems/rover/rover_condition.gd` | Seeded wear (`rover` stream). |
| `ui/rover_diagnostics/rover_diagnostics.gd/.tscn` | Tab/I: CARGO, DRIVE, LIFE SUPPORT, POWER pages in a hologram `CanvasGroup`. `@tool`: previews the Scientist's loadout (seed 1405) in the editor. |
| `ui/rover_diagnostics/rover_blueprint.gd`, `cargo_bay_slot.gd` | Line-drawn x-ray of the truck; one slot per bay matched by `bay_id`. |

⚖️ **Decisions.** A full rover silently drops extra with a toast (the bidding stage may want to
ask instead). Wear is shown but never changes during a run yet. Bulk numbers: food/water 0.25,
fuel 0.5, oxygen 1, equipment 2.

➕ **Extend here.** Bidding stage (all hooks ready). Wear effects: slow the rover in `RoverTravel`,
Engineer repairs via `FieldJournal`. Another rover: a new `RoverSpec` `.tres`.

---

## 13. Trail HUD, narrative and quiz

![HUD bench](media/walkthrough/hud_bench.png)

| File | Does |
|---|---|
| `ui/hud/trail_hud.gd/.tscn` (`TrailHud`) | All trail UI in the 640x120 band under the world: heading, event toast, supplies bar, route choice, landmark arrival, expedition menu, quiz, finish screen. Popups rise at most `panel_max_rise` px into the world. |
| `systems/narrative/narrative_text.gd` + `data/narrative/narrative.tres` | All fixed copy (report, prompts, route lines, finish screens) with tokens `{leader}`, `{crew}`, `{role}`... |
| `systems/narrative/narrative_fill.gd` | Fills tokens; builds arrival text = template description + a role line + the real trails onward. |
| `ui/theme/pixel_text_theme.tres`, `assets/fonts/` | Silkscreen 8 body, Press Start 2P 8 headings (`Heading`, `HeadingButton` variations). Native 8 px, no size overrides. |

⚖️ **Decisions.** One "field journal" voice, short lines. Quiz pays out once per stop. Bay and
stat captions are placeholder copy.

➕ **Extend here.** Codex entries per animal/fossil already exist as `fg_*.tres`; quiz rewrite with
sources; role-specific events (`roles` filter); copy for the ORBIT prompt and depot reveal.

---

## 14. Art direction

![Palette](media/walkthrough/concepts_palette.png)

| File | Does |
|---|---|
| `docs/design/style_guide.md` | Arctic style guide v1: 33-colour palette, density rules, lighting, UI. |
| `docs/design/terrain_look.md` | Terrain ramps and biome balance (feeds `TerrainStyle`). |
| `docs/design/polar_trail/*.md` | One design doc per location (depot, landing site, station, dome, frozen lake): parts lists and budgets for Modelling. |
| `assets/concepts/` | Concept images (polar_trail, props, style). |
| `tools/concept_art/` | Python scripts that paint the concepts from the palette. |
| `world/props/art_palette.gd` | The palette in code. |

⚖️ **Luke's answered decisions** (from the panel): brutalist/habitat refs are the **old
settlement** (ruins to scavenge and shelter in); the **depot is a megastructure** revealed from a
storm; **landing sites are spread around the continent**; **terrain first**, landmarks fit
around it; **one iso angle, two observers**.

---

## 15. Tests, tools and performance

| File | Run | Does |
|---|---|---|
| `tests/run_checks.gd` | `godot --headless --path . -s tests/run_checks.gd` | **The gate.** Validates all data, seed determinism, regions, main menu, codex pages; drives full runs to the depot. Must print `All checks passed.` |
| `tests/qa_matrix.gd` | headless | 46 seeds x every landing site, with save/load. |
| `tests/qa_playtest.gd` | xvfb + Vulkan | Plays with real clicks and keys; records frames; 12,000-frame watchdog. |
| `tests/camera_check.gd`, `tests/art_props_render.gd` | Vulkan | Camera shots; props through the pixel camera. |
| `world/solar_system/tests/*`, `globe/globe_check.gd`, `map/map_check.gd` | headless / Vulkan | Solar system, terrain, globe, map checks. |
| `tools/bake_scenes.gd` | headless | Regenerates saved scenes from `build_default_nodes()` (overwrites hand edits: change the build function too). |
| `tools/perf_probe.gd` | xvfb | Frame/script/GPU ms per stage, JSON out. Your PC baseline is in the performance guide. |
| `tools/readme_shots.gd` | xvfb + Vulkan | Re-renders the README screenshots into `docs/media/`. |
| `tools/build_solar_system.gd`, `tools/port_assignment.gd` | headless | Data builders. |
| `export_presets.cfg` | | Windows export. Keep `export/convert_text_resources_to_binary=false` or quiz answers vanish. |

⚖️ **Decisions.** Checks are custom `SceneTree` scripts, not a unit-test framework (GUT): zero
dependencies, but no per-test reporting. Cloud Vulkan (llvmpipe) crashes on Terrain3D through
perspective cameras, so Macro/Cabin have only been seen on your GPU.

---

## 16. Repo, teams and docs

```mermaid
flowchart TB
    L[Luke] --> C[Coordinator<br/>project chat]
    C --> I[Integration & Systems<br/>merge gate]
    C --> PT[Planets & Terrain] & CR[Camera & Rendering] & MO[Modelling] & AD[Art & Design]
    C --> NS[Narrative & Science] & RI[Rover & Inventory] & PF[Performance] & QA[QA & Playtest]
    PT & CR & MO & AD & NS & RI & PF & QA -->|PR + peer review| I
    I --> GB[claude/godot-base] --> MAIN[main]
    I -.->|Remote Control| PC["F:\Projects\Polar-Adventures"]
```

| Path | Does |
|---|---|
| `CLAUDE.md` | 14-line pointer for Claude sessions. |
| `docs/CONTEXT.md` | Single source: map, owners, conventions, gotchas, recipes. |
| `docs/architecture.md` | How systems fit (shorter than this walkthrough). |
| `docs/workflow.md` | Builds, releases, bundles, updating your PC folder. |
| `docs/departments/<team>/README.md` + `inbox/` | Each team's guide and cross-team notes. |
| `docs/reports/<team>.md` | What each team shipped and why. |
| `docs/wiki/` + `.github/workflows/wiki-sync.yml` | GitHub wiki pages, synced on push. |
| `docs/backlog.md` | Maps the old backlog to GitHub issues. |
| `README.md`, `docs/README.md`, `docs/media/` | Public front page, docs index, images. |
| `CREDITS.md` | Third-party licences (Godot, Terrain3D, Pixel Planets, Quaternius, fonts, Game-icons.net). |
| `project.godot` | Autoloads, input map (`rover_diagnostics` = Tab/I), Forward+, 640x480 window, `canvas_items` stretch. |

---

## 17. Decision index and feature map

### Decisions you might want to revisit

| # | Decision | Where to change it |
|---|---|---|
| 1 | Saves store only the seed, not the generated world | `core/save_system.gd` |
| 2 | Trails are one-way toward the depot (no backtracking) | `systems/travel/trail_generator.gd` |
| 3 | Driving uses no supplies; no fail state | `systems/travel/rover_travel.gd` |
| 4 | Shop parked, bidding stage planned | `systems/rover/rover_cargo.gd` hooks |
| 5 | Always land on Terra; other planets scan-only | `systems/world/planet_info.gd`, planet `.tres` |
| 6 | Planets sorted small → large outward (Terra ends up outer) | `world/solar_system/solar_system_gen.gd` |
| 7 | Locked render: 640x360, 30°, 48 px/m, 76 px crew | `world/render/pixel_world_view.gd`, `camera_rig.gd` |
| 8 | Macro camera looks at the end of the leg | `world/render/camera_rig.gd` |
| 9 | Overflowing cargo is dropped with a toast | `RoverCargo.enforce_capacity` |
| 10 | Wear never changes during a run | `systems/rover/rover_condition.gd` |
| 11 | Models generated by Blender Python, not hand-made | `tools/character-pipeline/` |
| 12 | Crew body per role is a guess | `tools/character-pipeline/build_crew.py` |
| 13 | Quiz rewards copied from the assignment | `question_bank.tres` |
| 14 | BACK on the wall screen jumps, no reverse flight | `ui/incident_report/map_screen.gd` |
| 15 | Lens flare drawn over Terra during transits | `world/solar_system/lens_flare_draw.gd` |
| 16 | Control room is a code-drawn 2D placeholder | `ui/incident_report/control_room_backdrop.gd` |
| 17 | Custom check scripts instead of a test framework | `tests/` |

### Where new features plug in

```mermaid
mindmap
  root((Extend))
    Content as data
      LandmarkTemplate .tres
      TravelEvent in event_deck
      QuizQuestion
      CodexPage
      RoverSpec / SupplyType
      Region folder
      Flare / Starfield presets
    Systems
      Supply drain + fail state
      Bidding stage
      Wear effects + repairs
      Season effects
      Load / Continue
      Role-specific events
    World
      Landmark interiors via scene_path
      Settlement ruins props
      Other landable planets
      Weather and whiteout
    Presentation
      Painted or 3D control room
      Cabin screens show diagnostics
      Hero shots at the iso angle
```

Open issues on GitHub track each of these: <https://github.com/luke-grundy/polar-adventures_extendo-mag/issues>.
