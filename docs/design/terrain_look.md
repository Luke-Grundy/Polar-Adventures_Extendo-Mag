# Terrain look rules (v1, Art & Design)

For: the solar system / terrain thread (it owns the generator). Based on Luke's terrain refs (Dec 13): smooth eroded 3D mountains with grassy valleys and a rocky riverbed, a desert basin, a top-down RTS map with soft painted hills, a Godot heightmap terrain editor, and NatureBlocks (stylized Godot 4 nature kit), which Luke named as good reference.

## What Luke asked for
- Terrain that looks like those refs: smooth, natural, eroded. No stepped tiles.
- Built from a seed.
- The terrain's texture is also the data: the texture painted at a point says which biome or feature gets built there.

## Pipeline (demo: assets/concepts/style/terrain_pipeline_7.png, tools/concept_art/terrain.py)
1. **Height** from seeded noise (fbm + ridged noise, squared for sharp peaks and wide valleys). Same seed, same world.
2. **Control / biome texture**: one flat colour per biome, picked from height, slope and moisture. This is the data layer: props, cities and features read it by tile (lon/lat to grid cell).
3. **Shaded render**: each biome has a 4-step ramp, picked by hillshade (light from the upper left) with 4x4 Bayer dither. This gives the soft painted-hill look of the RTS ref in pixel art.

## Biome rules
| Biome | Control colour | Rule | Ramp (dark to light) |
|---|---|---|---|
| Water | #1a4a72 | height < 0.26 | #141d3f #1a4a72 #2e86ab #59b4d9, shore line #a3e1f0 |
| Sand / shore | #d4a373 | height < 0.30 | #6b4a3a #a3714e #d4a373 #ecd3a2 |
| Grass | #4f7f3a | default | #1f3a2e #2f5a37 #4f7f3a #86a84a |
| Forest | #1f3a2e | moist > 0.52 and low | #142a24 #1f3a2e #2f5a37 #4f7f3a |
| Rock / cliff | #6a5e6b | slope steep | #262230 #433a4a #6a5e6b #9a8f96 |
| Snow | #ebf3fa | high and not too steep, or very high | #4a6fa5 #9cbde0 #c9def0 #ebf3fa |
Arctic planet: shift thresholds so snow and sea ice dominate (sea ice = snow ramp over water). Desert planet: sand ramp warmed toward #c2703d.

## Look rules
- Slope decides rock: steep faces always show rock, as in the mountain ref. Snow only sits where it is flat enough.
- Light from the upper left, matching the style guide. Shadows stay in cool colours; no black.
- Riverbeds and paths: grey rock ramp along drainage lines (the valley ref).
- Props (trees, rocks, grass tufts, ice blocks) are scattered from the control texture, NatureBlocks style: dense along biome edges, sparse in the middle.
- In 3D (if the thread moves to a 3D terrain): render through a low-res viewport with nearest filtering and these same ramps (posterized lighting), so it still reads as pixel art at the 76 px crew density.

## Plugins checked (for the terrain thread to choose)
- **Terrain3D** (MIT, GDExtension, up to 32 textures, heightmap import, has a code-generated noise demo from memory; check Godot 4.8 support).
- **GDT Terrain Generator** (MIT, Godot 4.6, noise-based chunked terrain, 6 material layers incl. rocky, cliff, snow; seed not documented).
- **NatureBlocks** ($24.99, Godot 4.6, reported working on 4.8 RC2; path-based rivers, lakes, cliffs, mountain ranges + scatter; no seed or splat mentioned; licence bars redistribution, so keep it out of a public repo).

## Landscape scale fix (Dec 13, after QA 38afce0)

Problem: at 25 m per map px the ground reads as big flat camo blocks, and the polar trail is mostly green, so the Arctic is lost.

**Texture scale and contrast**
- The tiled ground texture is not where large-scale variation comes from. Each biome texture is almost flat: a base colour plus one neighbouring ramp step in small specks (1-3 px at drive zoom). Never use steps that are 2 or more apart in one texture.
- Texel density stays at 48 texels/m at zoom 1 (so 24 px/m at drive zoom 2 shows 2 texels per pixel; mipmaps off, so use a texture with no detail under 2 texels).
- Large-scale variation (100 m+) comes from the control map blending biomes, plus height and slope shading through the toon bands. That is what makes it read as landscape, not camo.
- Blend biome edges with a dithered noise mask 2-6 m wide, not hard cells.

**Arctic biome balance for terra / polar trail (latitude above ~70 N)**
| Biome | Target share | Placement |
|---|---|---|
| Snow | 55% | Default everywhere above sea level; fills hollows and north-facing slopes |
| Sea ice | 15% | Over water: snow ramp with berg/melt cracks; open water only in leads |
| Tundra (snow-dusted) | 20% | Only on south-facing or wind-scoured gentle slopes, broken by snow patches |
| Rock | 10% | Steep slopes and ridges |

Tundra uses a muted lichen ramp, not grass green:
`#3e4a4f #5f6e6a #8a9890 #b4c1bb` (dark to light). The temperate grass/forest ramps stay for other planets and lower latitudes.

**Ground scatter on the Arctic**
- Replace the leafy yellow-green tufts with snow tufts (rime `#c9def0` / white `#ebf3fa`, small sastrugi shapes) and sparse lichen tufts (`#8a9890`). Density: about a third of now, clustered on biome edges.
- Crash sites and landing sites sit on snow or sea ice.
