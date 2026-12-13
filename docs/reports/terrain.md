# Terrain team report (prototype-v2, 7d64300)

Thread: "Fix terrain scale and look". Luke's brief was to fix the terrain, and to redo it if needed, but the mountains had to be in scale with the people. Merged as PR 7.

## Results

| | Before (38afce0) | Now |
|---|---|---|
| Region | 16 x 10 km, 8 m vertices | 2.56 x 1.6 km, 2 m vertices |
| Relief | peaks ~650 m, invisible at the close camera | peaks up to ~120 m, 10 m hills, 4 m cliff steps |
| Ground | big camo blocks, mostly green | snow on flat ground, lichen tundra ~9%, rock ~8% |
| Rover at a stop | tipped up to 45 degrees | level (0.0 degrees measured) |
| Terrain build | 4.2 s, freezes the game | ~1.9 s on a worker thread behind the loading curtain |
| Driving frame (cloud llvmpipe) | 120 ms median | 85-90 ms median |
| Editor errors | 5 per launch (Terrain3D 1.0.2 on Godot 4.8) | 0 (Terrain3D 1.1.0) |

## Systems

### 1. PlanetTerrain3D: the region's ground
- **What:** builds the trail region as real Terrain3D ground from the planet generator, at a scale where a 1.7 m person reads against cliffs and hills. It keeps the RegionTerrain3D API (`build`, `height_at`, `map_to_world`, `world_to_map`), so gameplay code didn't change.
- **Where:** `world/solar_system/world/planet_terrain_3d.gd`. It is created by `TrailWorld3D._build_world()` under `View/SubViewport/World/Terrain`, where it shows in the Scene dock with the editor preview on.
- **How it is built:**
  1. Sample the generator every 16 m.
  2. Upscale to the 2 m grid and add rolling hills.
  3. Cut terraces: flat shelves with steep 4 m risers.
  4. Shape the trails.
  5. Pick a ground texture per vertex.
  6. Import into Terrain3D.
  7. Add the water and the scatter.
  Steps 1 to 5 are data only and run on a WorkerThreadPool task (`create_for_async`). The editor preview uses the synchronous `create_for`.
- **Inspector tunables (grouped):**
  - Scale: `metres_per_px` 4, `vertex_spacing` 2, `land_height` 120, `sea_depth` 12, `margin_m` 240
  - Shape: `hill_height` 10, `hill_size_m` 160, `terrace_step` 4, `terrace_flat` 0.82, `terrace_coverage` 0.45
  - Ground look: `snow_cover` 0.8, `texels_per_m` 48, `rock_slope` 0.9
  - Trails and stops: `grade_smoothing_m` 50, `pad_radius_m` 8, `road_half_width_m` 3, `valley_width_m` 30, `valley_slope` 0.6, `grade_falloff_m` 6
  - `props_enabled`
- **Seeds:** `_seed_for()` takes the run's world seed (streams "terrain:<id>" and "scatter:<id>") and falls back to `planet.terrain_seed` in the editor. Integration added this.

### 2. Arctic ground look (texture is the data)
- **What:** one ground texture slot per vertex, and gameplay reads it back with `texture_at()` / `slot_at()`. With `snow_cover` > 0, all land is snow except wind-scoured or south-facing tundra patches. Rock goes wherever the slope is over `rock_slope`. Sea ice is snow, there are no orange shallows, and tundra uses Art & Design's lichen ramp.
- **Where:** `_build_textures()` in PlanetTerrain3D. The textures come from `TerrainStyle.make_texture_asset()` in `world/solar_system/world/terrain_style.gd`. They are calm 32x32 tiles at 48 texels/m: one base colour with specks of the neighbouring ramp step, following the A&D landscape-scale rules in `art-design/docs/terrain_look.md`.
- **Lighting:** Terrain3D's shader plus the same 3-cut toon `light()` as `toon_shader`.

