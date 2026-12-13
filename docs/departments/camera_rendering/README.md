# Camera & Rendering

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `world/render/camera_rig.gd` (`CameraRig`), `world/render/texel_shift.gdshader`,
`tests/camera_check.gd`. Shares `world/render/pixel_world_view.*` with Integration.

**Job:** the outdoor shots and keeping pixels stable.

- Modes: **Micro** (close isometric ortho, texel-snapped), **Macro** (travel camera: pulls back,
  radially locked to the rover, aims at the current leg's destination, lifts until the sightline
  clears hills), **Cabin** (third-person inside the rover at stops, from Modelling's
  `Cam_Interior` / `Cam_Interior_Target` markers).
- `TrailWorld3D` picks shots through its Camera exports (`travel_camera`, `stop_camera`).
- `CameraRig.process_priority = 100` so it runs after the rover moves.
- Settings locked until Luke's next playtest: 640x360 render, 30 degree pitch, 48 px/m.
- Check: `xvfb-run godot --rendering-driver vulkan --resolution 640x480 -s tests/camera_check.gd`
  prints `Camera checks passed.`
- Any camera randomness (shake, drift) uses `WorldSeed.rng("camera")`.
