# QA & Playtest

**Job:** find bugs before Luke does, and confirm every build runs.

- `godot --headless --path . -s tests/qa_matrix.gd` sweeps seeds, sites, routes, roles, seasons,
  save/load and determinism (`[MATRIX]` lines, exit 0 when clean).
- `tests/qa_playtest.gd` drives the real game from the incident report to the depot.
- Small fixes: one branch, one PR. Design-level issues go to the owner's inbox.
- After each build: unzip it from `/mnt/project-files/polar-godot-base/builds/`, check the pack
  (quiz answers present, scenes load), report to Integration.

Report: `docs/reports/qa.md`.
