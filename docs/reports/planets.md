# Planets team report (prototype-v2)

Owner: Planets thread ("Build live solar system wall screen"). Code lives in `world/solar_system/`.
The wall screen's stage logic in `ui/incident_report/map_screen.gd` belongs to Integration; Planets
supplies the nodes it shows. The terrain under the trail (`world/solar_system/world/`) was handed to
the Terrain thread on Dec 13 and is covered in their report.

All randomness here comes from the universal seed (`WorldSeed` autoload): stream `solar_system`
for the system, and `planet:<id>` for each planet's look. The same seed always gives the same system.

## The wall screen, stage by stage

| # | Stage | What you see | Node that draws it |
|---|---|---|---|
| 1 | SYSTEM | Star, seeded planets on tilted orbits, depth sorted, asteroids drifting across the edges | `OrbitView` at its overview pose |
| 2 | ORBIT | Locked onto Terra's orbit: Terra in front, sun behind with a lens flare, other planets, orbit path and trail | `OrbitView` |
| 3 | PLANET | 3D Terra globe turning to the beacon, with a dotted flight path and an outlined rocket | `PlanetGlobe` |
| 4 | REGION | Top-down north pole from the terrain generator | `RegionMap.polar_image` |
| 5 | SITE | Trail map at 1 px per trail pixel, with the depot in the centre | `RegionMap.site_image` |

Pixel density rule: nothing is scaled, ever, including during transitions. Every body has a true
diameter in system units and a measurable distance from one space camera
(`OrbitView.camera_distance(id)`); its size on screen is `focal_px * diameter / distance`, and it is
redrawn at that size with `set_diameter()`. So every pixel on the screen is the same size.
Transitions: SYSTEM to ORBIT and ORBIT to PLANET are camera flights. PLANET to REGION closes in
on the globe, redrawing it bigger. The map stages cross-fade. The ORBIT header shows Terra's
range in km.

Screen effects are material shaders, not overlay rectangles: the map grid and the stage-change
static are uniforms on the wall screen's `hologram_texture.gdshader`. The space stages have a
solid backing, so the room no longer shows through behind the planets. The map stages keep the
see-through hologram.

## Update after prototype-v2 (Dec 13 evening)

- SYSTEM and ORBIT are now one renderer: `OrbitView` starts at the overview pose and REFINE flies
  the same camera to the lock. Fixes planets vanishing above the star's line (they had negative
  z_index and drew under the screen backing).
- Home orbit dots are spaced by angle, flow round the star (`path_flow_speed`) and fade with their
  distance round the orbit from the planet (`path_far_alpha`, `path_fade_angle`).
- Trail is `OrbitTrailDraw`: rasterised per screen pixel, 4 Bayer-dithered brightness levels,
  lanes with travelling gusts and a swaying tail (Trail group on OrbitView).
- All Deep-Fold types are planet kinds (adds OCEAN, ISLANDS, ASTEROID); orbits 46-190 with
  golden-angle starting phases; a seeded 3D `AsteroidBelt` orbits the star, sized by distance (seed stream
  `asteroids`). Wall-screen text uses a pixel font (`MapScreen.screen_font`).

## Systems

### 1. SolarSystemGen: seeded system
- **What:** picks 4 to 6 planets from the seed: kind (weighted), name (syllables), size, ring, orbit radius, period (Kepler-like, r^1.5) and starting angle. Terra, the authored landable planet, is always in the system, as a copy with new orbit numbers. Planets are ordered by size, smallest closest to the star (Luke, Dec 13).
- **Where:** `world/solar_system/solar_system_gen.gd`, used by `map_screen._pick_system()`.
- **Tunables (constants at the top of the file):** `PLANET_COUNT`, `INNER_ORBIT` / `OUTER_ORBIT`, `INNER_PERIOD_S`, `KIND_WEIGHTS`, `KIND_SIZE`, `SYLLABLES`.
- **Tested:** `tests/solar_system_check.gd` (same seed gives the same system, size order, orbit order, Terra present, seeds differ).

