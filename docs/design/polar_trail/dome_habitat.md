# Design doc: Dome habitat

- **Area / region:** terra / polar_trail. Trail entry: new (GUESS: a crew base or a new landmark; not in the current trail list)
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/dome_habitat.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/dome_habitat.png)

> **Update (Luke, Dec 13):** the dome and cylinder habitats are part of the old settlement: resource and storm-shelter sites, not the crew base or the intro room.

## Pitch

A geodesic glass dome dug into a snow ridge under the aurora, with a cylindrical habitat on legs beside it. It feels like a lantern hidden in the snow.

## Reference

- Geodesic dome half-buried in a snow bank at night, red beacon, tunnel entrance. Take: dug-in placement, lattice, beacon.
- Cylindrical white habitat on splayed legs with portholes and a guyed mast. Take: annex shape, legs, portholes.
- Drum-shaped dome building in blue fog. Take: soft night atmosphere.

## Look

- Silhouette and key shapes: Half-ellipse dome set into a dark cut in a ridge; a short barrel-vault airlock in front; a tall white cylinder on legs to the right with a guyed mast.
- Palette (hex): Night ramp sky (void to dusk), dome glass abyss `#141d3f` / storm `#1d2b53` with bone `#c3c1ba` lattice, glint `#a3e1f0` and lamp `#ffc56b` panels, aurora greens above.
- Materials / textures: Triangulated lattice (bone main struts, ash diagonals). Glass dark with scattered glints by night. Cylinder in white/rime/powder with seams.
- Scale (metres) and poly budget: Dome 12 m across, 6 m high. Cylinder habitat 4 m wide, 5 m tall on 1 m legs. Dome 2,000 to 4,000 tris, cylinder about 800.
- Views needed: 3D model (.glb, low-poly, 48 texels/m, budget in style guide section 3), test render through the iso pixel camera next to the 76 px crew. The concept image is a 2D mood painting, not a model sheet.

## Parts list

| Part | Notes | Department |
|---|---|---|
| Geodesic dome | Glass lattice, beacon on top | Modelling |
| Airlock tunnel | Barrel vault, lit door | Modelling |
| Cylinder habitat | Legs, portholes, seam | Modelling |
| Guyed mast | Two guy wires, beacon | Modelling |
| Guide-light poles | Small red lights leading to the door | Modelling |

## Gameplay hooks

GUESS: safe shelter in storms or the crew's home base between trips. Aurora night event fits here.

## Text

To write once Luke confirms what the dome is.

## Done when

- [ ] Reads as a dome at 32 px
- [ ] Night and day variants
- [ ] Warm door light spill on snow
- [ ] Only palette colours
