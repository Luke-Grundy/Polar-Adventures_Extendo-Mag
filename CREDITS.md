# Credits

- Design and programming: Luke Grundy.
- Original game: COMP 1405/1005 Assignment 6, Carleton University. The course base module was provided by Dr. Robert Collier; none of its code is used here.
- Rover sprite (`assets/sprites/rover/rover.png`): made with the COMP 1405/1005 "Wagon" Sprite Utility from Game-icons.net icons [surfer-van](https://game-icons.net/1x1/delapouite/surfer-van.html) by Delapouite and [tank-tread](https://game-icons.net/1x1/skoll/tank-tread.html) by Skoll, licensed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
- Landmark descriptions and field quiz questions: generated with the help of ChatGPT (OpenAI), accessed December 6, 2026.
- Godot Engine: MIT licence, https://godotengine.org/license
- 3D pixel-art shaders and grass textures in `assets/shaders/` and `assets/textures/Grass Assets/`: collected and supplied by Luke Grundy. Known sources: `outline_material.gdshader` by Leo Peltola (MIT, inspired by the three.js pixel post-processing example, depth helper from godotshaders.com "depth-modulated pixel outline in screen space"); `Water2.gdshader` ported from Erik Roystan Ross's toon water (roystan.net, github.com/IronWarrior/ToonWaterShader) with camera depth from Bastiaan Olij; `Water.gdshader` intersection depth from godotshaders.com "shield shader with intersection highlight". Keep the headers in these files.
- Crew bodies and hair (`assets/models/crew/`, `source_art/crew/`): Quaternius, [Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html), CC0 1.0. Outfits, props and retargeting by the character pipeline in `tools/character-pipeline/`.
- Crew animations: Adobe Mixamo (mixamo.com), used under Adobe's terms (free for use in games; the raw file in `source_art/animation/` must not be redistributed outside this private repo).
- Terrain3D 1.1.0 (`addons/terrain_3d`): MIT licence, by Cory Petkovsek, Roope Palmroos and contributors, https://github.com/TokisanGames/Terrain3D
- Pixel Planets (`world/solar_system/pixel_planets/`) by Deep-Fold, MIT licence, https://github.com/Deep-Fold/PixelPlanets
- Pixel fonts (`assets/fonts/`), SIL Open Font License 1.1 (licence texts beside them): Silkscreen by Jason Kottke, Press Start 2P by CodeMan38, Micro 5 by Prayitno (via Google Fonts). Imported with anti-aliasing off so each glyph pixel is one screen pixel.
