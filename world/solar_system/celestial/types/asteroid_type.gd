class_name AsteroidType
extends BodyType
## An asteroid or small rock (Planets team). The wall screen's belt (AsteroidBelt) still makes
## its own rocks; this type is for named, selectable asteroids in generated systems.

## How lumpy the outline is, 0 = round (stored as "irregularity").
@export var irregularity: Vector2 = Vector2(0.2, 0.6)
