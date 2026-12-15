# Camera & Rendering report

Department thread: "Build Macro and Micro cameras". State as of prototype-v2 (tag at 7d64300),
plus one later fix (fly-in framing, see "Changes since prototype-v2").

The outdoor game is shown through **one Camera3D** inside `PixelWorldView`. A **CameraRig** node
moves that camera between three shots and blends smoothly between them. The view renders
everything as low-res pixel art and keeps it steady with texel snapping.

```
Micro (close iso, ortho)  <-- C key -->  Macro (wide travel shot, perspective)
            \                                   /
             `---- arrive at a stop ---> Cabin (inside the rover) ---- leave ----> Macro
```

| When | Camera | Who switches |
|---|---|---|
| Driving a leg | Macro, looking toward where the rover is heading | `TrailWorld3D.travel_camera` |
| At a fork (route choice) | Macro, looking out over the choices | `TrailWorld3D.macro_at_route_choice` |
| Arriving at a stop | Fly into the Cabin view | `TrailWorld3D.stop_camera` |
| Any time | C toggles Micro and Macro | `camera_view` input action |

---

## 1. Texel snapping (PixelWorldView)

**What it does.** The world renders at 640x360 into a SubViewport and is scaled up without
filtering. With the orthographic camera, pixel art "swims" and shimmers as the camera follows the
rover. That is fixed in two steps, after David Holland's 3D pixel art article:

1. The camera only moves in whole texels, measured in camera space. Every edge stays on the same
   pixel grid frame to frame.
2. The finished picture is slid by the leftover fraction of a texel, so motion still looks smooth.
   The SubViewport renders one spare texel on every side (642x362), and the control clips it off.

Step 2 needs the window to draw more than one screen pixel per texel. That is why the project's
stretch mode is now **canvas_items** (integer scale), which was Luke's choice on Dec 13. HUD text
renders at window resolution as a side effect, so it looks crisp.

**Where it lives.**
- `world/render/pixel_world_view.gd` and `.tscn`: `show_ortho()` handles snapping and the slide,
  `show_perspective()` handles Macro and Cabin, and `_fit_outline()` keeps the outline quad
  covering the view.
- `world/render/texel_shift.gdshader`: the slide (a canvas_item vertex offset).

**Inspector (PixelWorldView, the "View" node in the trail scene).**

| Setting | Default | What it does |
|---|---|---|
| zoom | 1 | Whole-number zoom. 1 = 48 px per metre. The rig sets it from `micro_zoom`. |
| camera_distance | 2000 m | How far back the ortho camera sits. It must clear the tallest peaks. |
| smooth_subtexel_shift | on | Turn off to see the raw snapped picture (step 1 only). |
| clip_in_front | on | Moves the near plane up to just in front of the rover, so a ridge between the camera and the rover is cut away instead of hiding it. |
| clip_margin_m | 12 m | Extra depth kept in front of the rover, beyond the ground at the bottom edge of the view. |

## 2. Micro camera (close iso)

**What it does.** A close orthographic isometric view of the rover. It uses the locked style
settings: 30° pitch, 45° yaw, 48 px/m at zoom 1. It is texel-snapped. Since Luke's playtest it is
used only on the C key; stops use Cabin.

**Inspector (CameraRig, group "Micro").** `micro_zoom` (1 to 8, whole steps keep texels square),
`micro_pitch` (30), `micro_yaw` (45), `micro_offset` (shifts the framing).

## 3. Macro camera (wide travel shot)

**What it does.** The travel camera. The camera sits on a circle around the rover (radially
locked) on the far side from the objective, and looks out over the landscape toward it with a
50° lens. The rover sits low in the frame (72% of the way down) with land and sky above. While
driving, the objective is the end of the current leg. At a fork, it is the middle of the route
choices.

- Its heading eases round at bends (`macro_turn_seconds`) and its height eases over bumpy ground
  (`macro_height_seconds`).
- It lifts until the sightline from the camera to the rover clears every hill in between, so the
  rover never vanishes behind a rise.
- The rig runs last each frame (`process_priority = 100`), so the camera always sees where the
  rover is this frame. At landscape scale the rover moves tens of metres a frame, and a one-frame
  lag once left it off screen.

**Inspector (CameraRig, group "Macro").**

| Setting | Default | What it does |
|---|---|---|
| macro_orbit_radius | 34 m | Distance from the rover along the ground. |
| macro_orbit_height | 13 m | Height above the rover. |
| macro_rover_screen_y | 0.72 | Where the rover sits: 0 = centre, 1 = bottom edge. |
| macro_fov | 50° | Lens. |
| macro_view_distance | 12 km | How far past the rover it draws. |
| macro_ground_clearance | 3 m | Minimum height of the camera above the ground under it. |
| macro_sightline_clearance | 1.5 m | How far the camera-to-rover line stays above hills. |
| macro_turn_seconds | 1.2 s | How fast it swings round at bends. |
| macro_height_seconds | 0.6 s | How fast it settles over bumps. |

## 4. Cabin camera (third-person inside the rover)

**What it does.** At every stop, the camera flies from the outdoor shot into the haul truck's cab.
The lens keeps the rover the same size while the camera closes in (dolly zoom), the cab roof
(`Exterior_CabShell`) hides at 35%, and the camera lines up over the open roof and drops straight
down between the ceiling ribs to the rover's `Cam_Interior` node: the back corner behind the
copilot seat, looking at `Cam_Interior_Target` on the front console (drag either in the rover scene
to move the shot), so the seats, nav table, CRTs, switch bank and windscreen are in
frame. Leaving the stop flies back out to Macro. If the rover has no cabin, the rig guesses a spot
from the rover's size.

Fixed Dec 13 (Luke: "huge problems"): the model's `Cam_Interior` marker sits inside a ceiling pipe,
so the shot ended on a grey wall; the straight-line fly-in cut through ribs and pipes, shrank the
rover away first, and sliced seats with the near plane. Modelling moved the marker (PR 25), so
`use_rover_markers` is on; off uses the rig's own `cabin_eye` / `cabin_look`. `tests/camera_check.gd` now checks the eye is in free
air, the console is in view and the drop touches no cabin part.

**Inspector (CameraRig, group "Cabin").** `cabin_fov` (76°), `use_rover_markers` (on), `cabin_eye` /
`cabin_look` (rover space, metres, used when it's off), `cabin_marker_name`, `cabin_target_name`, `cabin_hide_name`,
`cabin_hide_at` (0.35), `cabin_drop_height` (6 m), `cabin_fallback_spot`,
`cabin_transition_seconds` (2 s).

## 5. Transitions (CameraRig)

**What it does.** Everything is driven by two sliders that you can drag in the Inspector to preview:
`macro_amount` (0 = Micro, 1 = Macro) and `cabin_amount` (0 = outdoors, 1 = inside).
`set_mode()` tweens them.

- An orthographic camera can't be tweened into a perspective one. So Micro to Macro starts from a
  very long lens (2°) parked far away, which looks almost orthographic. As the lens opens up, the
  camera flies in, keeping the rover the same size (a dolly zoom), and turns toward the objective.
  Sizes and lens angles blend on a log scale so the move feels even.
- During that move, the near plane starts where Micro's clip-in-front had it, so ridges stay cut
  away, and eases back to normal.
- The cabin fly-in closes the gap fast and then settles, so the rover grows steadily on screen.

**Inspector (group "Transition").** `transition_seconds` (1.6 s), `long_lens_fov` (2°), plus the
two sliders above.

**Where it lives.** `world/render/camera_rig.gd`, as the CameraRig node at
`View/SubViewport/World/CameraRig` in `trail_world_3d.tscn` (exports `view` and `follow`). The
hooks in `trail_world_3d.gd` are `_next_leg` (Macro at forks), `_drive` (travel camera) and
`_on_arrived` (stop camera). The Camera group exports on TrailWorld3D are `travel_camera`,
`macro_at_route_choice` and `stop_camera`.

---

## How it's tested

`tests/camera_check.gd` loads the real trail scene and checks:

- The camera stays on the texel grid while the rover is nudged in tiny steps. The worst case is
  0.03 to 0.04 texel, which comes from float32 precision at kilometre coordinates.
- The rover stays within 1 px of the screen centre in Micro.
- Macro uses a perspective lens, sits on the orbit circle, and looks toward the objective.
- `set_mode(MICRO)` returns to the orthographic view.
- Driving a real leg uses Macro, and the rover is in frame on every frame.
- The Cabin camera sits inside the rover with the cabin lens, and stops use Cabin.

Run it headless with `godot --headless --path . -s tests/camera_check.gd` (logic only), or with
screenshots:
`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run godot --rendering-driver vulkan --resolution 640x480 -s tests/camera_check.gd`
(screenshots go to /tmp/camera_check/). `tests/run_checks.gd` also drives the scene end to end.

## Open items

1. **Cloud screenshots of Macro.** In the cloud's software renderer (llvmpipe), Terrain3D drawn
   through a perspective camera crashes the JIT. A bisect showed it isn't shadows, outlines,
   water, the scatter or the far plane, and it stops when Terrain3D is hidden. It should be fine
   on a real GPU, but Luke's next playtest is the first real look at Macro on the big terrain.
2. **Cabin framing.** The final cabin shot from `Cam_Interior` mostly shows one dark interior
   surface, with the outside visible through the right side. Modelling and Luke should check the
   marker position against the Aliens-bridge look once it's seen on a real GPU.
3. **Rover size at Micro zoom 1.** The 14 m haul truck overfills the 7.5 m-tall Micro view, so Micro
   works better at `micro_zoom` 2 or more now. Whether to change the locked 48 px/m is Luke's call
   after the playtest.
4. **Macro objective while driving** is the end of the current leg. If legs curve once trails follow
   terrain, it should look along the path a few hundred metres ahead instead.

## Changes since prototype-v2

- Cabin fly-in: the near plane can no longer reach the rover partway in (it used to clip the rover
  at about half way), and the camera closes in on an ease, so the rover grows steadily on screen.
