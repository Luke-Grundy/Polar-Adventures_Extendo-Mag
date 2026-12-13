# Asset pipeline spec

## Sprites

- Characters and vehicles: 64x64 px, one PNG per frame for the course version, sprite sheets for Godot.
- Transparent background in Godot. If a render uses black as transparent (course rule), the darkest real colour must stay above RGB(8,8,8) and the black is converted to alpha before import.
- Map icons: 16x16 or 32x32.
- Filter: nearest (set project-wide). No mipmaps.
- Palette anchors: storm `#1D2B53` background, light `#EBE1D2` text and lines.

## 3D

- Blender 5.2 LTS, 1 unit = 1 m, +Y forward on export to glTF.
- Sources (`.blend`) go in `source_art/<area>/`. Exports (`.glb`) go in `assets/models/<area>/`.
- Sprite renders: orthographic camera, Filter size 0, Standard view transform.

## Naming

`<area>_<thing>_<variant>.<ext>`, lower case, underscores. Example: `polar_supply_crate_fuel.glb`, `polar_rover_drive_e_01.png`.

## Handoff checklist (Modelling -> Integration & Systems)

- [ ] Matches the design doc's silhouette and palette
- [ ] Correct size / scale
- [ ] Named to spec and in the right folder
- [ ] Source file committed in `source_art/`
- [ ] Credit added to CREDITS.md if anything third-party was used
