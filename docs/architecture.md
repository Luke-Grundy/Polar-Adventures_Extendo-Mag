# Architecture

## Layers, top to bottom

1. **Solar system** (`world/solar_system/`): star, planets and moons from the pixel solar system generator. Picking a planet's moon is how you enter a planet.
2. **Planet** (`world/planets/<id>/planet.tres`, a `PlanetInfo`): which generated planet this is (`system_seed`, `planet_index`) and the regions on it.
4. **Region** (`regions/<id>/region.tres`, a `RegionInfo`): a playable area at a lon/lat on the planet, with its own scene and data. Polar Adventures is `terra/polar_trail`.
4. **Landmark scenes** (optional, `Landmark.scene_path`): detailed scenes for a single place, built later by Integration & Systems.

## Opening: the incident report

`ui/incident_report/` is the main scene. A placeholder 2D control room (`control_room_backdrop.gd`) holds a 400x300 wall screen (a SubViewport running `MapScreen`) and the report form. `MapScreen` narrows the landing site in five steps, each a zoom:

1. **System**: the star and the planets `SolarSystemGen` picks from the world seed (smaller planets closer to the star, depth-sorted as they orbit; Terra is always one of them). The landable planet blinks BEACON.
2. **Orbit**: locks onto Terra's orbit, the planet turning in front with the sun (lens flare) behind to one side, a dotted orbit path and a trail showing which way it moves.
3. **Planet**: Terra turns until the region's lon/lat faces the screen, with the lat/lon grid on.
3. **Region**: `PolarTerrain` renders the north pole top-down from the same `TerrainGenerator`, with an 8x8 square grid and the region outlined.
5. **Site**: the region's crop of that polar image with the trail map's 16x10 grid (`GridRef`, 40 px cells). A freshly generated survey shows the crash sites and small icons for points of interest, but not the routes. Pick a crash site, or RESCAN for a new survey.

## Generated trail maps

`RegionInfo.make_trail_map(planet, seed)` runs `TrailGenerator` with the region's `LandmarkTemplate`s (`data/landmark_templates/`). It places the fuel depot on the pole at the centre of the map, crash sites on a seeded ring around it near the map edge, and points of interest on free grid cells whose terrain biome matches a template (walrus herds on coasts, cliffs on mountains...). Every place gets one to three one-way trails to places closer to the depot, so there are no loops and everything reaches the goal. The map seed is the world seed's `"trail_map"` stream, so the same world seed always gives the same map; saves store only `GameState.world_seed`. Turn `RegionInfo.generated` off to use the hand-made assignment map instead.

On the trail, every place shows as an icon (`ui/screen/map_icons.gd`), but a route only appears once the crew has reached the place it leaves from (`GameState.is_trail_known`).

## Hologram look

Screens are see-through blue holograms. `ui/screen/hologram.gdshaderinc` holds the look (cyan tint that keeps some original hue, dark areas see-through, scanlines, a travelling band, flicker, glitch rows). `hologram_texture.gdshader` applies it to the wall screen's SubViewportContainer; `hologram_group.gdshader` applies it to the trail map's CanvasGroup, with the control room drawn behind. Panels and buttons get the matching translucent cyan from `ui/theme/polar_theme.tres`.

Submitting fills `GameState`, zooms the screen to full view and loads the region scene, which uses the same terrain crop, grid and `CrtOverlay`, so the trail reads as the same screen.

## The world seed

One number builds the whole world. `WorldSeed` (autoload, `core/world_seed.gd`) holds it; the
incident report's **World seed** field shows it and takes a number or any word (RESCAN rolls a new
one). `Seeds` (`core/seeds.gd`) derives a separate, stable 64-bit seed per named stream with a
SplitMix64 mix of the world seed and an FNV-1a hash of the stream name, so streams don't affect
each other and adding a stream never changes old ones. Streams: `solar_system`, `planet:<id>`,
`terrain:<id>`, `scatter:<id>`, `trail_map`, `report`, `events`, `quiz`, `narrative`, `rover`,
`camera`. A run copies the seed into `GameState.world_seed` and keeps generators for events, quiz
and narrative, whose states are saved so a loaded run continues identically.

## Data flow

