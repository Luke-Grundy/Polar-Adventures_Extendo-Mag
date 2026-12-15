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
- `RegionInfo.polar_anchor` is the pole = the fuel depot, at the map centre (320, 200).

Reports: `docs/reports/planets.md`, `docs/reports/terrain.md`.
