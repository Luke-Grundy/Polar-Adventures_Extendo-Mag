# Planets & Terrain

**Job:** the incident report's wall screen (System -> Orbit -> Planet -> Region -> Site) and the
3D terrain the trail drives on.

- Seed streams: `"solar_system"` (which planets, order, orbits;
  smaller planets closer to the star), `"planet:<id>"` (pixel-planet colours), `"terrain:<id>"`
  `"scatter:<id>"` and `"asteroids"` (`AsteroidBelt` rocks) (see `core/seeds.gd`). Rebuild on `WorldSeed.seed_changed`.
- Terrain API the trail world relies on: `create_for` / `create_for_async(planet, region, parent,
  camera, trail_map)`, `height_at(map_pos)`, `map_to_world(map_pos)`, `px_per_m`,
  `keep_clear(xz, r)` (levels a pad and clears scatter), `keep_clear_line(a, b, r)`.
- Wall screen: SYSTEM and ORBIT are one `OrbitView` (overview pose -> fly_in -> lock), so the
  look never switches renderer. Depth order comes from camera distance; the star hides the far
  orbit by draw order (OrbitPathBack under it, OrbitPathFront over it). Trail = `OrbitTrailDraw`
  (1 px raster, Bayer-dithered levels, wind gusts). `AsteroidBelt` = seeded 3D belt outside every planet orbit (Luke, Dec 15), sized by distance (replaced the AsteroidDrift edge rocks, Dec 15; occluded by planets, sub-px rocks fade). The PLANET stage is the approach pose of the same OrbitView: the home globe stays, everything else fades, rocket + grid come in, drag spins it.
- Every Deep-Fold type is a `PlanetInfo.Look` (BARREN, GAS_GIANT, LAVA, ICE, DRY, OCEAN, ISLANDS,
  ASTEROID) mapped in `PlanetSprite.DEEP_FOLD_SCENES`; `solar_system_check.gd` checks each one
  comes up across seeds. Luke intends to visit every planet later: `OrbitView.setup(home_id)`
  already locks onto any planet id; the PLANET stage globe still needs a per-look surface for
  non-Earth planets (today: palette noise).
- Sun lens flare: `LensFlareDraw` draws a `LensFlareShape` (rays, ring, dashes, sparkles; nine
  presets from Luke's reference in `world/solar_system/flare_shapes/`, preview `flare_preview.tscn`).
  Settings > Sun flare: seed driven (stream `"sun_flare"`) or a picked shape. Rays align to screen centre.
- Star sky: `Starfield` (`world/solar_system/starfield/`, ColorRect + `starfield.gdshader`) sits behind
  MapScreen's space stages; stars live on a cube sky turned by `OrbitView.camera_basis()` (rotate,
  never zoom). Four `StarfieldStyle` presets (nebula, dust, spiked stars, twinkle), preview
  `starfield_preview.tscn`. Settings > Stars: seed driven (stream `"starfield"`) or a picked style.
  The main menu backdrop (`menu_backdrop.gd`) uses it too: fixed camera, seeded from its own `star_seed`.
- Planet lighting (`lighting/`, #69): OrbitView gives every body its sun direction in its own
  view frame (`PlanetLighting.view_light`: x right, y up, z to camera = cos phase), so planets
  show phases and backlit night sides. `PlanetRimLight` (child "RimLight") draws the rim light
  and, when a body covers the star on screen (`PlanetLighting.coverage`), the corona; the lens
  flare dims by the covered share. Tune everything in `planet_lighting.tres`; bench =
  `lighting_preview.tscn`. Settings > Visuals > Planets: Real sun / Classic, Eclipse rim.
  Deep-Fold scenes now get their own materials per instance and top-left anchors (they shared
  materials and drifted off-planet before). Not built yet: planet-to-planet shadows. Hook: pass
  a caster list (screen centre, radius) to `PlanetRimLight` like `eclipse`, and darken the disc
  inside each caster's shadow cone in `planet_rim.gdshader` (OrbitView already has every body's
  world position and screen disc).
- Celestial data (#157, `world/solar_system/celestial/README.md`): every sky object is a `Body`
  with a shared `BodyType` `.tres`; `MapScreen` builds the home system through `CelestialBridge`
  (same seed, same planets; moons in data only). Next: move `OrbitView` onto
  `PositionCalculator` + `ScaleManager`, then draw moons. Galaxies/black holes/binaries: types
  and tests only until Luke asks.
- 3D sky renderer (#165, `world/solar_system/celestial_render/README.md`): a second renderer from
  Luke's proposal, reading `MapScreen.system_body`; OrbitView stays the default. Stages 0-2 done
  (audit in `docs/stage0_audit.md`); stages 3-6 wait for Luke's review of the compare bench.
- `RegionInfo.polar_anchor` is the pole = the fuel depot, at the map centre (320, 200).

Reports: `docs/reports/planets.md`, `docs/reports/terrain.md`.

## Wall screen in one paragraph (moved from CONTEXT.md)

`MapScreen` (400x300 SubViewport) shows five stages. SYSTEM and ORBIT are the same `OrbitView`:
SYSTEM holds its perspective camera at the *overview* pose, REFINE flies it to the *lock* pose
(no rebuild), then *approach* hands over to PLANET (`PlanetGlobe`, a 3D layered sphere). REGION
(every region outlined; click to pick, again or REFINE to land) and SITE are 2D maps from `RegionMap`. Pixel density rule: nothing is ever scaled; every body is
redrawn with `set_diameter(px)` where px = focal * true_diameter / camera distance. Depth order =
z_index from distance (all > 0, above the screen backing). Text uses `MapScreen.heading_font` (Press Start 2P 8:
headers, BEACON, FUEL DEPOT) and `screen_font` (Silkscreen 8: body) at native size. The map grid is a uniform on the screen material (no overlay nodes, no static between stages).
