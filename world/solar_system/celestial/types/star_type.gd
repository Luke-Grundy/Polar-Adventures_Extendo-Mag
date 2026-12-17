class_name StarType
extends BodyType
## A star (Planets team). StarGenerator picks a spectral class by weight, then a diameter
## inside that class's share of the size range.

## Classes from cool and small to hot and large ("M", "K", "G", "F", "A").
@export var spectral_classes: PackedStringArray = PackedStringArray(["M", "K", "G", "F", "A"])
## How often each class comes up (same order).
@export var class_weights: PackedInt32Array = PackedInt32Array([5, 4, 3, 2, 1])
## Colour per class (same order); the renderer tints the star with it.
@export var class_colors: PackedColorArray = PackedColorArray([
	Color(1.0, 0.55, 0.35), Color(1.0, 0.75, 0.45), Color(1.0, 0.93, 0.7),
	Color(0.95, 0.95, 1.0), Color(0.75, 0.85, 1.0)])
