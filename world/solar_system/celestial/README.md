# Celestial Body architecture (Planets & Terrain)

One data model for everything in the sky: galaxies, star systems, stars, planets, moons, black
holes, asteroids. Issue #157. Diagrams: `uml/` (`.puml` sources + rendered `.png`).

## Pieces

| Piece | File | Job |
|---|---|---|
| `Body` | `body.gd` | One entity: id, name, `type`, `diameter_km` (0 = organizational), `orbit`, `children`, `orbital_groups`, `overrides`, `properties`, `body_seed`, `planet_info` (phase 1 link) |
| `BodyType` (abstract) + `StarType`, `PlanetType`, `MoonType`, `BlackHoleType`, `GalaxyType`, `StarSystemType`, `AsteroidType` | `body_type.gd`, `types/` | Shared, read-only config: category, root allowed, km range, feature blocks, rules, generator, allowed/forbidden child types |
| Feature blocks | `features/` | `VisualSettings`, `PhysicalProperties`, `BehaviourSettings`, `OrbitalCapabilities` (composed into types) |
| `Orbit`, `OrbitalGroup` | `orbit.gd`, `orbital_group.gd` | Orbit params (CIRCULAR / ELLIPTICAL / FIXED); `around` = parent centre or a group's barycentre |
| `BodyGenerator`, `GenerationContext`, `GenerationRule` | `generation/` | Seeded recursive generation with depth, children-per-body and total-body limits |
| `TypeGenerator` + `StarGenerator`, `PlanetGenerator`, `GalaxyGenerator`, `BlackHoleGenerator`, `StarSystemGenerator` | `generation/` | Per-type rolls; the base class is the shared generator for moons and asteroids |
| `BodyValidator` | `body_validator.gd` | Root rule, child compatibility, diameters, orbit refs, unique ids |
| `PositionCalculator` | `position_calculator.gd` | km positions at a time from orbits (cached per time step) |
| `ScaleCurve`, `ScaleLevel`, `ScaleManager` | `scale/`, `data/scale/` | km -> view units per viewing level (galaxy, system) |
| `BodyRenderer`, `BodyVisual` | `render/` | Draws any Body tree from above; bench `render/celestial_preview.tscn` |
| `CelestialBridge` | `celestial_bridge.gd` | Builds the home system for `MapScreen` and hands `OrbitView` its `PlanetInfo` list |

## Rules that matter

- **Types are shared and never written at runtime.** Rolled values live on the Body. Every Body
  owns its own `Orbit` and dictionaries. `celestial_check` snapshots every type file before and
  after generating and fails if one changed.
- **Ownership vs orbit.** A parent is whoever lists the body in `children` (one parent). What it
  circles is `orbit.around`. A binary is an `OrbitalGroup` on the star system, not a Body.
- **Seeds.** Child seed = `Seeds.derive(parent.body_seed, "<type_id>:<n>")`. The home system's
  root seed is the existing `"solar_system"` stream, so no new stream names.
- **Pixel density.** `ScaleManager` returns view units, not a sprite scale. A renderer still does
  `px = focal * units / distance` and `set_diameter(px)`.
- **Files don't loop.** `black_hole` (root) grows a `galaxy`, and a galaxy's optional centre is a
  separate `core_black_hole` type, so no `.tres` references itself.

## Scale (Luke: real km and AU, squeezed on screen)

`data/scale/system.tres`: 1 AU = 100 units (exponent 0.5), Terra 12,742 km = 22 units (0.35),
Sun 1,392,700 km = 48 units (0.5), moons round planets through `satellite_curve` (384,400 km =
16 units). These are calibrated so the home system's km values map back to exactly the px
SolarSystemGen gave. `data/scale/galaxy.tres`: 50,000 ly = 140 units.

## Inspector tunables

- Type files `data/types/*.tres`: `diameter_km_min/max`, `max_parent_fraction`, `can_be_root`,
  `allowed_child_types`, `forbidden_child_types`, `generation_rules` (each: `child_type`,
  `min_count`, `max_count`, `probability`, `min_depth`, `max_depth`, `min_parent_diameter_km`,
  `requires_parent_property`, `exclusive_group`, `excludes_types`), and the feature blocks.
- `star.tres`: `spectral_classes`, `class_weights`, `class_colors`. `planet.tres`: `look_weights`,
  `ring_chance`; moon rule (1 to 3, 70%, planets over 2000 km). `star_system.tres`:
  `binary_separation_km`, `circumbinary_min_factor`, companion star rule (30%).
  `galaxy.tres`: `shape_weights`, `arm_count`, `radius_ly`, core black hole rule (60%).
- Scale files: each `ScaleCurve` has `ref_km`, `ref_units`, `exponent`.
- Bench: `celestial_preview.tscn` root `view` (HOME_SYSTEM, RANDOM_SYSTEM, GALAXY, BLACK_HOLE),
  `preview_seed`; `Renderer` has `level`, `fit_radius_px`, `time_scale`, `max_depth`.
- `tools/bake_celestial_data.gd` rewrites all data files from defaults (overwrites edits).

## Migration (phase 1 done)

How the old pieces map: `PlanetInfo` = a planet Body's game data (`planet_info`);
`SolarSystemGen` = the home branch of `StarSystemGenerator`; `OrbitView._world_pos` =
`PositionCalculator.local_offset` (same maths, tested); `OrbitView` sizes = `ScaleManager`
(tested to match `size_px`); `AsteroidBelt` rocks stay as they are (decoration, not Bodies).

1. **Done:** data layer, types, generator, scale, positions, bench renderer; `MapScreen` gets the
   home system as Bodies through `CelestialBridge` (`system_body`), the wall screen is unchanged.
2. **Next:** `OrbitView` reads positions from `PositionCalculator` and sizes from `ScaleManager`
   (via `system_body`) instead of `PlanetInfo.orbit_radius/size_px`; then draw moons.
3. **Later:** `PlanetInfo` keeps only landing data (regions, terrain); new kinds (galaxy view,
   visitable non-home systems) come from types already here.

## Tests

`tests/celestial_checks.gd` (`CelestialCheck.run()`, also run by `tests/run_checks.gd`);
standalone: `godot --headless --path . -s world/solar_system/celestial/tests/celestial_check.gd`.
Covers body categories, shared-type safety, recursion, roots, child compatibility, limits, seed
reproducibility, galaxies with and without black holes, binaries, positions (circular, ellipse,
fixed, moons), scaling per level, rendering every category, save/load, and the bridge matching
SolarSystemGen for five seeds.

## Not done yet

- Moons are not drawn on the wall screen (Luke: data now, draw later).
- Galaxies, black holes and binary systems are tested but not generated in the game (Luke: home
  system only for now).
- Barycentres are not Bodies (no `BarycentreType`): an `OrbitalGroup` point does the job.
- A galaxy's star systems get positions but not their own contents until visited would need
  lazy generation (generate a system's children on demand from its `body_seed`).
