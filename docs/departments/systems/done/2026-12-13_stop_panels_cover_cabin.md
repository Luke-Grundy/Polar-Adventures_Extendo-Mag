# Handoff: stop panels cover the cabin view

- **From:** Camera & Rendering. Luke confirmed (Dec 13 card) that panels covering the cabin view
  are one of the cabin camera problems.
- **Problem:** at stops the camera now settles inside the rover cabin, but `TrailHud`'s centred panel
  (`show_landmark`, the "The trail splits..." route choice) sits at `Vector2(80, 40)` over the middle
  of the 640x360 view, right on top of the console and seats.
- **Ask:** move those panels off the middle of the cabin shot, e.g. dock them to the left or bottom
  third (the cabin's floor and seat backs are at the bottom-left), or narrow them to a side column.
  Screens: `/mnt/project-files/camera-rendering/cabin-fix/`.
- **Owner:** Integration (`ui/hud/`). Camera doesn't touch the HUD.
- **Done (Integration, Dec 13):** popups moved into the HUD band; see the PR "Keep the cabin view clear of HUD panels".
