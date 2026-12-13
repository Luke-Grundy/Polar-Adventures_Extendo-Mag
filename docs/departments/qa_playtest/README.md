# QA & Playtest

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `tests/qa_playtest.gd`, `tests/qa_matrix.gd`, build smoke tests.

**Job:** find bugs before Luke does, and confirm every build runs.

- `godot --headless --path . -s tests/qa_matrix.gd` sweeps seeds, sites, routes, roles, seasons,
  save/load and determinism (`[MATRIX]` lines, exit 0 when clean).
- `tests/qa_playtest.gd` drives the real game from the incident report to the depot.
- Small fixes: one branch from the current `claude/godot-base`, one PR. Design-level issues go to
  their owner's inbox.
- After each Integration build: unzip the Windows build from
  `/mnt/project-files/polar-godot-base/builds/`, check the pack (quiz answers present, scenes
  load), report results to Integration.
- Known cloud limit: Vulkan on llvmpipe can segfault in the 3D trail (Terrain3D clipmap); use
  `--rendering-driver opengl3` or the Micro camera for cloud captures.
