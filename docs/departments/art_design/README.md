# Art & Design

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `assets/concepts/`, `ui/theme/polar_theme.tres`, the palette and the style guide.

**Job:** turn Luke's ideas and reference into design docs other departments can build from.

- Start every new location, asset or character with [design_doc_template.md](design_doc_template.md). Save it as `docs/design/<area>/<thing>.md`, with reference and concept images in `assets/concepts/<area>/`.
- Keep the look consistent with the theme: ice-age future Arctic, storm blue `#1D2B53` and warm light `#EBE1D2`, pixel art at 640x480.
- When a doc is ready, drop handoff notes in the Modelling, World & Level and Narrative & Science inboxes.

**Control room:** the opening scene's room is a placeholder drawn in `ui/incident_report/control_room_backdrop.gd`, after Luke's reference (retro control room, big gridded wall screen; the blinking light banks were removed Dec 13 and become separate cockpit panels later). A painted 640x480 background should keep the wall screen at (12, 12, 400x300) and the report at (424, 12, 204x456).

**Current state (prototype-v2):** style guide v1 (`docs/design/style_guide.md`), terrain look
(`docs/design/terrain_look.md`: snow 55 / sea ice 15 / tundra 20 / rock 10), five location docs in
`docs/design/polar_trail/`, crate colours in `ArtPalette.CRATES`, prop restyle in
`world/props/art_props.gd` / `art_palette.gd`. Locked until Luke's next playtest: 640x360 render,
30 degree camera, 76 px crew.

**Next:** design docs for the remaining points of interest (walrus, caribou, muskox, seal colony,
fossil bed, ravine, valley) and the rover cabin interior look ("Aliens" bridge), then hand off to
Modelling's inbox. Send prop-placement or palette code changes to the owner's inbox, not edits.
