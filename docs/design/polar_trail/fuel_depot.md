# Design doc: North Pole Fuel Depot

- **Area / region:** terra / polar_trail. Trail entry: `north_pole_fuel_depot` (polar, the trail's goal)
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/fuel_depot.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/fuel_depot.png)

## Pitch

A low ribbed drum with a snow-loaded dome roof and a small tank farm, half lost in whiteout. Frosted, faded, a bit abandoned; you made it, but something is off.

## Reference

- Drum-shaped dome building in blue fog with marker poles. Take: drum plus shallow dome, poles, fog.
- Original assignment text: frosted, faded structures, odd tracks, old equipment. Take: tracks, sled, barrels.

## Look

- Silhouette and key shapes: Wide flat drum under a snow-capped lid; two stacked horizontal fuel tanks to the right; scattered barrels and a sled to the left.
- Palette (hex): Overcast: frost-to-rime sky, bone/ash/cement metal, faded ember `#c4472f` band (dithered at 55%), one lit window (lamp).
- Materials / textures: Vertical metal ribbing every 6 px, faded livery, heavy snow load on the roof, fog dither over everything distant.
- Scale (metres) and sprite size (px): Drum about 25 m across. Scene sprite drum about 220x110 px, tanks 110x28 px. Map icon 48x24 px.
- Views needed: top-down map icon, scene-scale side sprite, iso tile for the world map. GUESS: no 3D model needed yet; Modelling may build one to render the sprites.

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
