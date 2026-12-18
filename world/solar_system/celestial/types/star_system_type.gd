class_name StarSystemType
extends BodyType
## A star system (Planets team), organizational: holds its stars, planets and belts.
## StarSystemGenerator turns two or more stars into an OrbitalGroup (binary) after its rules run,
## and builds the home system from SolarSystemGen so existing seeds keep their planets.

## Farthest a planet sits, in multiples of the binary separation, before it may circle both
## stars (planets closer than this would be torn away, so they are pushed out).
@export var circumbinary_min_factor: float = 3.0
## Binary separation range, km (centre to centre).
@export var binary_separation_km: Vector2 = Vector2(1.5e7, 6.0e7)
