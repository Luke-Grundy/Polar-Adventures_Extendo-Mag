# Stage 0 audit: Unified Celestial Rendering proposal vs the repo (#164)

Base checked: `claude/godot-base` at `2d6c8e3` (Dec 19), which already contains the combined
PC branch `claude/project-thread-hk1mmc`. Rule from the proposal: no class is assumed missing
until checked. Result: Layers 1 and 2 mostly exist (the Body work from #157), Layers 3 to 5 are
new, and the wall screen keeps working untouched.

## What the proposal assumed vs what is there

- The proposal lists `OrbitView` as a "2D/projected" view. It is a single perspective camera
  with real 3D maths that draws 2D sprites at their projected spots. It already does SYSTEM,
  ORBIT and PLANET as camera poses of one scene. It stays as the classic renderer.
- `Body`, the `BodyType`s, `Orbit`, `PositionCalculator` and `ScaleManager` already exist
  (`world/solar_system/celestial/`, #157). There is no `BarycentreType`: a barycentre is an
  `OrbitalGroup` point (Luke's call in #157). `MapScreen` already builds the Body tree
  (`system_body`) through `CelestialBridge`.
- The proposal's distance formula `S_d (d / R) ^ alpha` is exactly `ScaleCurve`
  (`ref_units * (km / ref_km) ^ exponent`), so the new renderer uses ScaleLevels rather than a
  second formula.
- The wall screen is 400x300 and the 3D trail is 640x360, as the proposal says.

## Mapping (R = reuse as is, E = extend or wrap, N = new)

| Proposal piece | In the repo | Plan |
|---|---|---|
| Body, BodyType, Orbit, hierarchy | `celestial/body.gd`, `body_type.gd`, `types/`, `orbit.gd`, `orbital_group.gd` | R |
| BarycentreType | `OrbitalGroup` (not a Body) | R, no new type |
| SolarSystemGen | `solar_system_gen.gd`, mirrored by `StarSystemGenerator` | R (renderer never calls it) |
| OrbitEvaluator | `PositionCalculator.local_offset` | R |
| PositionCalculator (scoped, render space) | `PositionCalculator` gives km; `ScaleManager.display_positions` squeezes | E: `RenderSpace` (scope, depth, layout, profile) |
| ScaleManager, distance profile | `ScaleManager`, `ScaleLevel`, `ScaleCurve`, `data/scale/system.tres` | R; new `system_compressed_level.tres` |
| BodySizeScaleProfile | (none: only min_units) | N: `RenderScaleProfile` (clamps, per-type size, moon clearance) |
| Scale modes APPARENT / COMPRESSED / CUSTOM | system.tres = apparent | N: `RenderContext.ScaleMode` |
| OrbitLayoutTransform | (none) | N: FLAT folds tilts; plane turn = a Node3D transform |
| RenderContext | (none) | N: `RenderContext` resource |
| CelestialRenderer | `BodyRenderer` (2D top-down bench only) | N: `CelestialRenderer` (3D) |
| VisualRegistry, BodyVisualHandler | `BodyVisual` picks by `VisualSettings.draw_as` | N: registry + handlers that reuse `BodyVisual` |
| Star handler | `StarSprite`, `LensFlareDraw`, `LensFlareShape` | E: StarSprite in a billboard; flare drawn over the screen |
| Planet handler (billboards) | `PlanetSprite` (Deep-Fold + Earth shader), `PlanetLighting`, `PlanetRimLight` | E: PlanetSprite in a billboard, lit by `view_light` |
| Moon handler | moons exist in data only | N: Deep-Fold airless/ice look made per moon (not stored on the Body) |
| Close-up globe | `PlanetGlobe` | R later (Stage 3/5 LOD) |
| Orbit renderer + cache | `OrbitPathDraw`, `OrbitTrailDraw` (2D, OrbitView only) | N: `OrbitPathBuilder` + `OrbitPathRenderer` (3D meshes, cached by key) |
| Asteroid belt | `AsteroidBelt` (data) + `AsteroidBeltDraw` | R later (Stage 6: MultiMesh) |
| Starfield | `Starfield` + `StarfieldStyle` | R: same sky behind the 3D view |
| Camera controller | `OrbitView` poses; trail `CameraRig` | N: `CelestialCamera` (own camera, not CameraRig) |
| Interaction / selection | `MapScreen._click`, `OrbitView.body_at` | Stage 3 (renderer already has `body_at`) |
| Labels / info panels | `MapScreen._draw_labels` | Stage 3 |
| DisplaySurface, MapScreen SubViewport | `MapScreen` in a 400x300 SubViewport | Stage 4 |
| Hologram / CRT shaders | `ui/screen/hologram_texture.gdshader`, `hologram_group.gdshader`, `hologram.gdshaderinc`, `crt_overlay.gdshader` | R in Stage 4 |
| PixelWorldView, CameraRig, PixelMaterials | `world/render/` | R untouched |
| Settings, VisualTuning | `core/settings.gd`, `core/visual_tuning.gd` | Stage 4 (bench console for now) |
| Debug launcher | `ui/main_menu/debug/` | E: new target "3D SKY (NEW)" |
| Seeds | `WorldSeed`, `Seeds`, streams in `core/seeds.gd` | R: no new stream (moons use `planet:<id>`, flare uses `sun_flare` like OrbitView) |

## Decisions taken for Stages 1-2 (all changeable)

1. Second renderer only: nothing in OrbitView, MapScreen or the wall screen changes. It lives in
   `world/solar_system/celestial_render/` and is reached from the debug launcher's compare bench.
2. Billboards keep the wall screen's pixel rule: each body's 2D sprite is drawn in its own small
   SubViewport at its true pixel size and shown on a Sprite3D whose texel = one screen pixel.
3. Default context = APPARENT_SIZE with the classic overview camera, so the first look matches
   the classic SYSTEM view pixel for pixel. COMPRESSED is a switch, not the default.
4. Moons are drawn in the 3D view (pushed just outside their planet) since that is where they
   first make sense. The classic view still has none.

## Later stages (after Luke reviews)

3 selection, highlight, labels, scope navigation, organizational bodies; 4 on the wall screen
(MapScreen) and hologram planes with effect profiles; 5 camera flights (faster sideways than
zoom), planet approach with occlusion and hand-over to PlanetGlobe and the trail; 6 LOD,
MultiMesh asteroids, profiling with big trees.
