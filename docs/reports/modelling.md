# Modelling report: systems built for prototype-v2

Department: Modelling (`source_art/`, `assets/models/`, `assets/sprites/`, `tools/character-pipeline/`).
State at tag `prototype-v2` (7d64300). All models are original or come from licensed packs listed in `CREDITS.md`.

| System | What it does | Where it lives |
|---|---|---|
| Crew models | Three live 3D crew with six animations, toon-shaded in the pixel world | `assets/models/crew/` |
| Expedition rover | Haul-truck-sized 8x8 rover with a walk-in cabin for the close third-person stop view | `assets/models/props/rover*` |
| Fuel depot megastructure | A 394 m arctic refinery arcology at the centre of the landing zone, with 4 landing pads | `assets/models/props/depot*` |
| Palette prop script | A generic root script that gives any generated .glb the shared toon look and its lights | `assets/models/props/palette_prop.gd` |
| Build scripts (Blender) | Regenerate every model above from code, headless | `tools/character-pipeline/` |
| Arctic locations | Research station, dome habitat, depot outbuilding, frozen lake and landing site, with 32x32 palette textures and map icons | `assets/models/props/<icon>*`, `assets/sprites/icons/` |
| 2D sprite renderer | Renders models to pixel sprites for map icons and 64x64 course work | `tools/character-pipeline/render_pixel.py` |

## 1. Crew models

**What it does.** The Scientist, Historian and Ship Engineer are real-proportion 3D bodies, about 1.85 m tall and about 2k tris each, with outfit shells and props. At the game's scale (1 m = 48 px) they render about 76 px tall. Each one has six clips: `idle`, `walk`, `run`, `kick`, `get_up` and `knock_down`.

**Where it lives.**
- `assets/models/crew/<role>.glb` for `scientist`, `historian` and `ship_engineer`, with their textures.
- `assets/models/crew/crew_model.gd` (class `CrewModel`):
  - `ROLES`
  - `spawn(role)` instances a role.
  - `stylize(root)` swaps in `PixelMaterials.toon` with the glb's albedo.
  - `anim_player(root)`
  - `play(root, anim, speed)` plays a clip, with idle and walk looping.
- `source_art/crew/*.blend` holds the sources. `source_art/animation/mixamo_base.glb` is the clip source (Mixamo, private repo only).
- Built by `tools/character-pipeline/build_crew.py`. It cuts the bodies from Quaternius Universal Base Characters (CC0) and retargets the Mixamo clips onto that skeleton.

**Inspector tunables.** The crew have none of their own. Placement and pacing live on `trail_world_3d.tscn`: `crew_stand_off_m` (5.5) is the distance from the rover where the crew stand, and the crew walking speed is matched to the walk stride. The saved `Crew` node holds one model per role, so you can move or swap them in the editor.

**How it's tested.**
- `tests/run_checks.gd` drives the real trail scene end to end (the "Mountain Pass run reaches the depot" check), which spawns the crew and plays their clips.
- At build time, a headless load check confirmed all six clips and heights of 1.83 to 1.87 m.
- Screenshots: `godot_crew3d_640x360_x2.png` in the project previews.

**Open.**
- The body choice per role is a guess: female Scientist, male Historian with a beard, male Engineer.
- The Mega Man Legends-style painted faces and textures are still basic albedo.
- There's no dedicated crew test in `run_checks.gd` yet. The proposed check: every role spawns with 6 clips and is 1.7 to 2.0 m tall.

## 2. Expedition rover

**What it does.** An original 8x8 tracked haul-truck rover, about 14 x 8 x 7.5 m with 3.6 m tyres and about 3.4k tris. At stops the camera moves inside a walk-in cabin, built in the mood of a retro-80s sci-fi bridge: pilot and copilot seats, a nav station, an engineer station, a wall screen and a diagnostics screen.

