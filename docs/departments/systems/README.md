# Integration & Systems

**Owns:** `core/`, `systems/` (except `systems/rover/`), resource schemas, `tests/run_checks.gd`,
`tools/bake_scenes.gd`, `project.godot`, `export_presets.cfg`, the trail world scene and script,
the incident report scene and script, `ui/hud/`, and the repo docs.

**Job:** mechanics and data types (content in data, logic in code), plus integration: merge every
department's PRs and bundles into `claude/godot-base`, keep one playable flow working, export
builds, cut prototype releases and update Luke's local folder. Recipes are in
[docs/workflow.md](../../workflow.md).

- New mechanic = new resource type or component in `systems/`, a signal on `EventBus` if other scenes need to know, and a check in `tests/run_checks.gd`.
- Don't hard-code content (names, numbers, text) in scripts.

**Backlog:**
1. Supply use while driving (fuel per km, food per day) with a fail state.
2. Season effects: polar night / midnight sun lighting and event odds.
3. Crew specialties: Scientist documents wildlife, Historian documents fossils, Engineer repairs; feeds a journal.
4. Bidding stage (replaces the store): bid on supply lots with `CrewRole.starting_funds`, priced from `SupplyType.price`, loaded through `RoverCargo.stow_lot` (see architecture.md, "Hooks for the bidding stage").
5. Planet view: list a planet's regions and enter one (needs the solar system generator merged).
6. Rover wear in travel (with Rover & Inventory): use `RoverCondition` (wheels, hull, battery) in travel, e.g. worn wheels slow the rover, Engineer repairs.
