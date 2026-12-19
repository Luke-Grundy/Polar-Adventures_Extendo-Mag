class_name StarVisualHandler
extends BodyVisualHandler
## Stars: the wall screen's StarSprite (boiling surface + corona, optional Deep-Fold sunspots,
## blobs, storms from Settings > Sun effects). Seeded from the system seed so it matches the
## classic view's sun. The lens flare is drawn by CelestialSystemView over the whole screen.


func _init() -> void:
	handler_name = "Star"


func can_handle(body: Body) -> bool:
	return body.get_setting("visual.draw_as", VisualSettings.DrawAs.DISC) == VisualSettings.DrawAs.STAR


func make_canvas_visual(_body: Body, renderer: Node) -> Node2D:
	var s := StarSprite.new()
	s.setup(8, int(renderer.get(&"system_seed")) if renderer else 0)
	var settings := _settings()
	if settings:
		s.set_effects(settings.get_value(&"sun_sunspots"), settings.get_value(&"sun_blobs"),
				settings.get_value(&"sun_storms"))
	return s


func canvas_extent(_body: Body) -> float:
	return StarSprite.HALO_SCALE + 0.2   # Deep-Fold blobs/storms reach twice the sun's size


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Settings") if tree else null
