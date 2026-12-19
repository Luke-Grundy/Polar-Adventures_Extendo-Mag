class_name MarkerVisualHandler
extends BodyVisualHandler
## Everything else (asteroids, black holes, galaxies, star systems, unknown kinds): the bench
## renderer's BodyVisual (pixel disc, black hole with its disk, or a marker diamond for
## organizational bodies). Registered last, so it catches whatever no other handler took.


func _init() -> void:
	handler_name = "Marker"


func can_handle(_body: Body) -> bool:
	return true
