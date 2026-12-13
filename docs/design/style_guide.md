# Style guide: Arctic (v1)

- **Owner:** Art & Design
- **Status:** draft, waiting on Luke's review (items marked **GUESS** are not confirmed)
- **Applies to:** terra / polar_trail, the intro incident-report screen, and every Arctic asset Modelling builds
- **Reference:** Luke's environment shots, 2026-12-13 (brutalist station, geodesic dome in snow, cylindrical and drum-dome habitats, 8-wheel blue truck, pixel arctic scenes with aurora, icebergs, sci-fi base under mountains, retro control-room screens, pixel character density sheet). We take mood and shape language from these, never copy them.

## 1. Mood in one line

A cold, quiet, sunlit-or-aurora-lit Arctic where the only warm colours are people, their lights and their warnings.

## 2. Palette

32 colours in 8 ramps. Files: `assets/concepts/style/polar_arctic_v1.gpl` (GIMP / Aseprite / Krita), `assets/concepts/style/polar_arctic_v1.hex` (Lospec / Godot), sheet `assets/concepts/style/palette.png`.

| Ramp | Colours | Rule |
|---|---|---|
| Night | void `#0b1026`, abyss `#141d3f`, storm `#1d2b53`, dusk `#2b3f73`, slate `#3d5a99` | All shadows sit in this ramp. No pure black, no neutral grey shadows. Storm is the carried-over UI background. |
| Snow | glacier `#4a6fa5`, frost `#6c93c4`, powder `#9cbde0`, rime `#c9def0`, white `#ebf3fa`, light `#ebe1d2` | Snow is never pure white; white is only the highlight and the snow cap on top faces. Light is the warm low-sun tint and the carried-over UI text colour. |
| Ice | trench `#1a4a72`, berg `#2e86ab`, melt `#59b4d9`, glint `#a3e1f0` | Glacial ice, open water, lake ice, glass specular. Saturated cyan is for ice only. |
| Concrete | char `#2c303b`, basalt `#474d5b`, cement `#6b7180`, ash `#9499a3`, bone `#c3c1ba` | Brutalist structures. Slightly blue greys so they sit in the snow. |
| Rock | coal `#262230`, shale `#433a4a`, flint `#6a5e6b` | Exposed rock, cliff faces, ravines. Purple-brown, so rock reads apart from concrete. |
| Accent | ember `#c4472f`, signal `#f08a3c`, lamp `#ffc56b`, glow `#ffe9b0` | The only warm saturated colours. Used for crew parkas, interior light, beacons, flags, danger. Keep under ~5% of any screen so they always pull the eye. |
| Aurora | deepgreen `#147a63`, aurora `#2fd18a`, mint `#9df5c4` | Night skies only, plus faint reflections on ice. |
| Rover | rovernavy `#235f80`, rover `#3d9cc4`, roversky `#8fd0e8` | Expedition vehicle livery (from the blue 8-wheel truck). Reserved for the player's vehicle and gear so it reads as "ours". |

## 3. Pixel density and scale

Two scales. **GUESS: confirm both.**

**Scene scale** (intro room, landmark scenes, station interiors, any close view), from Luke's character sheet:

- Crew: **76 px tall** (about 20 to 24 px wide) = 1.8 m, about 42 px per metre.
- Buildings are compressed, as in most pixel games: door 96 px, one storey 112 px, crate 34 px, rover about 210 px long (real truck is ~8 m; we show it ~5 m), polar bear about 100 px.
- At the 640x480 viewport, a crew member is about one sixth of screen height. A three-storey station fills most of the screen, so stations are framed from a distance or partly off screen.
- No mixed resolutions: every sprite is drawn at 1x and scaled by whole numbers only (project uses integer scaling).

**Trail / planet map scale** (the iso world from Planet Systems):

- Iso tiles 32x16, map icons 16x16, landmark icons 32 to 64 px wide.
- A landmark on the map is a simplified silhouette of its scene-scale design (same colours, same main shape).

Sheet: `assets/concepts/style/density.png`.

## 4. Lighting

- **Key light:** low sun from the upper left, all day (polar sun never gets high). Left and top faces lit, right faces in shadow, cast shadows fall to the right.
- **Fill:** sky blue. Shadows are blue (frost, glacier, dusk), never grey or black.
- **Three times of day**, one palette:
  - *Midnight sun*: warm `light` band on the horizon, sun disc with dithered halo, long shadows. (Landing site)
  - *Overcast / whiteout*: flat, low contrast, fog dither over distance, accents faded. (Fuel depot)
  - *Polar night*: night ramp sky, stars, aurora; interior windows and beacons become the key light and spill warm `light` and `lamp` dither onto the snow. (Dome habitat, Frozen Lake)
- **Gradients** use ordered (Bayer 4x4) dithering between neighbouring ramp colours only, never across ramps.

## 5. Material language

| Material | How to draw it |
|---|---|
| Snow | Rime body, white crest line on every top edge, wind ripples (sastrugi) as short powder lines with a white top pixel. Drifts bank against the windward (left) side of anything standing. |
| Snow caps | Every horizontal top face gets a white cap with a rime edge and a few pixels of lip hanging over the front. This is the strongest "Arctic" cue. |
| Brutalist concrete | Big plain blocks, stacked and cantilevered. Formwork seams as dotted lines on a 16x12 grid, a few stained panels, vertical stain drips under openings, a darker grime band at the base. No ornament. |
| Glass | Abyss with a single glint diagonal by day. At night it is lamp with a glow strip along the bottom. |
| Metal (habitats, tanks, masts) | Clean bands of bone / ash / cement, 1 px highlight line, vertical ribbing every 6 px on drums. Masts get a red beacon tip. |
| Ice | Horizontal layers (berg, melt, glint), cracks as abyss lines with a melt highlight above, reflections mirrored with a slight wobble and faded into the darkest ice colour. |
| Rock | Flint lit side, shale and coal shadow; only shows where snow can't stick (cliffs, ravines). |
| Markers | Signal-and-white striped poles every few metres, orange flags at corners. They make routes and scale readable. |

## 6. Silhouette rules

- Every location needs one shape you can read at 32 px on the map: stacked blocks (station), dome (habitat), drum plus tanks (depot), mountain plus mirror (lake), striped pole plus flags (pole landing site).
- Keep a 1 to 2 px gap of sky or snow around important silhouettes; don't let buildings merge into mountains.
- Human-made things are rectangular and level. Nature is diagonal and broken. The contrast carries the story.

## 7. UI consistency (intro incident-report screen)

- UI uses storm `#1d2b53` panels and light `#ebe1d2` text, as the current theme does.
- The retro control-room reference suggests a CRT look: storm background, glint and mint for data, lamp for highlights, ember for alerts. **GUESS**
- The planet zoom in the landing selector should use the same ramps, so the 2D background and the UI feel like one scene.

## 8. Open questions

See the Art & Design section of the progress panel (Attention tab).
