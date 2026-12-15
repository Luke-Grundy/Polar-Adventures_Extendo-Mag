# Handoff: route pathing system (to-do)

- **From:** Planets & Terrain (wall screen), passing on Luke's ask of Dec 13
- **Luke's words:** "for the top down map it might be smart to map routes from this view, driving in a completely straight line to the target does not make sense. add a pathing system to a to do list of features to implement."
- **Need:** routes between trail places that follow the ground instead of straight lines: around open water, steep slopes and rock, preferring flat snow and ice. Planned on the top-down map and driven along by the rover in 3D.
- **Status:** to-do only; Luke asked for it to be listed, not built yet.
- **What already exists to build on:**
  - `RegionMap.site_data(planet, region, size)` returns per-pixel `slots` (TerrainStyle.Tex), `metres` (height) and `biomes` for the trail map, sampled exactly where the 3D ground samples. That is a ready cost grid.
  - The trail map is a 640x400 grid in 40 px cells (`GridRef`). `TrailGenerator._link` decides which places connect; pathing would decide the shape of each `TrailEdge`.
  - Godot's `AStarGrid2D` handles a weighted grid directly (cost per cell from slope and slot).
- **Suggested shape:** a `RoutePlanner` in `systems/travel/` that turns each `TrailEdge` into a polyline (stored on the edge, e.g. `TrailEdge.path: PackedVector2Array`). The SITE stage draws it once a route is known, and RoverTravel follows it. `distance_km` is then measured along the path.
- **Done when:** routes on the site map and in 3D bend around water and steep ground, `distance_km` comes from the path length, and a check in `tests/run_checks.gd` confirms that no path crosses open water.
- **Done (Dec 15):** shipped as issue #32, see docs/reports/integration.md "Route pathing".