- `DataRegistry` loads everything under `data/` and every `world/planets/*/planet.tres` at start-up. Drop in a new `.tres` and it appears; no code change.
- `GameState` holds the current run (crew, role, season, inventory, planet, region, world seed and its random streams, current landmark, visited). `SaveSystem` writes it to `user://save.json`; the trail map and rover wear are rebuilt from the seed on load.
- `EventBus` carries game-wide signals: `planet_selected`, `region_entered`, `landmark_reached`, `travel_event`, `journey_finished`.

## Rover inventory and diagnostics

The crew's supplies live in the rover. `GameState.inventory` is a `RoverCargo` (`systems/rover/`),
which extends `Inventory`, so everything that used the totals (events, quiz, saves, HUD) still works.
It also knows which cabin bay holds each unit:

- `data/rovers/expedition_8x8.tres` (`RoverSpec`): the blue 8-wheel truck. Its `bays` are `CargoBay`
  sub-resources (galley, water tank, O2 rack, port and starboard fuel tanks, equipment bay, roof
  rack) with a capacity in cargo space, the supplies they take (empty = anything) and a fill
  priority. It also holds the capabilities: speed, fuel per km, crew seats, daily rations, battery,
  heater, radio, and how worn parts can start.
- `SupplyType.bulk`: cargo space per unit (food and water 0.25, fuel 0.5, oxygen 1, equipment 2).
  Supply colours are Art & Design's crate colours (`ArtPalette.CRATES`).
- Totals going up fill bays in priority order; going down empties the roof rack first. With
  `enforce_capacity` on, a full rover turns supplies away and `EventBus.cargo_overflowed` fires
  (the HUD shows "Rover full: ...").
- `RoverCondition.roll(spec, seed)`: wheel, hull and battery wear plus the call sign, rolled from the
  world seed's `"rover"` stream (`GameState.rover_condition()`), so saves only need the seed.

`ui/rover_diagnostics/rover_diagnostics.tscn` is the diagnostics screen (Tab or I on the trail, or
the expedition menu). Left: `RoverBlueprint`, a top-down x-ray of the truck drawn in lines, with a
`CargoBaySlot` per bay (Blueprint/Bays, positioned in the editor, matched by `bay_id`). Right: one
page per tab: CARGO (selected bay, manifest), DRIVE (wheel wear, range), LIFE SUPPORT (days of food,
water and oxygen), POWER (battery, heater reserve, radio, hull). It sits in a `CanvasGroup` with the
hologram shader. Opened on its own (F6) or in the editor it previews the Scientist's loadout.

### Hooks for the bidding stage (replaces the shop; not built yet)

- `cargo.space_for(supply_id)`: units of a supply that still fit.
- `cargo.fits(lot)` / `cargo.lot_overflow(lot)`: check a lot (`{supply_id: amount}`) before bidding.
- `cargo.stow_lot(lot, preferred_bay)`: load a won lot; returns what didn't fit.
- `cargo.value_of(lot)`: list value from `SupplyType.price`; `CrewRole.starting_funds` is the purse.
- `cargo.bay_changed` / `EventBus.cargo_overflowed` for UI.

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
- Terrain: `PlanetTerrain3D` (`world/solar_system/world/`, Terrain3D 1.1.0) builds the region from
  Terra's polar terrain on a worker thread, levels pads at stops (`keep_clear`), grades roads
  along trails and streams `TerrainScatter` around the view. `RegionTerrain3D` is the fallback
  when the Terrain3D extension isn't loaded. Both offer `height_at(map_pos)`, `map_to_world`,
  `px_per_m`, `keep_clear`.
- Cameras: `CameraRig` (`world/render/camera_rig.gd`): Macro while travelling, Cabin (inside the
  haul-truck rover) at stops, Micro on request; see the Camera & Rendering guide.
- Rover: Modelling's haul truck (`assets/models/props/rover.tscn`, about 14 x 8 m). Props with a
  `Rover_Stop` marker (the depot megastructure) turn their gate toward the stop.
- `world/props/prop_factory.gd`: places a prop per landmark icon. Modelling can drop
  `assets/models/props/<icon>.glb` (or `.tscn`) and it is used instead of the primitive stand-in.
- `world/planets/terra/regions/polar_trail/trail_world_3d.tscn`: the region scene. Same game loop
  and `TrailHud` as before; the old 2D hologram map (`polar_trail.tscn`) is kept for reference.

The incident report and control room stay 2D for now.
