# Design doc: North Pole Fuel Depot

- **Area / region:** terra / polar_trail. Trail entry: `north_pole_fuel_depot` (polar, the trail's goal)
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/fuel_depot.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/fuel_depot.png)

> **Update (Luke, Dec 13):** the depot is a huge megastructure (inspired by the large brutalist references), not a small drum. It is hidden in a storm and revealed only when properly in frame. Modelling built it as the landing-zone centrepiece (`depot_mesh.glb`). The drum concept below is now a small outbuilding.

## Pitch

A low ribbed drum with a snow-loaded dome roof and a small tank farm, half lost in whiteout. Frosted, faded, a bit abandoned; you made it, but something is off.

## Reference

- Drum-shaped dome building in blue fog with marker poles. Take: drum plus shallow dome, poles, fog.
- Original assignment text: frosted, faded structures, odd tracks, old equipment. Take: tracks, sled, barrels.

## Look

- Silhouette and key shapes: Wide flat drum under a snow-capped lid; two stacked horizontal fuel tanks to the right; scattered barrels and a sled to the left.
- Palette (hex): Overcast: frost-to-rime sky, bone/ash/cement metal, faded ember `#c4472f` band (dithered at 55%), one lit window (lamp).
- Materials / textures: Vertical metal ribbing every 6 px, faded livery, heavy snow load on the roof, fog dither over everything distant.
- Scale (metres) and poly budget: Drum 14 m across, 4 m wall plus a 1.5 m dome lid. Tanks 8 m long, 2 m across. Drum about 2,000 tris, tank 400 to 800 each, barrels and sled under 300 each.
- Views needed: 3D model (.glb, low-poly, 48 texels/m, budget in style guide section 3), test render through the iso pixel camera next to the 76 px crew. The concept image is a 2D mood painting, not a model sheet.

## Parts list

| Part | Notes | Department |
|---|---|---|
| Drum building | Ribbing, faded band, door with steps, two small windows | Modelling |
| Fuel tanks | Two horizontal tanks on saddles, livery stripes, pipe to drum | Modelling |
| Barrels + sled | Half buried | Modelling |
| Odd tracks | Two-row footprint decal that crosses the scene | Modelling |
| Ending text | Arrival and the 'something is off' hook | Narrative & Science |

## Gameplay hooks

End of the trail: refuel, final quiz, ending. The odd tracks can seed the next chapter.

## Text

Assignment description for the depot stays.

## Done when

- [ ] Reads as drum plus tanks at 48 px
- [ ] Whiteout and clear variants
- [ ] Faded accents (dithered), not full strength
