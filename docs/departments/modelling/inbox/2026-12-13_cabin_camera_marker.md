# Handoff: move the rover's Cam_Interior marker (small)

- **From:** Camera & Rendering, fixing Luke's "huge problems with the rover cabin camera" (Dec 13).
- **Problem:** `Cam_Interior` (Godot rover space -2.4, 5.35, 2.1) sits inside the ASH ceiling pipe
  (`Pipe_*` at x -2.3, y 5.3, r 0.11), so the cabin shot ended on a grey wall.
- **Done on our side:** `CameraRig` now places the cabin camera from its own exports
  `cabin_eye = (1.9, 5.0, 2.6)` and `cabin_look = (-0.9, 3.8, 5.6)` (Godot rover space), with
  `use_rover_markers = false`. That spot is between ceiling ribs 0 and 1, clear of pipes and lamps,
  so the camera can drop straight down through the open roof.
- **Ask:** next time you rebuild `rover_mesh.glb`, move `Cam_Interior` / `Cam_Interior_Target` to
  those spots (in `build_rover.py`, Blender x is mirrored: `V(-1.9, CAB_CEIL - 0.6, 2.6)` and
  `V(0.9, CAB_FLOOR + 0.8, 5.6)`), and keep a 1 m tall column above it free of ribs, pipes and lamps.
  Then tell us and we flip `use_rover_markers` on. `tests/camera_check.gd` checks the spot is in
  free air.
