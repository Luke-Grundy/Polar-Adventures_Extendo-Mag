@tool
extends Node3D
## Scene wrapper so PropFactory picks these up from assets/models/props/<icon>.tscn.
## The geometry is built by ArtProps from the Art & Design design docs (docs/design/polar_trail/).

@export var kind: StringName

func _ready() -> void:
	if get_child_count() == 0:
		ArtProps.build(kind, self, hash(String(name)))
