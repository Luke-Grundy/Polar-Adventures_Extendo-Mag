# QA & Playtest: system report (prototype-v2)

Thread: "Playtest and package the game build". QA owns the automated playtest harness, the
playtest matrix, export verification and bug triage. Prototype-v2 = commit `7d64300`.

## 1. Playtest driver (`tests/qa_playtest.gd`)

**What it does.** Plays the whole game the way a player does, with real mouse clicks and key
presses pushed into the viewport. It runs from the incident report, through the wall screen and
REFINE stages, picks a crash site, submits, then drives the 3D trail. On the trail it takes forks,
opens the expedition menu, answers the quiz and reads every landmark until the depot finish
screen. It saves every other frame and named screenshots to `/tmp/pt/` for videos and contact
sheets.

**How.**
- `click(pos)`, `key(k)` and `click_button(prefix)` push `InputEventMouseButton` and
  `InputEventKey` into `root`, so buttons, focus and `_unhandled_input` behave as they do for a
  player.
- Wall screen: presses REFINE until `map.stage == Stage.SITE`, so it works for any number of
  stages (System > Orbit > Planet > Region > Site).
- Waits for the PLOTTING ROUTE curtain to lift before it gives the trail any input.
- Watchdog: a run that hasn't finished after 12,000 frames quits with code 2 instead of hanging.

**Run.**
`xvfb-run -a godot --rendering-driver vulkan --resolution 640x480 --fixed-fps 30 -s tests/qa_playtest.gd`
On cloud llvmpipe, add `--rendering-method gl_compatibility --rendering-driver opengl3` (see Limits).

## 2. Playtest matrix (`tests/qa_matrix.gd`)

**What it does.** A headless sweep of the game logic in about 2 to 3 minutes. Prototype-v2 result:
2,398 checks, 0 failures.
- **Maps:** 46 generated maps (40 spread seeds plus edge cases 0, 1, 42, 1405, INT32_MAX and -5).
  Every map validates. Every route from each of the 173 landing sites reaches the depot, with no
  dead ends or cycles.
- **Full trail runs:** 61 real scene runs. They rotate the 3 roles, 4 seasons and first, last or
  random route choice. All of them reach the depot, follow real trails and never let supplies go
  negative.
- **Quiz:** pays out once per stop and can't be farmed by retaking it.
- **Save/load:** save, overwrite the state, then load. The state matches exactly, and the map
  rebuilds from the seed.
- **Ending a run:** End the expedition works. File a new report returns to the incident report
  with no orphan nodes and no leaked EventBus connections.
- **Incident report buttons:** REFINE, BACK and RESCAN work, and SUBMIT stays disabled until a
  site is picked.
- **Determinism:** the same seed gives the same map signature, and different seeds give
  different maps.

**Run.** `godot --headless --path . -s tests/qa_matrix.gd` (`-- quick` for a shorter pass).

## 3. Export verification

**What it does.** Proves that the exported game, not just the editor, works.
- `--export-pack` or `--export-release "Windows Desktop"`, then
  `godot --main-pack PolarAdventures.exe -s <driver>` runs the exe's embedded pack on Linux. Put
  `libterrain.linux.debug.x86_64.so` under `addons/terrain_3d/bin/` next to the pack.
- Checks that quiz choices, PackedStringArray data and the generated maps survive the export.
- `export_presets.cfg` keeps `tests/`, nested `*/tests/`, `tools/`, `docs/`, `source_art/`,
  concept art and Terrain3D's importer tools out of the pack.

**Prototype-v2 smoke test** (`PolarAdventures_prototype-v2_win64_7d64300.zip`: exe 107 MB with
the pack embedded, plus the Terrain3D 1.1.0 dll):
- quiz choices present
- matrix 2,398 checks, 0 failures from the exe's pack
- full playtest finishes at the depot

## 4. Performance probe (`/mnt/project-files/qa-playtest/perf.gd`)

Measures load time and frame times (average, median, p95, max), memory, draw calls and
primitives. Run it with the same settings before and after a change: llvmpipe numbers are only
meaningful relative to each other. It caught the 38afce0 regression: load went from 2.6 s to
6.0 s and frame time rose 33%.

## 5. Bug log (Dec 13)

| Build | Found | Status |
|---|---|---|
| 21ea5c3 | Export emptied every PackedStringArray (quiz had no answers, maps changed) | Fixed: binary conversion off |
| 21ea5c3 | Panels hid the crew; rover overlapped the depot; no Terrain3D fallback; .import churn | Fixed by 6eba11d |
| 6eba11d | Pausing during arrival let the landmark panel replace the quiz; blank HUD line at start | Fixed by a9b2c27 |
| 38afce0 | Blocky terrain, 4 s freeze, rover tilt, crew overlapping wheels, slower load and frames | Fixed by 96c40cf and Terrain PR 7 |
| Luke's PC | 14 editor errors: Terrain3D 1.0.2 binding errors on Godot 4.8 | Fixed: Terrain3D 1.1.0 plus API edits |
| PR 7 | Terrain3D 1.1 enum renumbering (filtering became linear), collision mode ignored | Fixed in PR 12 |
| 24a0a7c | Quiz farming, save RNG precision, input during loading, HUD focus errors, signal lambda | Fixed in PR 12 |
| Luke's PC | Editor save wiped quiz `choices` | Mitigated in PR 12: quiz scripts are no longer @tool. Confirm on PC |

PR 12 also cleaned up GDScript warnings and tightened the export filter.

## 6. Limits and open items

- **Cloud renderer crash.** Under Vulkan llvmpipe, the Macro and cabin travel cameras and the
  Terrain3D 1.1 editor preview crash inside Mesa's JIT. It doesn't happen under GL compatibility,
  and it hasn't been seen on a real GPU yet, so it needs a check on Luke's PC. Visual checks of
  the trail in the cloud are limited until then.
- **Design gaps (Luke's call):**
  - no Load or Continue button for saves
  - driving doesn't use up supplies, and there's no fail state when supplies run out
- **Harmless log line.** Every export logs a SCRIPT ERROR from Terrain3D's own
  `export_plugin.gd` (`get_version` on Nil). The fix belongs upstream.