### 2. PlanetSprite + Deep-Fold Pixel Planets: live 2D planets
- **What:** each non-Earth planet is one of Deep-Fold's animated Pixel Planets (MIT, vendored, every `randf` swapped for a seeded `rng`). Earth-like planets use `pixel_planet.gdshader`, which samples the real terrain map so they match the 3D world.
- **Where:** `world/solar_system/planet_sprite.gd`, `pixel_planets/` (credit in its README), `star_sprite.gd`, `shaders/`.
- **Tunables:** `spin_speed`; `cloud_cover` 0.6 on Earth-like planets. `set_diameter(px)` and `set_light_dir(dir)` are the runtime controls.
- **Tested:** visually through the wall-screen screenshot script; `globe_check.gd` renders every kind.

### 3. OrbitView: orbit-lock stage (new)
- **What:** one perspective space camera with three poses. *overview* matches the system map (1 unit = 1 px at the star). *lock* sits close to Terra with a wide lens. *approach* flies straight at Terra until it is the PLANET stage's size. `fly_in()` and `fly_to_planet()` blend between poses (focal length in log space) and emit `flight_finished`. Every body's size comes from its measured distance (see the pixel density rule). `OrbitPathDraw` draws the dotted orbit and Terra's trail. `LensFlareDraw` draws the flare.
- **Where:** `world/solar_system/orbit_view.gd`, `orbit_path_draw.gd`, `lens_flare_draw.gd`.
- **Inspector tunables (OrbitView):**
  - *Lock camera:* `camera_out` 15, `camera_along` -11, `camera_up` 12.5, `look_toward_star` 0.22, `lock_focal_px` 110.
  - *Overview camera:* `overview_distance` 1000, `orbit_squash`.
  - *Approach:* `approach_diameter`.
  - *Bodies:* `star_world_diameter` (MapScreen passes its `star_diameter`, 48), `time_scale`, `home_light_depth`.
  - *Orbit path and trail* and *Lens flare*: as before.
- **MapScreen tunables:** `orbit_fly_in_seconds` 2.4, `planet_approach_seconds` 1.6, `planet_diameter` 210, `pole_close_in` 1.8, `refine_seconds`, `flash_strength`, `flash_seconds`, `space_backing_color`.
- **Tested:** screenshots of every flight step (`camera_flight.png`).

### 4. PlanetGlobe: 3D planet zoom with flight path
- **What:** a SubViewport with a 3D sphere in layers (surface from the terrain map, atmosphere with rim glow and drifting clouds, lon/lat grid), toon light bands and dither. The flight path is a MultiMesh of dots that march toward the beacon. The rocket holds still and has a two-tone inverted-hull outline (dark inner, light rim) so it reads against both space and the planet.
- **Where:** `world/solar_system/globe/` (`planet_globe.gd` plus `globe_*.gdshader`).
- **Inspector tunables:** *Size* `atmosphere_scale`, `view_scale`, `grid_scale`, `pixel_size` (1 = same density as other stages), `mesh_segments`; *Motion* `spin_speed`; *Light* `light_dir`, `light_depth`, `light_bands`, `dither`; *Atmosphere* `cloud_cover`; *Flight path* `rocket_at`, `dot_march_speed`, `flight_start_dir`, `flight_start_height`, `flight_arc`, `flight_dots`, `flight_dot_px`, `rocket_px`, `rocket_outline_color`, `rocket_rim_color`, `rocket_outline_px`, `flight_color`.
- **Tested:** `globe/globe_check.gd` (screenshots, Vulkan under xvfb).

### 5. RegionMap: pole and site maps from the generator
- **What:** samples the same generator data as the 3D ground, coloured by the ground texture slots, using the Terrain thread's Arctic rule (sea ice to snow, water to seabed, steep to rock, noise to tundra). Polar map 288x288 in about 0.3 s; site map 640x400 in about 1 s, cached after the first build.
- **Where:** `world/solar_system/map/region_map.gd`.
- **Tunables (constants):** `METRES_PER_PX` 4, `LAND_HEIGHT` 120, `LAND_POWER` 1.3, `SITE_CONTOUR_M` 20; the map look is set by `map_screen` exports (`site_terrain_tint`, grid opacity).
- **Tested:** `map/map_check.gd` (headless: timings, sizes, cache, Arctic slots).

