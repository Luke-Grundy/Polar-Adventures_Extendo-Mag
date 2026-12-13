# Integration & Systems

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `core/`, `systems/` (except `systems/rover/`), resource schemas, `tests/run_checks.gd`,
`tools/bake_scenes.gd`, `project.godot`, `export_presets.cfg`, the trail world scene and script,
the incident report scene and script, `ui/hud/`, and the repo docs.

**Job:** mechanics and data types (content in data, logic in code), plus integration: merge every
department's PRs and bundles into `claude/godot-base`, keep one playable flow working, export
builds, cut prototype releases and update Luke's local folder. Recipes are in
[docs/workflow.md](../../workflow.md).

- New mechanic = new resource type or component in `systems/`, a signal on `EventBus` if other scenes need to know, and a check in `tests/run_checks.gd`.
- Don't hard-code content (names, numbers, text) in scripts.

**Backlog:** see [docs/backlog.md](../../backlog.md) (route pathing is first). Report: `docs/reports/integration.md`.
