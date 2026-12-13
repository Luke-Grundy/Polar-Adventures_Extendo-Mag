# Architecture

## Layers, top to bottom

1. **Solar system** (`world/solar_system/`): star, planets and moons from the pixel solar system generator. Picking a planet's moon is how you enter a planet.
2. **Planet** (`world/planets/<id>/planet.tres`, a `PlanetInfo`): which generated planet this is (`system_seed`, `planet_index`) and the regions on it.
3. **Region** (`regions/<id>/region.tres`, a `RegionInfo`): a playable area at a lon/lat on the planet, with its own scene and data. Polar Adventures is `terra/polar_trail`.
4. **Landmark scenes** (optional, `Landmark.scene_path`): detailed scenes for a single place, built later by World & Level.

## Opening: the incident report

`ui/incident_report/` is the main scene. A placeholder 2D control room (`control_room_backdrop.gd`) holds a 400x300 wall screen (a SubViewport running `MapScreen`) and the report form. `MapScreen` narrows the landing site in four steps, each a zoom:

1. **System**: the star and every `PlanetInfo`, orbiting. Earth-like planets use the generator's `pixel_planet.gdshader` with their real terrain; the others use `pixel_variant.gdshader` (lava, ice, ringed gas giant, barren, dry). The landable planet blinks BEACON.
2. **Planet**: Terra turns until the region's lon/lat faces the screen, with the lat/lon grid on.
3. **Region**: `PolarTerrain` renders the north pole top-down from the same `TerrainGenerator`, with an 8x8 square grid and the region outlined.
4. **Site**: the region's crop of that polar image with the trail map's 16x10 grid (`GridRef`, 40 px cells). A freshly generated survey shows the crash sites and small icons for points of interest, but not the routes. Pick a crash site, or RESCAN for a new survey.

## Generated trail maps

`RegionInfo.make_trail_map(planet, seed)` runs `TrailGenerator` with the region's `LandmarkTemplate`s (`data/landmark_templates/`). It places the depot on the pole, crash sites along the bottom rows, and points of interest on free grid cells whose terrain biome matches a template (walrus herds on coasts, cliffs on mountains...). Every place gets one to three one-way trails to places closer to the depot, so there are no loops and everything reaches the goal. The same seed always gives the same map; saves store only `GameState.world_seed`. Turn `RegionInfo.generated` off to use the hand-made assignment map instead.

On the trail, every place shows as an icon (`ui/screen/map_icons.gd`), but a route only appears once the crew has reached the place it leaves from (`GameState.is_trail_known`).

## Hologram look

Screens are see-through blue holograms. `ui/screen/hologram.gdshaderinc` holds the look (cyan tint that keeps some original hue, dark areas see-through, scanlines, a travelling band, flicker, glitch rows). `hologram_texture.gdshader` applies it to the wall screen's SubViewportContainer; `hologram_group.gdshader` applies it to the trail map's CanvasGroup, with the control room drawn behind. Panels and buttons get the matching translucent cyan from `ui/theme/polar_theme.tres`.

Submitting fills `GameState`, zooms the screen to full view and loads the region scene, which uses the same terrain crop, grid and `CrtOverlay`, so the trail reads as the same screen.

## Data flow

- `DataRegistry` loads everything under `data/` and every `world/planets/*/planet.tres` at start-up. Drop in a new `.tres` and it appears; no code change.
- `GameState` holds the current run (crew, role, season, inventory, planet, region, current landmark, visited). `SaveSystem` writes it to `user://save.json`.
- `EventBus` carries game-wide signals: `planet_selected`, `region_entered`, `landmark_reached`, `travel_event`, `journey_finished`.

## Polar trail loop (the assignment's stage B)

`polar_trail.gd` asks `TrailMap` for trails out of the current place. One trail: drive it. Several: `TrailHud` asks the player. `RoverTravel` moves along the edge, rolls the region's `EventDeck` once per km, and emits `arrived`. The HUD shows the landmark text, and the loop repeats until the goal.

## Kept from the assignment

| Assignment | Here |
|---|---|
| `trail_map` adjacency list | `TrailMap` with `Landmark` + `TrailEdge` resources, validated for loops and dead ends; generated per run by `TrailGenerator`, or the original hand-made map |
| supplies dictionary | `Inventory` + `SupplyType` resources |
| character classes | `CrewRole` resources (funds kept for when the store returns) |
| `random_events` with RANDOM_NAME | `EventDeck` of `TravelEvent` with `{crew}`, weights, biome filters, supply effects |
| landmark descriptions file | `Landmark.description` (future codex/journal) |
| quiz file and reward | `QuestionBank` with the same reward (10 food + 5 water per correct, +1 equipment for perfect) |
| DEBUG_MODE argument | `Debug` autoload, `-- --debug-mode` or F3 |

## Stripped or parked

Terminal menus and Y/N loops, the store checkout (parked; `SupplyType.price` and `CrewRole.starting_funds` keep the numbers), name-cleaning string functions, base-module drawing calls, the title border.

## 3D trail world

The trail is a 3D world seen through an isometric orthographic camera and drawn as 3D pixel art
(after davidhol.land's "3D pixel art rendering"):

- `world/render/pixel_world_view.gd` (`PixelWorldView`): renders the 3D scene into a 640x360
  SubViewport shown 1:1 with nearest filtering (Art & Design spec: 1 m = 48 px at zoom 1; the
  trail drives at zoom 2). Camera orthographic, pitch -30, yaw 45, snapped to whole texels. The
  HUD sits in the 120 px band below.
- Render stack (Forward+): Luke's shaders in `assets/shaders/` via `PixelMaterials`:
  `toon_shader` (3 cuts) on terrain and props, `outline_material` on a quad in front of the camera
  (1 px depth outline + normal highlight), `Shadow_grass` billboards with the grass masks in
  `assets/textures/Grass Assets/` on tundra and green cells, `Water2` toon water with shore foam.
  `wind`, `grass` and `pixelate` are in the folder for later use.
- `world/terrain/region_terrain_3d.gd` (`RegionTerrain3D`): low-poly, flat-shaded terrain built
  from the same Terra polar terrain the incident report shows. It is a stand-in for the Terrain3D
  world; anything that replaces it only needs `height_at(map_pos)` and `map_to_world(map_pos)`.
- `world/props/prop_factory.gd`: places a prop per landmark icon. Modelling can drop
  `assets/models/props/<icon>.glb` (or `.tscn`) and it is used instead of the primitive stand-in.
- `world/planets/terra/regions/polar_trail/trail_world_3d.tscn`: the region scene. Same game loop
  and `TrailHud` as before; the old 2D hologram map (`polar_trail.tscn`) is kept for reference.

The incident report and control room stay 2D for now.
