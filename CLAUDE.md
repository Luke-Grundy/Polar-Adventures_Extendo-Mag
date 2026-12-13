# Notes for Claude sessions working in this repo

This repo is shared by several "department" threads (Integration & Systems, Planets & Terrain, Camera & Rendering, Modelling, Art & Design, Narrative & Science, Rover & Inventory, QA). Read `docs/architecture.md`, `docs/workflow.md` and your department's README in `docs/departments/` before changing anything.

## Rules

1. Stay inside your department's folders (see the table in README.md). If you need a change elsewhere, write it up as a handoff note in `docs/departments/<owner>/inbox/` instead of editing their files.
2. Game data lives in `.tres` resources, not in code. New supplies, roles, events, landmarks and questions are new resources, not new `if` branches.
3. Scenes talk through the `EventBus` autoload, not direct node paths into other departments' scenes.
4. Pixel art rules: 640x480 viewport, nearest filtering, 64x64 character/vehicle sprites, transparent backgrounds in Godot (the course used black = transparent; convert on import).
5. Planet coordinates follow the solar system generator: lon in [-PI, PI), east = +x; lat in [-PI/2, PI/2], north = up.
6. Randomness only from the world seed: `WorldSeed.rng("stream")` / `Seeds.derive(world_seed, "stream")`, never bare `randi()`/`randf()`/`shuffle()` for game content. List new stream names in `core/seeds.gd`.
7. Code must be legible in the Godot editor (Luke works there): saved .tscn node trees, clear node names, grouped `@export` tunables, comments.
8. Work on a branch per change, cut from the current `claude/godot-base`, and open a PR into it. Run `godot --headless --path . -s tests/run_checks.gd` before pushing; it must print `All checks passed.`

## Gotchas

Keep `[editor] export/convert_text_resources_to_binary=false` in project.godot: binary export empties PackedStringArrays (the quiz answers).

In the cloud, Vulkan on llvmpipe can segfault in the 3D trail when Terrain3D is seen through a moving perspective camera (Macro, Cabin). Not a game bug; use Micro or opengl3 for captures. Tags can't be pushed from cloud sessions (proxy 403); see docs/workflow.md.


Scripts run with `-s` compile before autoloads are registered, so in tests don't use static types for classes whose scripts mention an autoload (TrailHud, RoverTravel). Use untyped variables there.

`pixel_planet.gdshader` needs `effect_map` and `marker_map` set, or the planet renders washed-out white. Use `PlanetSprite`, which handles it.

Screenshots without the Godot MCP: write a throwaway `-s` script that saves `root.get_texture().get_image()` and run it with `xvfb-run godot --rendering-driver vulkan --resolution 640x480 -s <script>`. The project uses Forward+ (the outline shader needs the normal-roughness buffer); in a cloud container install `mesa-vulkan-drivers` first so Vulkan runs on llvmpipe.

3D materials come from `PixelMaterials` (world/render/pixel_materials.gd), which wraps the shared shaders in `assets/shaders/`. Don't add StandardMaterial3D or new toon/outline shaders for world content.

## Scenes

Main scenes are saved node trees you can edit in Godot: `ui/incident_report/incident_report.tscn` (control room, wall screen with `map_screen.tscn`, console, report form; key nodes are `%UniqueNames`), `world/planets/terra/regions/polar_trail/trail_world_3d.tscn` (View = `world/render/pixel_world_view.tscn` with editable children: camera, sun, environment, outline, plus Terrain, Landmarks, Rover, Crew, Routes), and `ui/hud/trail_hud.tscn`. Scripts look up these nodes by name and only build them when a script is used without its scene. Game-data content (terrain, landmark props, planets on the wall screen) is still created at runtime under the saved holder nodes. `tools/bake_scenes.gd` regenerates the scenes from each script's `build_default_nodes()`; it overwrites hand edits, so after editing a scene in Godot, change the build function too or stop baking that scene.