## How to run the checks
```
godot --headless --path . -s tests/run_checks.gd                       # whole project
godot --headless --path . -s world/solar_system/tests/solar_system_check.gd
godot --headless --path . -s world/solar_system/map/map_check.gd
xvfb-run -a godot --path . --rendering-driver vulkan --resolution 640x480 -s world/solar_system/globe/globe_check.gd
```
Run `godot --headless --path . --import` first after pulling, so new class names resolve.

## Still open
- RegionMap copies the terrain height formula. Swap it for the terrain thread's shared `ground_at` helper once it is exposed to non-node code.
- Size ordering usually puts Terra as the outer rocky planet. If Luke wants Terra in a temperate middle slot, it needs a rule change.
- The outermost orbit (186 px) almost touches the 400 px screen edge on the SYSTEM stage.
- The lens flare is a 2D overlay and is not hidden when Terra passes in front of the sun.
- The OrbitView screen is not in an automated check yet (screenshots only).
- BACK jumps straight to the previous stage. It doesn't fly the camera in reverse.
- Route pathing (Luke, Dec 13) shipped Dec 15 (#32): `PlanetTerrain3D.grade_path` grades each road along its planned polyline (`grade_trail` is the straight-line case). Cost weights live in `RoutePlanner`.
- Non-Earth planets don't have landable regions; tapping them shows a scan note.

## Regions (Dec 15, issue #40)
- Terra has two regions: North Pole (the beacon, depot on the pole) and Fjord Peninsula (mountains
  just south of it, goal = Fjord Fuel Cache). A region is one `region.tres`: `polar_anchor` /
  `polar_scale` / `lon` place its area on the polar map, `goal_position` puts its goal on the trail
  map (no longer tied to the pole), `short_name` and `goal_label` are the wall-screen text.
- REGION stage outlines every region (`PolarTerrain.region_outline`, rotated if a region's `lon`
  differs from the beacon region's). Click one to pick it (survey rebuilt from the same seed), click
  it again or REFINE to land. The PLANET stage still turns to the beacon (first region).
- New region = new folder under `world/planets/<planet>/regions/`, add it to `planet.tres`
  `regions`, keep its area off the others (run_checks checks overlaps, goals and a full 3D run).
- Open: the fuel cache reuses the depot model; the event deck and quiz are the polar trail's.

## Planet lighting (Dec 15, issue #69)
- Planets are lit from where the sun really is in 3D: full disc with the sun behind the camera,
  half, crescent, then a backlit night side with a rim of light. In front of the sun: dark disc,
  rim, and the sun's corona round the silhouette; the lens flare fades by the share covered.
- Rim colour = the planet's atmosphere colour (sun tint for airless bodies). Asteroids get no rim
  (not round). The PLANET stage close-up eases to at least `planet_stage_min_z` front light so the
  surface stays readable.
- Settings > Visuals > Planets: Planet light (Real sun / Classic) and Eclipse rim.
- Planet-to-planet shadows: not built, hook in the team README.

## Celestial Body architecture (Dec 17, #157)

- One `Body` class for galaxies, star systems, stars, planets, moons, black holes and asteroids,
  with shared `BodyType` files (`world/solar_system/celestial/data/types/`) and a seeded
  recursive `BodyGenerator` with depth, width and total limits.
- Bodies store real km (Luke's pick); `ScaleManager` squeezes them per view level. The system
  level is calibrated so the home system lands on exactly today's pixel sizes and orbits.
- The wall screen now gets its planets through `CelestialBridge` (wall screen looks identical;
  tested for five seeds). Planets over 2000 km get 1 to 3 moons in the data.
- UML (5 PlantUML diagrams) in `world/solar_system/celestial/uml/`. Bench scene
  `render/celestial_preview.tscn`.

## 3D sky renderer, stages 0-2 (Dec 19, #164 / #165)

- Luke's Unified Celestial Rendering proposal, built as a second renderer beside OrbitView
  (unchanged). Audit: `world/solar_system/celestial_render/docs/stage0_audit.md`.
- Real 3D scene: Pixel Planet, star and moon sprites as pixel-exact billboards, 3D orbit lines
  (cached), flat / inclined / tilted-plane layouts, apparent or compressed scale, static or
  running time. Moons are drawn for the first time (3D view only).
- Compare bench: debug launcher 3D SKY (NEW), Tab flips classic vs 3D on the same Body tree.
