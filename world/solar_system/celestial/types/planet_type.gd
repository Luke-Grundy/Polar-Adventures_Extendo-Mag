class_name PlanetType
extends BodyType
## A planet (Planets team). PlanetGenerator rolls its look (a PlanetInfo.Look, which picks the
## Deep-Fold pixel planet) by weight. The home system's planets come from SolarSystemGen
## instead and keep its looks.

## PlanetInfo.Look value -> weight. Empty = BARREN only.
@export var look_weights: Dictionary = {}
## Chance a GAS_GIANT gets rings, 0..1.
@export_range(0.0, 1.0, 0.01) var ring_chance: float = 0.5
