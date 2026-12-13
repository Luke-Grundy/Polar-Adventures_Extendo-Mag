# Planets & Terrain

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `world/solar_system/` (wall-screen planets and star, `SolarSystemGen`, orbit view,
globe, pixel planets, lens flare, `PlanetTerrain3D`, `TerrainScatter`, terrain style),
`ui/incident_report/map_screen.*`, `world/planets/terra/polar_terrain.gd`, `addons/terrain_3d/`.

**Job:** the incident report's wall screen (System -> Orbit -> Planet -> Region -> Site) and the
3D terrain the trail drives on.

- Randomness comes from the world seed only: `"solar_system"` (which planets, order, orbits;
  smaller planets closer to the star), `"planet:<id>"` (pixel-planet colours), `"terrain:<id>"`
  and `"scatter:<id>"` (see `core/seeds.gd`). Rebuild on `WorldSeed.seed_changed`.
- Terrain API the trail world relies on: `create_for` / `create_for_async(planet, region, parent,
  camera, trail_map)`, `height_at(map_pos)`, `map_to_world(map_pos)`, `px_per_m`,
  `keep_clear(xz, r)` (levels a pad and clears scatter), `keep_clear_line(a, b, r)`.
- Pixel density must match across stages (draw planets at apparent size, don't scale sprites).
- Wall screen: SYSTEM and ORBIT are one `OrbitView` (overview pose -> fly_in -> lock), so the
  look never switches renderer. Depth order comes from camera distance; the star hides the far
  orbit by draw order (OrbitPathBack under it, OrbitPathFront over it). Trail = `OrbitTrailDraw`
  (1 px raster, Bayer-dithered levels, wind gusts). `AsteroidDrift` = seeded edge-crossing rocks.
- Every Deep-Fold type is a `PlanetInfo.Look` (BARREN, GAS_GIANT, LAVA, ICE, DRY, OCEAN, ISLANDS,
  ASTEROID) mapped in `PlanetSprite.DEEP_FOLD_SCENES`; `solar_system_check.gd` checks each one
  comes up across seeds. Luke intends to visit every planet later: `OrbitView.setup(home_id)`
  already locks onto any planet id; the PLANET stage globe still needs a per-look surface for
  non-Earth planets (today: palette noise).
- `RegionInfo.polar_anchor` is the pole = the fuel depot, at the map centre (320, 200).
- Terrain3D is 1.1.0 for Godot 4.8. Its clipmap through a moving perspective camera crashes
  llvmpipe in the cloud; that's a software-renderer limit, check on a real GPU.

**Delivering:** if you can't push, drop a git bundle in
`/mnt/project-files/pixel-solar-system/repo-drop/` based on the current `claude/godot-base`
and message Integration with its commit range.
