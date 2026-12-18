class_name BehaviourSettings
extends Resource
## What a BodyType does in the game (Planets team).

## Lights its neighbours (stars): renderers use it as a light source.
@export var emits_light: bool = false
## The rover can land on it (needs regions on its PlanetInfo too).
@export var landable: bool = false
## The camera may lock onto it / the player may travel to it.
@export var visitable: bool = true
## Spin period range in hours (x == y == 0 = no spin).
@export var rotation_period_h: Vector2 = Vector2.ZERO
