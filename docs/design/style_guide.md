# Style guide: Arctic (v1.1, 3D pixel art)

- **Owner:** Art & Design
- **Status:** draft, waiting on Luke's review (items marked **GUESS** are not confirmed)
- **Applies to:** terra / polar_trail, the intro incident-report screen, and every Arctic asset Modelling builds
- **Reference:** Luke's environment shots, 2026-12-13 (brutalist station, geodesic dome in snow, cylindrical and drum-dome habitats, 8-wheel blue truck, pixel arctic scenes with aurora, icebergs, sci-fi base under mountains, retro control-room screens, pixel character density sheet). We take mood and shape language from these, never copy them.

## 0. Decisions from Luke (Dec 13, panel answers)

- **Two observers, one view.** Both modes use the same isometric angle. Exploring is an overlanding driving game (the rover is the observer). Character scenes use the same iso angle, plus inserted hero-shot pictures and animations.
- **The brutalist and habitat references are the old settlement.** The stations, domes and cylinders are ruins of the settlement that used to live here. They are places to find resources or to camp out a bad storm, not the crew's base.
- **The North Pole Fuel Depot is a huge megastructure**, inspired by the larger brutalist buildings. To make the reveal land every time, it is hidden by a storm and only revealed when it is properly in frame.
- **Landing sites are not at the Pole.** They are spread around the continent at different distances, nearer to or further from special landmarks.
- **Terrain comes first.** The generator decides the terrain (lakes included); landmarks fit around it. Frozen Lake is any generated frozen lake, not a fixed stop.

## 1. Mood in one line

A cold, quiet, sunlit-or-aurora-lit Arctic where the only warm colours are people, their lights and their warnings.

## 2. Palette

33 colours in 8 ramps. Files: `assets/concepts/style/polar_arctic_v1.gpl` (GIMP / Aseprite / Krita), `assets/concepts/style/polar_arctic_v1.hex` (Lospec / Godot), sheet `assets/concepts/style/palette.png`.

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

## 3. 3D pixel art: camera, density, budgets

**Direction (Luke, Dec 13): the whole game world is 3D with an isometric camera, rendered as 3D pixel art.** Low-poly meshes with small hand-made textures, rendered at low resolution with no filtering, plus an outline shader. References: David Holland's 3D pixel art rendering article (Godot) and the "3D models, then 32x32 textures, then 360p + outline" breakdown.

**Luke (Dec 13): render at 640x360.** Crew 76 px, camera pitch 30. Luke: keep these until the next playtest, then tweak.

