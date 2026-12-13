# Departments

Each department is a Claude thread that owns a set of folders. The team table (who owns what),
the inbox rule and the fresh-thread reading order are in [docs/CONTEXT.md](../CONTEXT.md).
Each guide here adds only what is specific to its team: current state, APIs others rely on, next work.

World & Level was folded into Integration & Systems (trail world) and Planets & Terrain (terrain).
A new region is a folder with `region.tres`, its data and scene, listed in the planet's
`planet.tres` `regions`; ask in `systems/inbox/`.

## Typical flow

1. Luke brings an idea or playtest feedback; the coordinator routes it to a team.
2. Art & Design writes a design doc from [the template](art_design/design_doc_template.md) in `docs/design/<area>/` when it needs a look.
3. Modelling builds assets, Narrative writes text, Systems / Rover add mechanics, Planets and Camera do their parts.
4. Each team opens a PR into `claude/godot-base`; Integration reviews, merges, builds; QA smoke-tests; Luke playtests.
