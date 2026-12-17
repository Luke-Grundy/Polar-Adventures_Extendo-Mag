class_name GalaxyType
extends BodyType
## A galaxy (Planets team), organizational: no diameter of its own; its star systems get FIXED
## orbits placed by GalaxyGenerator along its shape. A central black hole is an optional
## GenerationRule, so galaxies can form with or without one.

enum Shape { SPIRAL, BARRED_SPIRAL, ELLIPTICAL, IRREGULAR }

## Weight per Shape, in enum order.
@export var shape_weights: PackedInt32Array = PackedInt32Array([4, 2, 2, 1])
@export var arm_count: Vector2i = Vector2i(2, 5)
## Radius in light years that its star systems spread over.
@export var radius_ly: Vector2 = Vector2(20000.0, 60000.0)
