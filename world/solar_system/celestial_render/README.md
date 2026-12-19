# 3D celestial renderer (Planets & Terrain, #164 / #165)

A second sky renderer from Luke's Unified Celestial Rendering proposal (Dec 18), built next to
the wall screen's `OrbitView`, which is unchanged and stays the default. It draws an existing
Body tree (`MapScreen.system_body`, or any hand-built tree) in a real 3D scene and never
generates, edits or stores anything on it. Stage 0 mapping: `docs/stage0_audit.md`.

Try it: main menu > DEBUG > **3D SKY (NEW)** (`presentation/celestial_compare_bench.tscn`).
Tab flips between the classic wall screen and the 3D view on the same tree; the console
switches layout, scale, billboards, orbit style and time. 3D view: drag turns, wheel zooms,
right-drag pans, R resets.

## Pieces (proposal layer -> file)

| Piece | File | Job |
|---|---|---|
| `RenderContext` | `resources/render_context.gd`, `data/system_display.tres` | How one screen shows a tree: scope, layout, scale mode, time, billboards, orbit look |
| `RenderScaleProfile` | `resources/render_scale_profile.gd`, `data/scale_*.tres` | A `ScaleLevel` plus size clamps, per-type size, moon clearance |
| `RenderSpace` | `spatial/render_space.gd` | Scoped positions and sizes in view units (uses `PositionCalculator`) |
| `OrbitLayoutTransform` | `spatial/orbit_layout_transform.gd` | FLAT folds orbit tilts away (data untouched) |
| `CelestialRenderer` | `core/celestial_renderer.gd` | Places everything each frame, keeps pixels 1:1 |
| `VisualRegistry`, `BodyVisualHandler` | `core/visual_registry.gd`, `handlers/` | Star, Moon, Planet, Marker handlers; first `can_handle()` wins |
| `BodyVisualInstance` | `core/body_visual_instance.gd` | 2D sprite in its own SubViewport on a Sprite3D billboard |
| `OrbitPathBuilder`, `OrbitPathRenderer` | `geometry/`, `shaders/orbit_path.gdshader` | 3D orbit lines (dotted, solid, dashed, hidden), cached per key |
| `CelestialCamera` | `interface/celestial_camera.gd` | Own orbit camera; start pose = the classic SYSTEM overview |
| `CelestialSystemView` | `presentation/celestial_system_view.tscn` | 400x300 screen: Starfield sky, 3D SubViewport, lens flare |

## Rules that matter

- **Pixel density.** A body's 2D sprite (`PlanetSprite`, `StarSprite`, `BodyVisual`) is redrawn at
  `px = focal * units / depth` and the Sprite3D's `pixel_size = depth / focal`, so one texel is one
  screen pixel at every depth, and the billboard is snapped to whole pixels. Never scale it.
- **APPARENT_SIZE = the wall screen.** Same `system.tres` curves and the classic overview camera,
  so planets come out the same px as the classic SYSTEM view (tested). Moons, which the classic
  view does not draw, are pushed just outside their planet (`satellite_clearance`).
- **Data never changes.** Layouts, scales and the plane turn are presentation only (tested by
  snapshotting every Body and Orbit before and after rendering). Moon looks are made per moon in
  `MoonVisualHandler` and never stored on the Body.
- **Seeds.** No new stream: planet and moon colours use `planet:<id>`, the flare `sun_flare`, both
  like `OrbitView`.
- New kind of Body = a new `BodyVisualHandler` and `renderer.registry.register(handler)`.

## Inspector tunables

- `data/system_display.tres` (`RenderContext`): `layout`, `plane_turn_deg`, `scale_mode`,
  `custom_profile`, `simulation`, `presentation_time`, `time_scale`, `billboard`, `min_body_px`,
  `real_sun_light`, `orbit_style`, `orbit_color`, `moon_orbit_alpha`, `orbit_dot_spacing`,
  `orbit_samples`, `orbit_far_alpha`, `scope_id`, `scope_depth`.
- `data/scale_compressed.tres`: `min_diameter_units`, `max_diameter_units`,
  `type_size_multipliers`, `satellite_clearance`; its curves in `data/system_compressed_level.tres`
  (`ref_km`, `ref_units`, `exponent` = the proposal's R, S_d, alpha).
- `CelestialSystemView`: `flare_strength`, `flare_color`, `flare_follow_settings`, `flare_shape`.
  `Camera` (`CelestialCamera`): `yaw_deg`, `pitch_deg`, `distance`, `focal_px`, `turn_speed`,
  `zoom_step`, `pan_speed`. Bench root: `start_renderer`, `tilted_plane_deg`.
- `tools/bake_celestial_render.gd` rewrites the data files and both scenes from code
  (overwrites hand edits).

## Tests

`tests/celestial_render_check.gd` (`CelestialRenderCheck.run(root)`, run by `tests/run_checks.gd`);
standalone `godot --headless --path . -s world/solar_system/celestial_render/tests/celestial_render_check_main.gd`.

## Not done yet (later stages, after Luke's review)

Selection, highlight, labels and scope navigation (3); on the wall screen and hologram planes
with effect profiles (4); camera flights with faster sideways than zoom, planet approach and
hand-over to `PlanetGlobe` and the trail (5); LOD, MultiMesh asteroid belt, profiling (6).
