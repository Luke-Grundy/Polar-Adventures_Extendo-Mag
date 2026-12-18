class_name PhysicalProperties
extends Resource
## Physical ranges for a BodyType (Planets team). Generators roll a value per body and store it
## in [member Body.properties] ("density_g_cm3", "surface_temp_k"). Ranges with x == y == 0 are
## skipped (not meaningful for that kind).

## Mean density range, g/cm³ (Earth 5.5, gas giants about 1.3).
@export var density_g_cm3: Vector2 = Vector2.ZERO
## Surface (or photosphere) temperature range, kelvin.
@export var surface_temp_k: Vector2 = Vector2.ZERO
## Chance a body of this type has an atmosphere, 0..1.
@export_range(0.0, 1.0, 0.01) var atmosphere_chance: float = 0.0
