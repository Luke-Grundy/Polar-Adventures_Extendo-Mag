# Solar system (plug-in point)

The pixel solar system generator is built in its own project (currently `pixel-solar-system/project` in the project files, Godot 4.8). When it moves in here, its scenes and scripts go in this folder.

## Contract between the two

- The generator owns how planets look and their terrain (`TerrainGenerator.sample(lon, lat)`).
- This repo owns what is on a planet: `PlanetInfo` (`world/planets/<id>/planet.tres`) names the generated planet with `system_seed` + `planet_index`, and lists `RegionInfo`s.
- A region sits at `lon` / `lat` in the generator's convention (lon in [-PI, PI), east = +x; lat in [-PI/2, PI/2], north = up). `RegionInfo.terrain_uv()` converts to the equirectangular map.
- Entering a planet through its moon emits `EventBus.planet_selected(planet_id)`. The planet view lists its regions, and choosing one sets `GameState.planet_id` / `region_id` and changes to `RegionInfo.scene_path`.
- Systems code never depends on how a planet is drawn.

Polar Adventures is `terra/polar_trail` at lat 80 N.

## What's vendored here now

Copied from the generator project on 2026-12-13 (keep in sync by hand until the projects merge):

- `shaders/noise.gdshaderinc`, `shaders/pixel_planet.gdshader`, `shaders/star.gdshader`
- `terrain/terrain_generator.gd`, `terrain_map.gd`, `biomes.gd`, `planet_profile.gd`

Written here:

- `shaders/pixel_variant.gdshader`: non-Earth planet kinds after Deep-Fold's Pixel Planets (written from scratch).
- `planet_sprite.gd` (`PlanetSprite`): draws any `PlanetInfo` at any size. `star_sprite.gd` (`StarSprite`).

Gotcha: `pixel_planet.gdshader` blends `effect_map` and `marker_map` on top. An unset sampler reads as opaque white and washes the planet out, so `PlanetSprite` always sets both (to a transparent texture until events exist).

The system's planets are `world/planets/*/planet.tres`, written by `tools/build_solar_system.gd`.

## Terrain3D region ground (Planets and Terrain team)

`world/planet_terrain_3d.gd` (`PlanetTerrain3D`) builds a region as real Terrain3D ground (addon in `addons/terrain_3d/`, 1.1.0, MIT), sampled from the planet's `TerrainGenerator` through `PolarTerrain.region_sampler`, so it matches the pixel planet and polar map. Same API as `RegionTerrain3D`: `build(sampler)`, `height_at(map_pos)`, `map_to_world(map_pos)`.

```gdscript
var terrain := PlanetTerrain3D.create_for(planet, region, view.world, view.camera)
rover.position = terrain.map_to_world(map_pos)
terrain.keep_clear(Vector2(x, z), 8.0)          # no trees on a stop
terrain.keep_clear_line(a_xz, b_xz, 3.0)        # or along a trail
```

Scale (Dec 13, after Luke's playtest: "orders of magnitude bigger"): one trail-map pixel = `metres_per_px` = 25 m, so the 640x400 map is a 16 x 10 km region. Mountains reach about 650 m (`land_height`), with ridged crags. Rover, crew and props stay real size. Convert metres to map px with `terrain.px_per_m`, not `RegionTerrain3D.PX_PER_M`. All tunables are exported at the top of the script.

Files:
- `planet_terrain_3d.gd`: the build, in 5 commented steps (sample, heights, textures, Terrain3D, water), then the queries.
- `terrain_scatter.gd` (`TerrainScatter`): trees, rocks and grass streamed in rings around the camera (grass 60 m, props 400 m, boulders 2.5 km), seeded per cell so nothing shuffles. Keep-clear areas live here.
- `terrain_style.gd`: ground textures per biome (Art & Design ramps). `prop_meshes.gd`: placeholder low-poly props on `PixelMaterials.toon`.

Notes:
- Texture is the data: the control map holds one `TerrainStyle.Tex` per vertex; read it with `texture_at(world_pos)`.
- Biome borders wobble by noise (up to 60 m), so they are organic rather than stair-stepped. Sand only shows on real shores.
- The build takes about 4 s (the per-vertex loops in GDScript over 3.4 M vertices). Raise `vertex_spacing` to trade detail for speed.
- Terrain3D 1.0.2 only fills every region when an import starts on a region corner, so the grid is padded. `mesh_lods = 7` crashed Vulkan on llvmpipe, so it stays at 5.
- Cameras: mountains are hundreds of metres tall, so an ortho camera needs to sit well back (about 2 km) with `far` around 6-12 km, or peaks get clipped.
- Solar system check: `godot --headless --path . -s world/solar_system/tests/solar_system_check.gd`. Report: docs/reports/planets.md.
- Check: `godot --headless --path . -s world/solar_system/tests/planet_terrain_check.gd`; screenshots with `xvfb-run godot --path . --rendering-driver vulkan -s ... -- --shot`.
