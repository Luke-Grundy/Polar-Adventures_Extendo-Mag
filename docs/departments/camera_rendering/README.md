# Camera & Rendering

**Job:** the outdoor shots and keeping pixels stable.

- Modes: **Micro** (close isometric ortho, texel-snapped), **Macro** (pulls back, radially locked
  to the rover, aims at the current leg's destination, lifts until the sightline clears hills),
  **Cabin** (third-person inside the rover at stops: drops in through the open roof to the rover's
  `Cam_Interior`, aimed at `Cam_Interior_Target`; `use_rover_markers` off uses `cabin_eye` / `cabin_look`).
- `TrailWorld3D` picks shots through its `travel_camera` / `stop_camera` exports.
  `CameraRig.process_priority = 100` so it runs after the rover moves. Camera randomness: `"camera"` stream.
- Check: `xvfb-run godot --rendering-driver vulkan --resolution 640x480 -s tests/camera_check.gd`
  prints `Camera checks passed.`

Report: `docs/reports/camera-rendering.md`.
