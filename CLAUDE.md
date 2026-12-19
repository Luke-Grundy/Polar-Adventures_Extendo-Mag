# Notes for Claude sessions working in this repo

Read `docs/CONTEXT.md` (map, owners, conventions, gotchas, test and screenshot recipes) and your
team guide `docs/departments/<team>/README.md`, then check that team's `inbox/`. Stop reading
there: open `docs/architecture.md`, `docs/workflow.md` or `docs/reports/<team>.md` only when the
task needs them, and `grep` code rather than docs. Context is for code: follow "Token budget"
in CONTEXT.md (ranged reads, piped logs, few screenshots).

Non-negotiable:
- Branch from the current `claude/godot-base`, PR into it, and run
  `godot --headless --path . -s tests/run_checks.gd` (must print `All checks passed.`) before pushing.
- Stay in your team's folders; ask other teams through their `inbox/`.
- No bare `randi()/randf()/shuffle()` for content: use the world seed (`WorldSeed.rng("stream")`).
- Luke edits in Godot: saved `.tscn` node trees, clear names, grouped `@export` tunables, comments.
- When you change a path, convention or recipe, fix its one line in `docs/CONTEXT.md`.
