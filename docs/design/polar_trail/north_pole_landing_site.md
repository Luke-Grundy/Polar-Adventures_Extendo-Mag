# Design doc: North Pole landing site

- **Area / region:** terra / polar_trail. Trail entry: GUESS: the single landing site the intro selects (Luke: "always the north pole of the Earth-like planet")
- **Type:** location
- **Status:** draft (v1, waiting on Luke's review)
- **Requested by:** Luke, 2026-12-13
- **Concept:** `assets/concepts/polar_trail/landing_site.png`
- **Style guide:** `docs/design/style_guide.md`

![concept](../../../assets/concepts/polar_trail/landing_site.png)

> **Update (Luke, Dec 13):** landing sites are not at the Pole. They are spread around the continent at different distances from special landmarks. This doc now describes a landing site in general; the striped Pole marker belongs to the depot area.

## Pitch

Flat sea ice in midnight sun, a landing pad marked out with orange poles and flags, supply crates dropped beside it and the blue rover rolling in. The start of the expedition: bright, open and exposed.

## Reference

- Blue 8-wheel arctic truck. Take: rover shape and livery.
- Pixel icebergs, low pressure ridges. Take: horizon ridges.

## Look

- Silhouette and key shapes: Low horizon with jagged pressure ridges, a big red-and-white striped pole with a globe (the Pole), a perspective square of orange poles.
- Palette (hex): Midnight sun: frost/powder/rime sky with a warm light `#ebe1d2` horizon band, sun disc glow, ember pad markings, rover blues, five crate colours: food lamp `#ffc56b`, water rover `#3d9cc4`, fuel ember `#c4472f`, oxygen white `#ebf3fa`, equipment cement `#6b7180` (same hues as Modelling's placeholders, snapped to the palette).
- Materials / textures: Flat snow with sastrugi, sun glare dither on the horizon, ice ridges in white/melt/berg.
- Scale (metres) and poly budget: Pad 20 m square (fills most of a screen), poles 1.5 m, Pole marker 3 m. Crates 0.8 m cubes, under 150 tris each. Rover about 8 m long, 2,000 to 4,000 tris.
- Views needed: 3D model (.glb, low-poly, 48 texels/m, budget in style guide section 3), test render through the iso pixel camera next to the 76 px crew. The concept image is a 2D mood painting, not a model sheet.

## Parts list

| Part | Notes | Department |
|---|---|---|
| Landing pad | Pole-and-flag square, H marker | Modelling |
| Pole marker | Striped pole with globe | Modelling |
| Supply crates | Five colours, matches data/supplies | Modelling |
| Rover | Already in Modelling's plan (Level 5) | Modelling |
| Pressure ridges | Horizon tiles | Modelling |

## Gameplay hooks

Where the game starts after the incident report picks the site. Unload crates, pick crew.

## Text

Landing blurb for the Pole.

## Done when

- [ ] Crate colours match the supply data
- [ ] Pad reads from the map icon
- [ ] Midnight sun palette only
