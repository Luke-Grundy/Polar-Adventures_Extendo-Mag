# Design doc: Frozen Lake

- **Area / region:** terra / polar_trail. Trail entry: new (GUESS: where it sits on the trail; it is the Level 2 vignette in Luke's Blender plan)
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/frozen_lake.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/frozen_lake.png)

## Pitch

Black lake ice like a mirror under a green aurora, with a snow peak doubled in it and a polar bear crossing. The calm, beautiful stop on the trail.

## Reference

- Pixel aurora over a snow peak reflected in still water with a polar bear. Take: composition, reflection, bear for scale.
- Pixel icebergs on deep blue water. Take: ice colour layering, flat horizon.

## Look

- Silhouette and key shapes: Central snow peak with lower shoulders, flat shoreline, mirror image below, cracks crossing the ice.
- Palette (hex): Night ramp sky, aurora greens, snow peak in powder/rime with glacier/dusk shadows, ice in abyss/storm/glacier/melt.
- Materials / textures: Mirror reflection with 2 px wobble, faded downwards; crack lines (abyss) with melt highlights; snow bank in the foreground.
- Scale (metres) and sprite size (px): Lake fills the view; bear about 100 px long; crew 76 px on the near bank. Map icon 32x16 px (a mirrored peak).
- Views needed: top-down map icon, scene-scale side sprite, iso tile for the world map. GUESS: no 3D model needed yet; Modelling may build one to render the sprites.

## Parts list

| Part | Notes | Department |
|---|---|---|
| Lake ice tiles | Reflective ice, cracked ice, thin ice variant | Modelling |
| Snow peak backdrop | Parallax layer | Modelling |
| Polar bear | Walk cycle, scene scale | Modelling |
| Aurora layer | Animated shader or sprite strip | Systems (shader) |

## Gameplay hooks

Thin ice hazard (cracks spread if the rover stops). Bear encounter event. Aurora is a science fact moment for Narrative.

## Text

To write: aurora and sea-ice facts.

## Done when

- [ ] Reflection works in Godot (shader or mirrored sprite)
- [ ] Bear reads at scene scale
- [ ] Thin ice variant visible
