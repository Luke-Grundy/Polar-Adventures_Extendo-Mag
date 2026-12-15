# Polar Adventures: Extendo-Mag

A Godot 4.8 base for all of Luke's games, starting with Polar Adventures: a control-room incident
report on a pixel-art wall screen, then a seeded 3D isometric pixel-art trail across the Arctic.

This wiki is the quick tour. The full detail lives in the repo, and the wiki points to it:

- [docs/WALKTHROUGH.md](https://github.com/luke-grundy/polar-adventures_extendo-mag/blob/claude/godot-base/docs/WALKTHROUGH.md): full game walkthrough, every file and system with diagrams, decisions and extension points
- [docs/CONTEXT.md](https://github.com/luke-grundy/polar-adventures_extendo-mag/blob/claude/godot-base/docs/CONTEXT.md): repo map, team ownership, conventions, recipes
- [docs/architecture.md](https://github.com/luke-grundy/polar-adventures_extendo-mag/blob/claude/godot-base/docs/architecture.md): how the systems fit together
- [docs/workflow.md](https://github.com/luke-grundy/polar-adventures_extendo-mag/blob/claude/godot-base/docs/workflow.md): builds, releases, getting work into Luke's folder

## Teams

Work is split into teams. Each team is a Claude thread with its own folders, guide and issue label.

| Team | Work | Guide |
|---|---|---|
| [Integration & Systems](Team-Integration-and-Systems) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20integration%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/systems) |
| [Planets & Terrain](Team-Planets-and-Terrain) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20planets-terrain%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/planets_terrain) |
| [Camera & Rendering](Team-Camera-and-Rendering) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20camera-rendering%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/camera_rendering) |
| [Modelling](Team-Modelling) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20modelling%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/modelling) |
| [Art & Design](Team-Art-and-Design) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20art-design%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/art_design) |
| [Narrative & Science](Team-Narrative-and-Science) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20narrative-science%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/narrative_science) |
| [Rover & Inventory](Team-Rover-and-Inventory) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20rover-inventory%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/rover_inventory) |
| [Performance](Team-Performance) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20performance%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/performance) |
| [QA & Playtest](Team-QA-and-Playtest) | [open issues](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22team%3A%20qa-playtest%22) | [guide](https://github.com/luke-grundy/polar-adventures_extendo-mag/tree/claude/godot-base/docs/departments/qa_playtest) |

## Tracking work

All open work is a GitHub issue with one or more `team: ...` labels. See [Working with issues](Working-with-issues).

- [Everything open](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues)
- [Waiting on Luke](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22needs-luke%22)
- [Playtest feedback](https://github.com/luke-grundy/polar-adventures_extendo-mag/issues?q=is%3Aissue%20is%3Aopen%20label%3A%22playtest-feedback%22)