**Where it lives.**
- `assets/models/props/rover.tscn`, with root script `rover_model.gd`, wraps the mesh in `rover_mesh.glb`. The source is `source_art/rover/rover.blend`.
- Built by `tools/character-pipeline/build_rover.py`.
- Named nodes the other teams use:
  - Camera: `Cam_Interior` and `Cam_Interior_Target`.
  - Hidden for the interior view: `Exterior_CabShell`.
  - Cabin: `Seat_Pilot`, `Seat_Copilot`, `Station_Nav`, `Station_Engineer`, `Screen_Wall`, `Screen_Diag`.
  - Crew exit: `Door_Exit`, a hatch on the -X side.
  - Lights: `Light_<COLOUR>_<n>`.
- `set_cab_open(open)` hides or shows the cab shell.

**Inspector tunables.** `lamp_energy` (0.9) and `lamp_range` (2.8 m) set the cabin OmniLights, which are added at each `Light_` marker in the palette colour named in the marker.

**How it's tested.**
- `run_checks.gd` drives the trail scene with the rover.
- First renders showed the cabin from `Cam_Interior` at a 62° lens with the shell hidden: `rover_exterior_x2.png`, `rover_cabin_x2.png` and `rover_cutaway_x2.png`.
- Dec 13 fix: the first `Cam_Interior` spot sat inside the ASH ceiling pipe (Luke's grey-wall cabin shot). Moved to Godot rover space (1.9, 5.0, 2.6), between `Rib_0` and `Rib_1` with a free 1 m column above for the roof drop, looking at `Cam_Interior_Target` (-0.9, 3.8, 5.6): the same spots as `CameraRig.cabin_eye` / `cabin_look`. Check render at 76°: `modelling/cabin_from_marker_x2.png` in project files.

**Open.**
- The cabin screens are flat colour. The wall screen and diagnostics UI could be projected onto `Screen_Wall` and `Screen_Diag`.
- There's no rig yet (Blender plan Levels 6 and 7): wheels and suspension don't animate.

## 3. Fuel depot megastructure

**What it does.** The landing zone's centrepiece, at city-block scale, and an original design:
- A 3-tier octagonal podium 240 m across, with window bands and a lit gate.
- A 250 m spire with ring decks, light seams, a glass crown, a flare stack and aviation lights. The top is about 394 m.
- Four satellite towers, 150 to 170 m tall, joined by sky bridges.
- Six spherical fuel tanks.
- Four landing pads on the diagonals at r = 150 m.

It's about 4.7k tris with 44 lights, and its footprint radius is about 170 m.

**Where it lives.**
- `assets/models/props/depot.tscn`, with root script `palette_prop.gd`, wraps the mesh in `depot_mesh.glb`. The source is `source_art/depot/depot.blend`.
- Built by `tools/character-pipeline/build_depot.py`.
- Markers: `Rover_Stop`, in front of the gate on local +Z (0, 0, 135), `LandingPad_0..3` and `Light_*`.
- `PropFactory` loads it for the depot landmark. `trail_world_3d` turns the gate toward the trail, sets the depot back by its footprint and flattens the ground under it.

**Inspector tunables.** On `depot.tscn`, `lamp_energy` is 2.5 and `lamp_range` is 45 m.

**How it's tested.**
- `run_checks.gd`: every landing site reaches the depot, and the Mountain Pass run reaches the depot in the real scene.
- Renders: `depot_wide_x2.png`, `depot_from_ground_x2.png` and `depot_rover_scale_x2.png`.

**Open.**
- The pads are geometry plus markers only. The wall screen team decides which landing site maps to which pad.
- The flare and the beacon lights are static, with no flicker.
- Snow on the upper tiers is only on the caps.

## 4. Palette prop script

**What it does.** Any generated .glb can get the project look without code. The script replaces each surface's material with `PixelMaterials.toon(albedo)`, so the depth and normal outline still work, and it adds an OmniLight at every `Light_<COLOUR>_<n>` empty, using the Art & Design palette colour named in the marker.

**Where it lives.** `assets/models/props/palette_prop.gd`. It's a generic copy of the rover's logic, and new props should use it.

**Inspector tunables.** `lamp_energy` and `lamp_range`.

**Open.** `rover_model.gd` could extend it rather than duplicate the light code.

## 5. Build scripts (Blender, headless)

**What it does.** Every model is generated from Python, so a change is a code edit plus a re-run, and the `.blend` is committed next to each export.

**Where it lives.** `tools/character-pipeline/`:
- `build_crew.py`, `build_rover.py`, `build_depot.py`
- `import_base.py` (Quaternius import) and `mixamo_lowpoly.py`
- `glb_info.py` (inspects a glb) and `preview.py`

The commands are in the README there.

**How to run.** `pip install bpy==5.2.5` (Blender 5.2 LTS) in a venv, then `python build_depot.py --out source_art/depot/depot.blend --glb assets/models/props/depot_mesh.glb`. 1 unit = 1 m. Each script prints its tri count and sizes as a quick check.

**Open.** There's no CI job that rebuilds the models and diffs them.

## 6. 2D sprite renderer

**What it does.** Renders a rigged model in 3 passes (ID, light, depth) with Cycles, then snaps the result to a 3-tone palette with a 1 px outline. The output is a sprite sheet and per-frame PNGs.
- `--preset game` gives 64x96 cells with the figure 76 px tall.
- `--preset course` gives 64x64 for the course rules (black means transparent).

**Where it lives.** `tools/character-pipeline/render_pixel.py` and `palettes.json`. It covers 8 directions, and `--actions Name:N` sets the frames per clip.

**Inspector tunables.** None. It's a command-line tool, so its options are command-line flags.

**Open.** Map icons for the locations come from `render_locations.gd` (section 7) instead, so they match the in-game toon look.

## 7. Arctic locations (issue #45)

**What it does.** The five places from Art & Design's `docs/design/polar_trail/` docs, built to the style guide: low poly, palette colours only, 32x32 pixel textures mapped at 48 texels per metre (box-projected in world space, so they line up and never stretch), white snow caps, drifts on the windward side, footings below ground so slopes never show a gap.

| Icon (PropFactory) | Size | Tris | Notes |
|---|---|---|---|
| `station` | 41 x 13 m, 17 m to the mast tip | 752 | low wing, core with lit door, cantilever with observation band, tower, annex with dish, bent antenna |
| `dome_habitat` | 26 x 26 m | 1,878 | 12 m geodesic lattice over glass, airlock, cylinder cabin on legs, guyed mast, guide lights |
| `depot_outbuilding` | 32 x 24 m | 1,548 | ribbed drum, faded ember band (dithered), two tanks, barrels, sled, odd tracks, striped Pole marker. Placed by `depot.tscn` beside the gate |
| `frozen_lake` | 38 x 30 m | 2,314 | black ice with cracks, thin-ice patch (`ThinIce`), snow rim, ice slabs, static polar bear |
| `landing_site` | 20 m pad | 908 | striped poles, corner flags, H, five crates (supply colours), chute, ridges. `landing_site.tscn` adds `Rover_Stop` (rover starts on the pad) and the crash wreck |

**Where it lives.** `tools/character-pipeline/build_locations.py` (all five, `--only` for one) -> `source_art/locations/<icon>.blend` and `assets/models/props/<icon>_mesh.glb`, wrapped by `<icon>.tscn` (`palette_prop.gd`). Map icons `assets/sprites/icons/<icon>_32.png` / `_16.png` and review shots from `render_locations.gd`. Crash-site templates now use `landing_site`; new templates `16_dome_habitat`, `17_frozen_lake`.

**Inspector tunables.** `palette_prop.gd` gained `lights_on`: off darkens every `Windows_*` mesh and the lamps (power-cut event, unlit variants).

**How it's tested.** `run_checks.gd` (generated maps and the full trail run place the props). Shots: project files `modelling/locations/`.

**Open.** Polar bear is static (rig + walk cycle next). Lake ice has no reflection yet (Water shader, Camera & Rendering). Real generated lakes don't use the ice textures yet (Planets inbox). Night/whiteout variants come from scene lighting, not separate models.