| Setting | Value |
|---|---|
| Render | SubViewport 640x360, nearest upscale x3 to 1920x1080 (integer only) |
| Camera | Camera3D orthographic, pitch -30 deg, yaw 45 deg (matches the crew pipeline's 30 deg renders), size 7.5 m (= 360 px / 48 px per m); about 13 m visible across |
| Pixel snap | Snap the camera to the texel grid, then shift the output back by the snap error in screen space (no shimmering) |
| Density | 1 m = 48 screen px; crew 1.8 m = 76 px tall on screen |
| Texel density | **48 texels per metre** on all surfaces, so 1 texel is about 1 screen pixel. Never mix densities. |
| Textures | Tileable materials 48x48 (1 m) or 96x96 (2 m). Unique parts packed in a 256x256 or 512x512 atlas per asset. Only palette colours. Nearest filter, mipmaps off, no normal maps. |
| Outlines | Screen-space, 1 px: depth edges draw a dark line (the darkest step of that material's ramp, or void), convex normal edges draw a 1 px highlight (one ramp step lighter). |
| Lighting | One directional sun, toon-shaded into 3 bands (lit, mid, shadow) that map onto ramp steps. Shadow colour is tinted blue (night ramp), never grey. Smooth the shadow edge to stop flicker. |
| Grass, snow tufts, leaves | Camera-facing billboard quads lit like the ground under them |
| Water and ice | Refraction plus planar reflection; wave lines from one procedural texture |

### Luke's own look test (Dec 13)

Luke's Godot test scene (toon shading, painterly grass shadows, pixelation, angled overhead camera; shaders sent to the Godot base thread, which is the reference implementation). What it adds to the rules above:

- **Shadows are the hero.** Cast shadows are large, soft-valued and dark-teal/blue, and their edges are broken by grass shapes (painterly, brush-like), not straight. Keep that on snow: shadow edges broken by snow tufts and sastrugi.
- **Ground is calm.** Big low-contrast patches of value (like cloud shadow), not fine noise. Detail comes from scattered grass/tuft shapes. This replaces the busy rock dither seen in early terrain shots.
- **Grass/tufts overlap object bases.** Billboard tufts draw over the bottom few pixels of buildings and props, so things sit in the ground instead of on it.
- **Light top-edge highlight instead of heavy outlines.** Objects get a 1 px lighter line on lit top edges; dark outlines stay subtle or come from the shadow itself. **GUESS:** keep the 1 px dark depth outline only where an object meets a same-value background.
- **Two to three toon bands**, flat colour per face, low saturation ground so the coloured objects pop.
- **Camera** in his test looks more top-down (about 50 to 60 degrees). For now we keep 30 degrees (Luke, Dec 13); revisit after the next playtest.

### Poly budgets (triangles)

The low-res render hides detail, so keep silhouettes strong and polygons few. Bevels and small details go in the texture, not the mesh.

| Asset | Budget |
|---|---|
| Crew member | 1,000 to 2,000 (rigged) |
| Rover | 2,000 to 4,000 (8 wheels as separate objects for the rig) |
| Small prop (crate, barrel, pole, rock) | 50 to 300 |
| Medium prop (fuel tank, sled, dish, mast) | 300 to 800 |
| Building (station block set, drum, habitat) | 1,500 to 5,000 each |
| Geodesic dome | 2,000 to 4,000 (lattice as geometry, glass as one inner shell) |
| Terrain | Heightmap terrain (terrain thread), about 1 vertex per metre |

### Modelling deliverables per asset

- `.blend` in `source_art/<area>/`, `.glb` in `assets/models/<area>/` (Blender 5.2, 1 unit = 1 m, origin at the base centre, +Y up in Godot).
- Materials named after their palette ramp (e.g. `concrete`, `snow`, `rover`) so the toon shader can pick ramp steps.
- Texture PNGs at 48 texels per metre, indexed to the palette.
- A test render through the pixel camera, next to the 76 px crew, for the handoff checklist.

### 2D sprites still needed

Map work, the planet/landing zoom, UI and icons stay 2D sprites, rendered or drawn at the 640-wide resolution: map icons 16x16, landmark icons 32 to 64 px, iso map tiles 32x16. Where possible, render them from the same 3D models through the pixel camera so they match.

### Scale cheats

At 640x360 an 8 m rover is about 60% of the screen width, so the camera may need integer zoom steps (x1 close, x2 for driving, by halving texel density in the render or a second camera size). Buildings are slightly compressed (doors 2.0 m = 96 px, storeys 2.6 m) so a three-storey station is not taller than the screen. Map view (planet zoom) keeps the 32x16 iso tile grid as coordinates; the same 3D world is shown from further away.

Sheet: `assets/concepts/style/density.png` (2D scale lineup; the concept sheets are 2D mood paintings, not model sheets).

## 4. Lighting

- **Key light:** low sun from the upper left, all day (polar sun never gets high). Left and top faces lit, right faces in shadow, cast shadows fall to the right.
- **Fill:** sky blue. Shadows are blue (frost, glacier, dusk), never grey or black.
- **Three times of day**, one palette:
  - *Midnight sun*: warm `light` band on the horizon, sun disc with dithered halo, long shadows. (Landing site)
  - *Overcast / whiteout*: flat, low contrast, fog dither over distance, accents faded. (Fuel depot)
  - *Polar night*: night ramp sky, stars, aurora; interior windows and beacons become the key light and spill warm `light` and `lamp` dither onto the snow. (Dome habitat, Frozen Lake)
- **Gradients** in textures and skies use ordered (Bayer 4x4) dithering between neighbouring ramp colours only. In 3D, lighting bands come from the toon shader, not from painted gradients.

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
