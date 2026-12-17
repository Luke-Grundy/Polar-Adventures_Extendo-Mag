class_name BlackHoleType
extends BodyType
## A black hole (Planets team). BlackHoleGenerator rolls a mass and sets the diameter to the
## event horizon (2 x Schwarzschild radius, 5.9 km per solar mass). Whether it grows a galaxy
## round itself is an ordinary GenerationRule on the type, not code.

## Mass range in solar masses (stellar: 5..50, supermassive: 1e6..1e9).
@export var mass_solar: Vector2 = Vector2(1.0e6, 1.0e8)
## Chance of a visible accretion disk, 0..1.
@export_range(0.0, 1.0, 0.01) var accretion_disk_chance: float = 0.7
