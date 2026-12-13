# Polar-Adventures_Extendo-Mag
Repo where I completely over spec a first year coding class assignment I took to function as a minigame inside of my other game.

## What's here

A Godot 4.8 project that rebuilds COMP 1405 Assignment 6 (Polar Adventures) as the base environment for my games. The text-adventure functionality is stripped, and the systems worth keeping (trail map, supplies, crew roles, travel events, landmark text, field quiz) are now data-driven Godot resources. Polar Adventures is the first **region** on the first **planet**, so the pixel solar system generator can sit on top later.

## Run it

1. Open `project.godot` in Godot 4.8 (Forward+). Or run the latest Windows build (see [docs/workflow.md](docs/workflow.md), Prototype releases).
2. Press F5. You're in the control room filling out an incident report for the stranded ship.
3. The wall screen narrows down where to land: click the planet with the beacon (or REFINE), then REFINE through its orbit, the planet and the north pole, and pick a landing site around the fuel depot. Fill in the report on the right and press SUBMIT REPORT. The **World seed** field picks the world: type a number or a word and press Enter, or RESCAN for a new one. The same seed always builds the same world.
4. On the trail: Esc or Space opens the expedition menu (quiz, save, end), Tab or I opens the rover diagnostics, and F3 toggles debug.

Debug mode from the command line: `godot --path . -- --debug-mode`

## Checks

```
godot --headless --path . -s tests/run_checks.gd
```

Prints `All checks passed.` and exits 0. It validates the data, checks the world seed is deterministic, and drives full runs to the depot. More recipes (QA matrix, camera check, screenshots, exports, releases) are in [docs/workflow.md](docs/workflow.md).

## Layout

| Folder | What lives there | Owner |
|---|---|---|
| `core/` | Autoloads: WorldSeed, EventBus, DataRegistry, GameState, SaveSystem, Debug; `Seeds` helper | Integration & Systems |
| `systems/` | Logic and resource classes (travel, inventory, crew, events, quiz, world) | Systems |
| `data/` | Game-wide data: supplies, crew roles | Systems / Narrative |
| `world/planets/<planet>/regions/<region>/` | A region's scene, trail map, events, quiz | World & Level |
| `world/solar_system/` | Wall-screen solar system, pixel planets, 3D terrain (`PlanetTerrain3D`) | Planets & Terrain |
| `world/render/` | Pixel world view, materials, `CameraRig` | Integration / Camera & Rendering |
| `systems/rover/`, `ui/rover_diagnostics/` | Rover cargo, wear, diagnostics screen | Rover & Inventory |
| `assets/` | Concepts, models (.glb), sprites, audio | Art & Design / Modelling |
| `source_art/` | .blend files and other sources (Godot ignores this folder) | Modelling |
| `ui/` | Incident report (opening scene), wall-screen overlay, HUD, theme | Art & Design (look) / Systems (logic) |
| `docs/` | Architecture, asset pipeline spec, department guides | Everyone |
| `tools/` | `port_assignment.gd` regenerates the data from the original assignment | Systems |

Start with [docs/architecture.md](docs/architecture.md), then the guide for your department in [docs/departments/](docs/departments/).
