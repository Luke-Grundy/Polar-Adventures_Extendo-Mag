# Solar system (plug-in point)

The pixel solar system generator is built in its own project (currently `pixel-solar-system/project` in the project files, Godot 4.8). When it moves in here, its scenes and scripts go in this folder.

## Contract between the two

- The generator owns how planets look and their terrain (`TerrainGenerator.sample(lon, lat)`).
- This repo owns what is on a planet: `PlanetInfo` (`world/planets/<id>/planet.tres`) names the generated planet with `system_seed` + `planet_index`, and lists `RegionInfo`s.
- A region sits at `lon` / `lat` in the generator's convention (lon in [-PI, PI), east = +x; lat in [-PI/2, PI/2], north = up). `RegionInfo.terrain_uv()` converts to the equirectangular map.
- Entering a planet through its moon emits `EventBus.planet_selected(planet_id)`. The planet view lists its regions, and choosing one sets `GameState.planet_id` / `region_id` and changes to `RegionInfo.scene_path`.
- Systems code never depends on how a planet is drawn.

Polar Adventures is `terra/polar_trail` at lat 80 N.
