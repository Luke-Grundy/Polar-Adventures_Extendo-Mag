# Performance

**Job:** the game is built the Godot way and runs smoothly on Luke's PC (Windows, Ryzen 7 5800HS,
Radeon iGPU + RTX 3050 Ti Laptop, Godot 4.8 Forward+). No mobile/Android work.

## Measure

`tools/perf_probe.gd` plays one seeded run (wall screen stages, trail Micro/Cabin parked, Micro and
Macro driving) and prints frame / script / render-CPU / GPU ms (avg, p95, max), draw calls,
primitives, nodes, VRAM and load times; JSON goes to `.perf/` (git-ignored).
```
F:\Godot_Engine\Godot_v4.8-stable_win64_console.exe --path . -s tools/perf_probe.gd       # Luke's PC
F:\Godot_Engine\Godot_v4.8-stable_win64_console.exe --path . --gpu-index 1 -s tools/perf_probe.gd  # RTX
xvfb-run -a godot --path . --resolution 640x480 -s tools/perf_probe.gd                    # cloud (GL)
```
Cloud has no Vulkan surface (falls back to opengl3 on llvmpipe): use it for script time and
hitches only; GPU numbers there are ~10x Luke's. Remote Control on `F:\Projects\Polar-Adventures`
can run the probe without touching his tree (`git show FETCH_HEAD:tools/perf_probe.gd > ...`, run, delete).
By default Godot picks the **Radeon iGPU** (Vulkan device #0) on Luke's laptop.

## Baseline (Dec 13, Luke's PC, iGPU, prototype-v2 + PR 26)

| Stage | frame avg / max ms | GPU ms | draws | prims |
|---|---|---|---|---|
| Wall screen (all stages) | 1.5-3.1 / 5.5 | 0.5 | 86-95 | 22-31k |
| Trail Micro parked | 3.3 / 4.2 | 2.6 | 754 | 235k |
| Trail Cabin parked | 4.1 / 6.9 | 3.4 | 455 | 273k |
| Trail Micro driving | 3.6 / 17.8 | 2.7 | 716 | 229k |
| Trail Macro driving | 4.7 / 18.0 | 3.7 | 697 | 223k |

Loads: report 0.57 s, trail 3.6 s (Terrain3D build 3.1 s). VRAM 33 MB wall, 116 MB trail.
Budget: 16.6 ms at 60 fps on the iGPU, no single frame over 33 ms outside a loading moment.

## Fixed

- Wall-screen REGION/SITE maps (0.25-0.8 s each on the main thread at the stage change) are built
  on WorkerThreadPool as soon as the seed is known: `RegionMap.prewarm()` from `MapScreen.reroll()`.
- `TerrainScatter` rebuilds at most one ring per frame (the 15 ms spike when the camera cuts).
- Removed dead `CargoBaySlot._outlined`.

## Next (in order)

1. Re-run the probe on Luke's PC after this PR (time-based stages now catch the stage changes),
   and once with `--gpu-index 1`.
2. Trail build 3.6 s: show a loading beat or move `PlanetTerrain3D` sampling to worker threads.
3. Props ring rebuild (11k cells, ~4 ms on Luke's CPU): spread over frames or build on a worker.
4. Unused public functions to confirm with owners: `OrbitView.is_flying`, `RoverTravel.is_driving`,
   `rover_model.set_cab_open`, `RegionInfo.terrain_uv`, `PolarTerrain.texture_for` / `lonlat_to_pixel`,
   `TerrainStyle.palette_image`, `PlanetTerrain3D.texture_name_at` / `ground_at`,
   `TerrainGenerator.generate_moon_image`, `TerrainMap.level_at` / `biome_at_lonlat` /
   `biome_histogram` / `land_fraction` (vendored `pixel_planets/` left as is).

Structure check (Dec 13): 6 autoloads, all used; main scenes are saved trees; no orphan scripts
(`RegionTerrain3D` is the kept fallback when Terrain3D is not loaded).
Fixes in other teams' files go in a Performance PR with a "Performance:" comment and are
reviewed by Integration; bigger changes go to the owner's `inbox/`.
