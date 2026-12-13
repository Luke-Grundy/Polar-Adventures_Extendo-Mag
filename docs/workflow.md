# Workflow: branches, checks, builds, releases

Feature to-do list: [backlog.md](backlog.md).

## Branches

- `claude/godot-base` is the integration branch (PR 1 into `main`; `main` is only merged by Luke).
- Each department works on its own branch cut from the current `claude/godot-base` and opens a
  PR into it. Merge `claude/godot-base` into your branch before asking for a merge.
- Can't push? Make a git bundle of your branch (`git bundle create <name>.bundle
  claude/godot-base..HEAD` plus a named ref) in `/mnt/project-files/<your area>/repo-drop/` and
  message Integration with the commit range.
- Only Integration merges into `claude/godot-base`. Nothing is merged on the strength of a GitHub
  comment; the department's thread or Luke asks for it.

## Before you push

```
godot --headless --path . --import          # after adding a class_name, refreshes the class cache
godot --headless --path . -s tests/run_checks.gd   # must print "All checks passed."
```

Optional, by area: `tests/qa_matrix.gd` (QA, headless), `world/solar_system/tests/solar_system_check.gd` (Planets, headless: seed determinism, size and orbit order), `tests/camera_check.gd` (Camera, needs Vulkan).

Godot 4.8 stable. Running the editor re-saves `project.godot` with formatting churn: revert it
unless you meant to change settings.

## Scenes

Main scenes are saved node trees Luke edits in Godot (`incident_report.tscn`, `map_screen.tscn`,
`trail_world_3d.tscn`, `pixel_world_view.tscn`, `trail_hud.tscn`). Scripts look nodes up by name or
`%UniqueName` and only build them when used without their scene. `tools/bake_scenes.gd`
regenerates them from each script's `build_default_nodes()` and overwrites hand edits, so update
the build function together with the scene. After baking, revert scenes whose diff is only
`unique_id` churn.

## Randomness: the world seed

Never call `randi()`, `randf()` or `shuffle()` for game content. Ask the world seed for your own
stream: `WorldSeed.sub_seed("name")` / `WorldSeed.rng("name")` at runtime, or
`Seeds.derive(world_seed, "name")` / `Seeds.rng(...)` in data scripts, tools and tests. Add new
stream names to the list in `core/seeds.gd`. The same seed must always build the same world.

## Screenshots in the cloud

```
apt-get install -y mesa-vulkan-drivers
xvfb-run -a -s "-screen 0 1280x1024x24" godot --path . --rendering-driver vulkan \
  --resolution 640x480 -s <throwaway script that saves root.get_texture().get_image()>
```

The project is Forward+ (the outline shader needs the normal-roughness buffer). The 3D trail can
segfault on llvmpipe once Terrain3D's clipmap is seen through a moving perspective camera (Macro,
Cabin). The incident report and the Micro camera capture fine. It runs on real GPUs.

## Windows build (Integration)

Export templates for 4.8 go in `~/.local/share/godot/export_templates/4.8.stable/`.

```
godot --headless --path . --export-release "Windows Desktop" /tmp/export/PolarAdventures.exe
cd /tmp/export && zip -9 /mnt/project-files/polar-godot-base/builds/PolarAdventures_<label>_win64_<hash>.zip \
  PolarAdventures.exe libterrain.windows.release.x86_64.dll
```

`project.godot` must keep `[editor] export/convert_text_resources_to_binary=false`; binary
conversion empties PackedStringArrays (every quiz answer disappears). QA smoke-tests each zip.

## Prototype releases

A prototype is a stable, QA-passed commit on `claude/godot-base`:

1. Merge the QA fix PR, run `run_checks`, export the zip as `PolarAdventures_prototype-vN_win64_<hash>.zip`. Keep earlier zips.
2. Tag it `prototype-vN` (annotated) and save branch `release/prototype-vN` at the same commit.
   The cloud proxy refuses tag pushes, so the tag is pushed from Luke's PC through Remote Control.
3. Update Luke's local folder. Each department writes its system report in `docs/reports/`.

| Version | Commit | Build |
|---|---|---|
| prototype-v2 | 7d64300 | `PolarAdventures_prototype-v2_win64_7d64300.zip` |

## Luke's local folder

`F:\Projects\Polar-Adventures` is a clone on `claude/godot-base`. Integration updates it through
Remote Control: stash tracked changes with a named message, `git merge --ff-only
origin/claude/godot-base`, pop, keep the `godot_ai` and `terrain_3d` editor plugins enabled in
`project.godot`, re-import with `F:\Godot_Engine\Godot_v4.8-stable_win64_console.exe`, run the
checks. Never delete his stashes.
