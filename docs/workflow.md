# Workflow: merges, builds, releases, Luke's folder

Branching, checks, seeds, scenes and screenshots are in [CONTEXT.md](CONTEXT.md). This file holds
the Integration recipes only. Open work: [backlog.md](backlog.md).

## Branches and merges

- `claude/godot-base` is the integration branch (PR 1 into `main`; only Luke merges `main`).
- Merge `claude/godot-base` into your branch before asking for a merge. Integration merges after
  review and `run_checks`; nothing merges on the strength of a GitHub comment alone.
- Can't push? `git bundle create <name>.bundle claude/godot-base..HEAD` (plus a named ref) into
  `/mnt/project-files/<area>/repo-drop/` and message Integration with the commit range.

## Windows build

Export templates for 4.8 go in `~/.local/share/godot/export_templates/4.8.stable/`.

```
godot --headless --path . --export-release "Windows Desktop" /tmp/export/PolarAdventures.exe
cd /tmp/export && zip -9 /mnt/project-files/polar-godot-base/builds/PolarAdventures_<label>_win64_<hash>.zip \
  PolarAdventures.exe libterrain.windows.release.x86_64.dll
```
QA smoke-tests each zip (quiz answers present, scenes load).

## Prototype releases

A prototype is a stable, QA-passed commit on `claude/godot-base`:

1. Merge the QA fix PR, run `run_checks`, export `PolarAdventures_prototype-vN_win64_<hash>.zip`. Keep earlier zips.
2. Tag `prototype-vN` (annotated) and save branch `release/prototype-vN` at the same commit.
   Tags are pushed from Luke's PC through Remote Control (the cloud proxy refuses them).
3. Update Luke's local folder. Each team updates its `docs/reports/<team>.md`.

| Version | Commit | Build |
|---|---|---|
| prototype-v2 | 7d64300 | `PolarAdventures_prototype-v2_win64_7d64300.zip` |

## Luke's local folder

`F:\Projects\Polar-Adventures` is a clone on `claude/godot-base`. Integration updates it through
Remote Control: `git fetch`, stash tracked changes with a named message, `git merge --ff-only
origin/claude/godot-base`, pop, keep the `godot_ai` and `terrain_3d` editor plugins enabled in
`project.godot`, re-import with `F:\Godot_Engine\Godot_v4.8-stable_win64_console.exe`, run the
checks. Never delete his stashes.
