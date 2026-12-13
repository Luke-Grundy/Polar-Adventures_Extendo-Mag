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

## Terrain3D region ground (Planets and Terrain team, 2026-12-13)

`world/PlanetTerrain3D` is a drop-in for `RegionTerrain3D`: same `build(sampler)`, `height_at(map_pos)`, `map_to_world(map_pos)` and the same scale (640x400 px trail map, 4 px = 1 m). The ground is a real Terrain3D (addon in `addons/terrain_3d/`, 1.0.2, MIT), sampled from the planet's `TerrainGenerator` through `PolarTerrain.region_sampler`, so it matches the pixel planet and polar map.

```gdscript
var terrain := PlanetTerrain3D.create_for(planet, region, view.world, view.camera)
# or: view.world.add_child(t); t.build(PolarTerrain.region_sampler(planet, region)); t.set_camera(view.camera)
```

- Texture is the data: the control map holds one `TerrainStyle.Tex` per metre (from the biome); read it with `texture_at(world_pos)` / `texture_name_at()`.
- Extras: `height_at_world(x, z)`, `terrain` (the Terrain3D node).
- Look: Terrain3D's shader plus toon_shader's 3-cut `light()`, grass from `PixelMaterials.grass`, props from `PropMeshes` with `PixelMaterials.toon`, water from `PixelMaterials.water`.
- Gotcha: Terrain3D 1.0.2 only fills every region when an import starts on a region corner, so the grid is padded out from (-256, -256).
- Terrain3D officially supports Godot 4.4 to 4.6. It runs on 4.7.2 and 4.8; startup logs harmless "already has member" errors. A fresh clone needs one editor open (or `godot --headless --import`) to register the extension.
- Check: `godot --headless --path . -s world/solar_system/tests/planet_terrain_check.gd` (add `-- --shot` without `--headless` for screenshots).
