# Character pipeline (Modelling)

Crew are live 3D models in the isometric pixel world (640x360, 1 m = 48 px, crew ~1.8 m = ~76 px).
Blender 5.2 scripts; they also run with `pip install bpy==5.2.5` (`python script.py ...`).

## Crew models
`build_crew.py --role scientist|historian|engineer --quat "<Universal Base Characters[Standard]>" --mixamo source_art/animation/mixamo_base.glb --out source_art/crew/<role>.blend --glb assets/models/crew/<role>.glb`

- Body + hair: Quaternius Universal Base Characters, Standard pack (CC0). Not committed (130 MB zip); download it free from quaternius.itch.io/universal-base-characters and unzip anywhere. Standard only has the Superhero Male/Female bodies.
- Outfits are shells of the body pushed out along the normal, so they keep its skin weights. Role props are boxes weighted to one bone.
- Cut to about 2,000 triangles, skin texture 256 px, nearest filter (Mega Man Legends-style detail).
- Animations: every clip in `source_art/animation/mixamo_base.glb` (Mixamo, private repo only) is retargeted onto the Quaternius skeleton and baked: `idle`, `walk`, `run`, `kick`, `get_up`, `knock_down`.
- Material names are palette keys (`skin`, `hair`, `coat`, `parka`, `suit`, `boot`, `glove`...) from `palettes.json`.
- `engineer` is saved as `ship_engineer` in the repo to match the crew role id.

## 2D sprites (map work, icons, 64x64 course renders)
`render_pixel.py --blend <file.blend> --role <role> --outdir <dir> [--preset game|course] [--actions walk:8,idle:4] [--dirs S,E,N,W]`
Renders per-frame PNGs and sheets (rows = 8 directions) with 3 light bands, palette snap and a 1 px outline.
`--mode albedo` keeps a model's own textures (used for the crew); `--mode palette` uses palettes.json ramps (stub models).

## Other scripts
- `build_stub.py`: the v1 procedural stub crew (no third-party assets).
- `import_base.py`: import any rigged glTF/FBX, add a PS1 tri budget decimate, rescale.
- `mixamo_lowpoly.py`: cut a Mixamo character down for testing.
- `glb_info.py`, `preview.py`: inspect a glb; upscale a sprite for viewing.

## Rover
`build_rover.py --out source_art/rover/rover.blend --glb assets/models/props/rover_mesh.glb`
Haul-truck scale 8x8 (~14 x 8 x 7.5 m, 3.6 m tyres, ~3.4k tris) with a walk-in cabin (floor y=3.0, 2.6 m headroom).
`assets/models/props/rover.tscn` (root script `rover_model.gd`) applies PixelMaterials and adds cabin OmniLights.
Named nodes: Exterior_CabShell, Cam_Interior, Cam_Interior_Target, Seat_Pilot, Seat_Copilot, Station_Nav,
Station_Engineer, Door_Exit, Screen_Wall, Screen_Diag, Light_<COLOUR>_<n>.

## Fuel depot megastructure
`build_depot.py --out source_art/depot/depot.blend --glb assets/models/props/depot_mesh.glb`
Original arctic refinery arcology, landing-zone centrepiece: 3-tier octagonal podium (r 120 m), 250 m spire
(top ~394 m with crown and flare stack), 4 satellite towers with sky bridges, 6 spherical fuel tanks,
4 landing pads at r=150 m. ~4.7k tris, footprint radius ~170 m including pads.
`assets/models/props/depot.tscn` (root script `palette_prop.gd`, generic: PixelMaterials toon + OmniLights at
`Light_<COLOUR>_<n>` markers; tunables lamp_energy, lamp_range).
Markers: Rover_Stop (in front of the gate, +Z), LandingPad_0..3, Light_*.
