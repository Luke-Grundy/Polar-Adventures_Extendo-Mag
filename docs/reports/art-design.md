# Art & Design report: prototype-v2

- **Department:** Art & Design (thread "Create arctic environment art direction")
- **Build:** `release/prototype-v2`, tag at `7d64300`
- **Date:** 2026-12-13

## Summary

Art & Design set the look of Polar Adventures as a 3D isometric world rendered as pixel art. In prototype-v2 that look is a style guide, a 33-colour palette that the code uses directly, design docs for five locations, terrain look rules that the terrain generator turned into data, and palette-true props at all nine trail landmarks. Two of those props (depot, rover) have since been replaced by Modelling's pipeline meshes, using the swap-in hook as intended.

## What shipped

| Piece | Where (repo) | What it does |
|---|---|---|
| Style guide v1.1 | `docs/design/style_guide.md` | Palette, lighting, material language, 3D pixel-art rules (camera, density, poly budgets, outlines, toon bands), Luke's look test |
| Palette files | `assets/concepts/style/polar_arctic_v1.gpl`, `.hex`, `palette.png` | 33 colours in 8 ramps for GIMP, Aseprite, Krita and Lospec |
| `ArtPalette` | `world/props/art_palette.gd` | The palette as Godot `Color` constants, `CRATES` keyed by supply id, `ALL` for palette-snap |
| Terrain look rules | `docs/design/terrain_look.md` | Seed, then biome control texture, then shaded pixels. Biome ramps, slope/height/moisture rules, landscape-scale fix |
| Location design docs | `docs/design/polar_trail/*.md` | Research station, dome habitat, fuel depot, Frozen Lake, North Pole landing site. Each has a pitch, references, look, parts list, poly budget and done-when list |
| Concept paintings | `assets/concepts/polar_trail/*.png` | 2D mood paintings for the five locations, 76 px crew for scale |
| `ArtProps` + 9 prop scenes | `world/props/art_props.gd`, `assets/models/props/*.tscn` | Low-poly palette props on the shared toon shader: station, depot, crash, ice shelf, rover, herd, cliff, ravine, valley |
| Prop render test | `tests/art_props_render.gd` | Renders every prop through the 640x360, pitch 30 / yaw 45 ortho camera |
| Concept generator | `tools/concept_art/` | Python + Pillow scripts behind the concepts, palette sheet and terrain demo |

## How the systems connect

1. **Palette is the single source of colour.** `pal.py` (tools) produced the `.gpl/.hex` files. `ArtPalette` holds the same values for code. `TerrainStyle.ARCTIC` (Planets) posterizes the world to the same list.
2. **Props.** `PropFactory.make(icon)` looks for `assets/models/props/<icon>.(glb|tscn)` first. Each Art & Design `.tscn` runs `art_prop.gd`, which calls `ArtProps.build(kind)`. That builds primitives with `PixelMaterials.toon(colour)`, so every prop shades with Luke's toon stack. `PropFactory.rover()` uses the same hook.
3. **Swap-in.** Modelling replaced `depot.tscn` and `rover.tscn` with pipeline meshes (`depot_mesh.glb`, `rover_mesh.glb`, `palette_prop.gd`) without code changes. That proves the hook works. The other seven are still Art & Design builds.
4. **Terrain.** Planets turned `terrain_look.md` into `TerrainStyle`: 11 biome ramps, including the Arctic lichen tundra ramp. The control-map texture slot is the biome data that props and features read.

## Locked settings (Luke: keep until the next playtest)

| Setting | Value |
|---|---|
| Render | 640x360, nearest x3 to 1080p |
| Camera | Orthographic, pitch 30, yaw 45, size 7.5 m |
| Density | 1 m = 48 px, crew 76 px, 48 texels per metre |
| Lighting | One sun, 2-3 toon bands, blue shadows, top-edge highlight |
| 2D | Map work, landing zoom, UI and icons stay 2D sprites at 640 width |

## Numbers

- 33 palette colours, 8 ramps
- 5 location design docs, 5 concept paintings
- 9 landmark props (7 Art & Design builds live, 2 replaced by Modelling meshes)
- 4 PRs (2 and 5 merged; 4 closed as a duplicate; the props commit was merged through integration)
- `tests/run_checks.gd` passed after every Art & Design change (Godot 4.7)

## Known gaps

- **Terrain at landscape scale: fixed.** QA (38afce0) saw camo blocks and too much green. Art & Design sent the fix direction (near-flat biome textures, polar balance of snow 55 / sea ice 15 / tundra 20 / rock 10, lichen tundra ramp, snow tufts). The Terrain team's latest shots show snow-dominant ground, sea ice and muted tundra. The leafy tufts still show at the stops and should become snow tufts.
- **No v2 world capture from this department.** My headless OpenGL run doesn't draw the Terrain3D world (UI only). The terrain review above uses the Terrain team's panel shots.
- **Herd animals** read small and dark at the iso zoom.
- **Settlement ruins** (dome, cylinder habitat, brutalist blocks as shelter and resource sites) have concepts but no props yet.
- **Concepts are 2D paintings**, not model sheets. Modelling builds from the docs' parts lists and budgets.

## Decisions from Luke (answered on the panel, now in the docs)

1. The brutalist and habitat references are the **old settlement**: ruins to scavenge or shelter in during storms.
2. The **North Pole Fuel Depot is a megastructure**, hidden in a storm and revealed only when properly in frame. Modelling's `depot_mesh.glb` is that centrepiece.
3. **Landing sites are spread around the continent**, nearer to or further from special landmarks, not at the Pole.
4. **The terrain comes first**: lakes and features come from the generator, and landmarks fit around them.
5. **One iso angle, two observers**: an overlanding driving game for exploring, and character scenes at the same angle with inserted hero shots and animations.

## Next

- Settlement ruin props (dome, cylinder habitat, brutalist block set) as storm-shelter and resource sites, plus the storm-reveal look for the depot.
- Snow and lichen tufts to replace the leafy tufts on the Arctic.
- A hero-shot style sheet for the character scenes.
- Hand Modelling the remaining seven props to rebuild as pipeline meshes, in budget order: station, crash, ice shelf, then natural features.
