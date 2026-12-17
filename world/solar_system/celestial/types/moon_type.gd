class_name MoonType
extends BodyType
## A moon (Planets team). Uses the shared TypeGenerator: diameter from the range (capped by
## max_parent_fraction of its planet), orbit from the planet type's child distances.

## Chance the moon always shows its planet the same face, 0..1 (stored as "tidally_locked").
@export_range(0.0, 1.0, 0.01) var tidal_lock_chance: float = 0.8
