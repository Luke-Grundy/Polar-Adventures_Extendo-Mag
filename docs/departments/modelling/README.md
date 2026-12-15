# Modelling

**Job:** build assets from inbox notes / design docs, to `docs/pipeline/asset_spec.md` (run its
handoff checklist when done). Blender 5.2 LTS, 1 unit = 1 m, commit the `.blend` with every
export; bpy build scripts in `tools/character-pipeline/`.

**Current assets:** crew (`assets/models/crew/`, `CrewModel`); haul-truck rover
`assets/models/props/rover.tscn` (about 14 x 8 x 7.5 m, faces +Z, origin ground centre; markers
`Cam_Interior`, `Cam_Interior_Target`, `Door_Exit`, `Seat_*`, `Screen_*`); depot `depot.tscn`
(about 394 m tall, `Rover_Stop` on +Z, `LandingPad_0..3`); landmark props `<icon>.tscn`, picked up
by `PropFactory` with no code change; the five Arctic locations (`build_locations.py`: station,
dome_habitat, depot_outbuilding, frozen_lake, landing_site) with map icons in `assets/sprites/icons/`.

**Rules:** props use `palette_prop.gd` / `PixelMaterials`; keep marker names stable (others read
them); tell Integration when a footprint changes (stop set-back and scatter clearing use it). Luke
follows a Blender learning plan: when he finishes a level asset, build variations of it.

Report: `docs/reports/modelling.md`.