### 3. Trails and stops: graded roads, level pads
- **What:** given the trail map, every trail gets a graded road. The road follows the ground profile smoothed over `grade_smoothing_m`, has banks no steeper than `valley_slope`, and is pinned to the stops at both ends. After that, every stop gets a flat pad, which is locked so later edits (landmark prop pads, roads) can't tilt it. Road cuts through cliffs are repainted as packed snow.
- **Where:** `_shape_trails()`, `grade_trail()`, `level_pad()`, `_edit_heights()` in PlanetTerrain3D. At runtime, `keep_clear()` levels prop pads and `keep_clear_line()` only grades when no trail map was given.
- **Related fix in TrailWorld3D:** `_tilt_to_ground()` now flattens the heading first, because an old tilt was carrying over onto flat ground and caused the 45 degree crash-site tilt. `_on_arrived()` also settles the rover on its pad.

### 4. Detail follows the view (LodFocus)
- **What:** the iso camera sits kilometres back from what it looks at, so Terrain3D was drawing the ground under the rover at its coarsest level of detail, which made the rover look like it was sinking. PlanetTerrain3D now gives Terrain3D a stand-in camera (`LodFocus`), kept on the ground at the centre of the view. In the perspective Macro shot it follows the real camera instead.
- **Where:** `set_camera()`, `_follow_view()`, `focus_point()` in PlanetTerrain3D. TerrainScatter uses the same `focus_point()`.

### 5. TerrainScatter: streamed snow tufts, rocks, boulders
- **What:** props exist only near the view, in rings that rebuild when the view moves a quarter of a ring's radius:
  - grass/snow tufts: 32 m radius, 1 m cells
  - props: 160 m radius, 3 m cells
  - boulders: 900 m radius, 20 m cells, 1.5-5 m wide
  Arctic tufts are sparse: about 18% of cells on snow and 40% on tundra. Boulders are kept off trails and stops.
- **Where:** `world/solar_system/world/terrain_scatter.gd`. The ring sizes are in its `rings` dictionary, and the per-texture tuft chance and tint are in `GRASS_SLOTS`.

### 6. Terrain3D 1.1.0 plugin
- **What:** upgraded from 1.0.2 at Luke's request, using the official release (sha256 51b78bc7...). Only the desktop platforms are kept. This cleared the 5 "already has member" errors. Integration then fixed two 1.1 changes: `collision_mode` is now set after `add_child`, and the `texture_filtering` enum was renumbered (NEAREST).
- **Where:** `addons/terrain_3d/`. Credited in CREDITS.md.

## Testing
- `tests/run_checks.gd`: All checks passed. The end-to-end runs wait for the loading curtain (`_wait_for_world`).
- `world/solar_system/tests/planet_terrain_check.gd` (headless) passes. It checks:
  - region size (>= 2 km)
  - relief over 30 m and peaks under 250 m
  - our grid matches Terrain3D's vertices
  - the control map matches our textures
  - landmarks round-trip
  - scatter places things and keeps out of keep-clear circles
- Cloud drivers in `/mnt/project-files/terrain/`:
  - `terrain_shots.gd` takes Micro, Macro and overview shots. It also prints every stop's flatness and the rover tilt at a stop.
  - `perf_wait.gd` times driving frames after the curtain lifts.
- QA re-tested PR 7: the import has 0 errors, run_checks passes, and the full playtest passes.

## Open
- **Editor preview crash in the cloud only:** opening the trail scene in the editor under xvfb + Vulkan llvmpipe segfaults with Terrain3D 1.1.0. I traced it to llvmpipe's JIT code. The same scene runs under the opengl3 driver, and the game runs fine. The "propagate_notification" line in the log comes from Godot's crash handler. Luke needs to confirm the editor preview on his GPU.
- **Drive speed at this scale:** legs are now hundreds of metres to kilometres. Travel speed and camera framing while driving are Integration and Camera calls.
- **Macro shot in rugged ground:** the orbit camera can sit low between hills. `valley_width_m` / `valley_slope` soften the ground along trails, and camera placement is with the Camera team.
- **Rock reads dark from the wide views:** about 8% of land, on risers. Art & Design may want a lighter rock ramp or snow-dusted rock tops.
- **Driving tilt can reach the 12 degree cap on steep road ramps.** Raise `grade_smoothing_m` for gentler roads.
