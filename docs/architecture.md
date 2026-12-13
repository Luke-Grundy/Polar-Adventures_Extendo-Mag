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
4. **Site**: the region's crop of that polar image with the trail map's 16x10 grid (`GridRef`, 40 px cells). Pick a landing site.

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
| `trail_map` adjacency list | `TrailMap` with `Landmark` + `TrailEdge` resources, validated for loops and dead ends |
| supplies dictionary | `Inventory` + `SupplyType` resources |
| character classes | `CrewRole` resources (funds kept for when the store returns) |
| `random_events` with RANDOM_NAME | `EventDeck` of `TravelEvent` with `{crew}`, weights, biome filters, supply effects |
| landmark descriptions file | `Landmark.description` (future codex/journal) |
| quiz file and reward | `QuestionBank` with the same reward (10 food + 5 water per correct, +1 equipment for perfect) |
| DEBUG_MODE argument | `Debug` autoload, `-- --debug-mode` or F3 |

## Stripped or parked

Terminal menus and Y/N loops, the store checkout (parked; `SupplyType.price` and `CrewRole.starting_funds` keep the numbers), name-cleaning string functions, base-module drawing calls, the title border.
