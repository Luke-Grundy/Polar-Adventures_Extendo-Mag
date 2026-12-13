# Deep-Fold Pixel Planets (vendored)

Shaders, scenes and scripts from [Deep-Fold/PixelPlanets](https://github.com/Deep-Fold/PixelPlanets) (MIT, see LICENSE.txt), copied 2026-12-13 from the Godot 4 version (commit of 2024-03-29). Changes from the original: paths (`res://Planets/` -> this folder), scene uids removed, and every `randf()/randi()/randf_range()` now goes through `Planet.gd`'s `rng` so `randomize_colors()` is repeatable from the world seed.

Used by `PlanetSprite` for every planet that isn't Earth-like (Terra keeps `pixel_planet.gdshader`, which draws the real terrain map):

| PlanetInfo.Look | Deep-Fold scene |
|---|---|
| BARREN | NoAtmosphere (craters) |
| GAS_GIANT | GasPlanet, or GasPlanetLayers when `has_ring` |
| LAVA | LavaWorld (lava rivers) |
| ICE | IceWorld (lakes + clouds) |
| DRY | DryTerran |
| OCEAN | Rivers (wet terran, rivers + clouds) |
| ISLANDS | LandMasses (oceans, islands, clouds) |
| ASTEROID | Asteroids (one rock) |

Every scene's root script extends `Planet.gd`: `set_pixels(px)`, `set_light(uv)`, `set_seed(int)`, `set_rotates(rad)`, `set_colors(...)`, `set_dither(bool)`, and it animates itself in `_process`. Each layer is its own child node, so you can toggle layers in the remote tree.
