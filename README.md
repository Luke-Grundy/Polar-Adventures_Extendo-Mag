# Polar Adventures: Extendo-Mag

Repo where I completely over-spec a first-year coding class assignment so it can work as a minigame inside my other game.

It started as COMP 1405 Assignment 6 (Polar Adventures), a text adventure about driving a supply trail to the North Pole. This repo rebuilds it in **Godot 4.8** as the base environment for all my games: a 2D control room where you file an incident report, and a 3D pixel-art world where your crew drives a rover across a generated Arctic trail. Everything is built from one **world seed**, so the same seed always gives the same solar system, planet, terrain, crash sites, events and story.

![Incident report with the wall screen on the system scan](docs/media/01_system.png)

**Status (Dec 15, 2026):** `prototype-v2` plus a main menu, Settings with live previews, a debug launcher, an in-game systems codex, a lit solar system (sun flares, starfield, asteroid belt, planet phases), terrain-aware roads and a second landing region. Playable from the main menu to the fuel depot at the pole. Day-to-day work lands on `claude/godot-base` and is tracked in [GitHub issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues).

**New here? Read the [full game walkthrough](docs/WALKTHROUGH.md)**: every file and system, with diagrams, the design decisions behind them and where to add features.

---

## Contents

- [Walkthrough](docs/WALKTHROUGH.md)
- [How a run plays](#how-a-run-plays)
- [Features](#features)
- [Run it](#run-it)
- [Controls](#controls)
- [Checks and tools](#checks-and-tools)
- [Repository layout](#repository-layout)
- [Documentation](#documentation)
- [What's next](#whats-next)
- [Credits](#credits)

## How a run plays

0. **Main menu.** PLAY, SETTINGS, DEBUG (start any part of the game on its own), SYSTEMS (an in-game codex of every system as charts and tables).
1. **Control room.** You are the reporting officer for a research vessel that went down near Terra's north pole. On the right is the incident report: your name, role (Scientist, Historian or Ship Engineer), season, crew and the **World seed**.
2. **Wall screen.** On the left, the screen narrows down where the crew landed in five stages. Press **REFINE** (or click the planet with the beacon) to go from the solar system, to Terra's orbit, to the planet, to a region (the North Pole or the Fjord Peninsula), to the survey map, then pick one of the crash sites.
3. **Submit the report.** The screen zooms in and hands over to the trail.
4. **The trail.** The rover starts at the crash site in a 3D isometric world. At each stop you choose the next trail, the rover drives there along a road that follows the terrain (travel events can hit your supplies), and the crew climbs out while the field journal describes the place.
5. **Reach the fuel depot** at the pole to finish. Along the way you can take a field quiz at each stop, check the rover in the diagnostics screen, and save.

## Features

### Main menu, settings, debug tools

| Main menu | Settings > Visuals (live preview) | Debug launcher |
|---|---|---|
| ![Main menu](docs/media/walkthrough/menu.png) | ![Settings](docs/media/walkthrough/settings_visuals_tab_x2.png) | ![Debug launcher](docs/media/walkthrough/launcher.png) |

- **Settings:** General and Visuals tabs. Visuals has 42 sliders in subtabs (Sun, Stars, Light, Orbits, Camera, Planet); hover any setting for a description and a live preview. Sun flare, starfield and planet lighting can follow the world seed or be picked by hand.
- **Debug launcher** (DEBUG or F6): start the trail, cabin, HUD or wall screen on its own with a stubbed run. F7 camera, F8 hold, F9 relaunch, F10 back.
- **Systems codex** (SYSTEMS): every game system as tables, bar charts and flow diagrams, plus field-guide pages for Arctic animals and fossils.
- **Pause menu** (Esc): resume, settings, main menu, quit.

### Incident report and wall screen (2D control room)

The opening scene is a 640x480 pixel-art control room. The wall screen is a hologram-style display that zooms through five stages, all generated from the world seed:

| Orbit lock | Planet |
|---|---|
| ![Orbit lock stage](docs/media/02_orbit.png) | ![Planet stage](docs/media/03_planet.png) |
| **Region (North Pole or Fjord Peninsula)** | **Crash site survey** |
| ![North pole stage](docs/media/04_region.png) | ![Crash site survey stage](docs/media/05_site.png) |

- **System / Orbit:** a seeded solar system (a star and five planets, each a different [Pixel Planets](https://github.com/Deep-Fold/PixelPlanets) type) with orbit paths, a seeded asteroid belt, a sun lens flare, a starfield planted in space and phase-correct planet lighting (rim light and eclipse corona). REFINE flies the same camera in to lock onto Terra's orbit.
- **Planet:** a 3D layered globe of Terra with a lat/lon grid and the beacon's flight path.
- **Region:** a top-down map of Terra's north with two landable regions, the North Pole and the Fjord Peninsula. Click one to switch, then REFINE to land there.
- **Site:** a top-down map of the survey area, drawn from the same terrain generator the 3D world uses. The site map shows the crash sites and points of interest on a lettered grid; the trails between them stay hidden until you drive them.
- **Pixel density rule:** nothing is scaled. Every body is redrawn at its true apparent size, and all text uses native 8 px pixel fonts (Press Start 2P for headings, Silkscreen for body).
- Type a number or a word in **World seed** (or press RESCAN) and the whole system, map and report number regenerate.

![Incident report filled in, crash site chosen](docs/media/06_report.png)

### 3D pixel-art trail world

The trail is a real 3D world drawn to look like pixel art: low-poly models with a toon shader and depth outlines, rendered at 640x360 with no filtering and scaled up by whole pixels.

| At the crash site: choosing the next trail | Driving (zoomed out) |
|---|---|
| ![Route choice at the crash site](docs/media/07_trail.png) | ![Rover on the trail](docs/media/08_driving.png) |
| **Roads that follow the terrain** | **Fjord Peninsula** |
| ![Rover on a graded road](docs/media/walkthrough/trail3d_road_1.png) | ![Rover in the Fjord Peninsula](docs/media/walkthrough/fjord_trail_3d.png) |

- **Terrain at people scale:** a 2.56 x 1.6 km region built with the [Terrain3D](https://github.com/TokisanGames/Terrain3D) plugin. Sea ice, tundra, glaciers and mountains with an Arctic palette, roads between stops that a route planner lays along the easiest ground (around steep slopes and water), level pads at each stop, and streamed scatter (snow tufts, rocks, boulders).
- **Generated trail map:** the fuel depot sits on the pole, crash sites on a seeded ring near the edge, and points of interest on cells whose biome fits. Trails are one-way toward the depot, so every route can reach the goal.
- **Cameras:** a close orthographic **Micro** view, a wide perspective **Macro** travel shot that orbits the rover and looks toward the next objective, and a **Cabin** view inside the rover at each stop. The camera snaps to whole texels so the pixels never shimmer while moving.
- **Travel events:** rolled per km from a seeded deck, filtered by biome, and they change your supplies.
- **Field journal:** every place, event and arrival is written in one short "field journal" voice. Arrival text adds a note for your role and names the real trails onward from the generated map.
- **Field quiz:** 32 Arctic questions, paid out once per stop.
- **Save and load:** saves store only the seed and generator states; the world is rebuilt from the seed, so a loaded run continues identically.

### Rover and inventory

![Rover diagnostics screen](docs/media/09_diagnostics.png)

- The rover is an 8x8 tracked haul truck with cargo bays for five supplies: food, water, fuel, oxygen and equipment.
- **Diagnostics screen** (Tab or I): a see-through, top-down x-ray of the rover with its bays, fill levels and a manifest, plus Drive, Life Support and Power screens.
- **Seeded wear:** each run rolls the condition of the eight wheels, hull and battery.
- Hooks are in place for the upcoming bidding stage, which will replace the original assignment's shop.

### Crew, rover and depot models

| Crew (Scientist, Historian, Engineer) | Fuel depot | Rover cabin |
|---|---|---|
| ![Crew walk cycle in 8 directions](docs/media/10_crew.png) | ![Fuel depot megastructure](docs/media/11_depot.png) | ![Inside the rover cabin](docs/media/12_cabin.png) |

- Three crew members built on Quaternius base characters with their own outfits and props, rendered about 76 px tall in game, with idle, walk, run and reaction animations.
- Every model (crew, rover, depot) is generated by headless Blender Python scripts in `tools/character-pipeline/`, so a change is a code edit plus a re-run. The `.blend` sources live in `source_art/`.
- A sprite renderer turns rigged models into 8-direction pixel sprite sheets for 2D use.

## Run it

**Windows build:** each prototype is exported as `PolarAdventures_prototype-vN_win64_<hash>.zip` (recipe in [docs/workflow.md](docs/workflow.md)). Unzip it and run `PolarAdventures.exe`, keeping the `libterrain` DLL beside it.

**From source:**

1. Install [Godot 4.8](https://godotengine.org/download) (standard, not .NET).
2. Clone this repo and check out `claude/godot-base` (the integration branch).
3. Open `project.godot` in Godot. The first import takes a minute (Terrain3D and the assets).
4. Press **F5**.

The project uses the Forward+ renderer and needs a GPU with Vulkan. Start in debug mode with `godot --path . -- --debug-mode`.

## Controls

| Where | Input | Action |
|---|---|---|
| Incident report | Click / REFINE / BACK | Move through the wall-screen stages, pick a crash site |
| Incident report | World seed + Enter, RESCAN | Choose or reroll the world |
| Trail | Click a route button | Choose the next trail |
| Trail | Esc or Space | Expedition menu: quiz, save, end run |
| Trail | Tab or I | Rover diagnostics (Left / Right switch screens) |
| Anywhere | Esc | Pause menu (control room, debug parts) |
| Anywhere | F6 | Debug launcher |
| Debug run | F7 / F8 / F9 / F10 | Switch camera / hold travel / relaunch / back to launcher |
| Anywhere | F3 | Debug overlay |

## Checks and tools

```
godot --headless --path . -s tests/run_checks.gd        # must print "All checks passed."
```

The checks validate all game data, prove the world seed is deterministic, and drive full runs to the depot. Other scripts:

| Script | What it does |
|---|---|
| `tests/qa_matrix.gd` | Headless sweep over 46 seeds and every landing site, with save/load |
| `tests/qa_playtest.gd` | Plays the game with real clicks and key presses |
| `tests/camera_check.gd` | Micro/Macro shots and texel-snapping checks (needs Vulkan) |
| `world/solar_system/tests/solar_system_check.gd` | Wall-screen and solar system checks |
| `tools/bake_scenes.gd` | Regenerates the saved main scenes from their build functions |
| `tools/readme_shots.gd` | Renders the screenshots on this page into `docs/media/` |

To refresh the screenshots: `xvfb-run -a godot --path . --rendering-driver vulkan --resolution 640x480 -s tools/readme_shots.gd` (set `SEED=<word>` to pick another world).

## Repository layout

The Godot project sits at the repo root. Folders are grouped by what they are, and each one has an owning team (see [docs/CONTEXT.md](docs/CONTEXT.md)).

```
core/            Autoloads: WorldSeed, GameState, EventBus, DataRegistry, SaveSystem, Debug, Settings (+ VisualTuning)
systems/         Game logic and resource types: travel, inventory, rover, crew, events, quiz, narrative, world
data/            Game-wide data (.tres): supplies, crew roles, rovers, landmark templates, narrative text
world/
  planets/       One folder per planet; terra/regions/ holds the two playable regions (polar_trail, fjord_peninsula)
  solar_system/  Wall-screen space view, pixel planets, globe, region maps, terrain generator
  render/        PixelWorldView (640x360 pixel render), CameraRig, PixelMaterials
  props/         PropFactory (places landmark props) and the palette prop script
ui/              Main menu (settings, pause, codex, debug launcher), incident report, trail HUD, rover diagnostics, hologram screen, theme
assets/          Fonts, shaders, models (crew, rover, depot, props), sprites, textures, concept art
source_art/      Blender sources (ignored by Godot)
addons/          Terrain3D 1.1.0
tests/           Automated checks and playtest drivers
tools/           Scene baking, screenshot capture, Blender pipeline, concept-art scripts
docs/            Design docs, team guides, system reports, README images (docs/media/)
```

## Documentation

Start at [docs/README.md](docs/README.md). The short version:

- [docs/WALKTHROUGH.md](docs/WALKTHROUGH.md): guided tour of every file and system, with diagrams, decisions and extension points.
- [docs/CONTEXT.md](docs/CONTEXT.md): the single source for the repo map, team ownership, conventions and recipes.
- [docs/architecture.md](docs/architecture.md): how the systems fit together.
- [docs/reports/](docs/reports/): what each team shipped for prototype-v2 and why.
- [docs/design/](docs/design/): Arctic style guide, terrain look, landmark design docs.
- [docs/backlog.md](docs/backlog.md): what's planned next.

This project is built with a set of Claude "departments" (Integration, Planets & Terrain, Camera, Modelling, Art & Design, Narrative, Rover & Inventory, QA). Each has a guide and an inbox under [docs/departments/](docs/departments/).

## What's next

Tracked as [GitHub issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues) by team. Next up: supply use while driving with a fail state, a Load/Continue button, the bidding stage, season effects, crew specialty journals, rover wear in travel, and more landable planets. Every planet in the system is meant to be visitable eventually.

## Credits

Design and programming by Luke Grundy. Built on Godot (MIT), Terrain3D (MIT), Deep-Fold's Pixel Planets (MIT), Quaternius' Universal Base Characters (CC0), and Silkscreen / Press Start 2P fonts (OFL). Full list, including the original assignment and the rover sprite licence, in [CREDITS.md](CREDITS.md).
