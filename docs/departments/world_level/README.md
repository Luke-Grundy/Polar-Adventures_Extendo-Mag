# World & Level

**Owns:** `world/planets/*/regions/` (region scenes, trail maps, landmark scenes).

**Job:** assemble design docs and finished assets into playable places.

- A region is a folder with `region.tres`, its data, and its scene. Add it to the planet's `planet.tres` `regions` list and it's live.
- Trail map positions are in `trail_map.tres` (`map_position` on each place). `TrailMap.validate()` must stay clean.
- Placeholder map art is drawn in `polar_trail.gd` `_draw()`. Replacing it with real map art is yours.

**First up for Polar Adventures:** a real map background for the trail, then a detailed scene for one landmark (suggest the Research station) linked through `Landmark.scene_path`.
