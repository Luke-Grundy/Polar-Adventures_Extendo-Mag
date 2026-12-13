# Design doc: Research station

- **Area / region:** terra / polar_trail. Trail entry: `research_station` (tundra, existing trail landmark)
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/research_station.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/research_station.png)

> **Update (Luke, Dec 13):** the brutalist buildings are ruins of the old settlement: places to scavenge resources or shelter from a storm. The larger blocks also inspire the North Pole Fuel Depot megastructure.

## Pitch

A brutalist concrete station, stacked and cantilevered blocks with a long lit observation band, standing alone on the tundra. Solid, a little stern, and the warmest light for miles.

## Reference

- Brutalist block station in snow (voxel render): stacked boxes, two-tone panel blocks, antenna masts with red tips, snow on every top face. Take: massing, snow caps, masts.
- Cantilevered concrete station at dusk (digital painting): overhanging volumes, warm interiors against blue snow, vehicles parked below. Take: cantilever, warm-on-cold lighting.
- Original assignment text: battered metal hut, leaning antenna, notebooks, specimen jars, maps. Take: props inside and a leaning mast.

## Look

- Silhouette and key shapes: Three stacked blocks: long low wing (left), tall core with a cantilevered upper volume overhanging left, slim tower (right). Two masts on the cantilever, one on the tower.
- Palette (hex): ash `#9499a3` / cement `#6b7180` / basalt `#474d5b` / char `#2c303b` concrete, white `#ebf3fa` caps, lamp `#ffc56b` + glow `#ffe9b0` windows, ember `#c4472f` livery panel and beacons.
- Materials / textures: Board-formed concrete (16x12 seams, stains, grime band). Glass bands with mullions every 8 to 10 px. Snow drifts banked on the left walls.
- Scale (metres) and poly budget: Footprint about 40x15 m, tallest block 3 storeys (about 8 m, storeys 2.6 m). Budget 1,500 to 5,000 tris per block, 5 blocks. Larger than one screen (about 20 m across), so it is seen in parts or from the map zoom.
- Views needed: 3D model (.glb, low-poly, 48 texels/m, budget in style guide section 3), test render through the iso pixel camera next to the 76 px crew. The concept image is a 2D mood painting, not a model sheet.

## Parts list

| Part | Notes | Department |
|---|---|---|
| Main core block | Tall block, entrance with lit double door | Modelling |
| Cantilever block | Overhangs ~25% left, observation window band, two masts | Modelling |
| Low wing | Livery panel, row of small windows | Modelling |
| Tower | Vent slots, mast with beacon | Modelling |
| Annex | Two window bands (one dark), dish on roof | Modelling |
| Props | Specimen jars, notebooks, map table, leaning antenna (from the assignment) | Modelling |
| Landmark text | Rewrite for a concrete station, or keep the hut and treat this as a later upgrade | Narrative & Science |

## Gameplay hooks

Rest stop and research point on the trail: the Scientist crew role gets a bonus here. Possible event: power failure, windows go dark (the dark window band already shows how).

## Text

Assignment description stays until Narrative rewrites it. GUESS: the brutalist station replaces the 'battered metal hut'.

## Done when

- [ ] Silhouette matches the concept at 48 px and at scene scale
- [ ] Only palette colours used
- [ ] Snow caps on every top face
- [ ] Lit and unlit window variants
- [ ] Map icon delivered
