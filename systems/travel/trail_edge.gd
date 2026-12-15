@tool
class_name TrailEdge
extends Resource
## A one-way trail between two places.

@export var from_id: StringName
@export var to_id: StringName
@export var distance_km: int = 100
## The road this trail follows, in trail-map px from the start stop to the end stop, planned over
## the ground by RoutePlanner. Empty = a straight line (hand-made maps); use TrailMap.path_of().
@export var path: PackedVector2Array = PackedVector2Array()
