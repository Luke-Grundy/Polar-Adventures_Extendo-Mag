class_name PlanetVisualHandler
extends BodyVisualHandler
## Planets with wall-screen data (Body.planet_info): the same live PlanetSprite the wall screen
## draws (Deep-Fold Pixel Planets, or the Earth-like terrain shader for Terra), lit by the real
## sun direction so they show phases, with the rim light and eclipse corona.


func _init() -> void:
	handler_name = "Planet"


func can_handle(body: Body) -> bool:
	return body.planet_info != null \
			and body.get_setting("visual.draw_as", VisualSettings.DrawAs.DISC) == VisualSettings.DrawAs.PIXEL_PLANET


func make_canvas_visual(body: Body, _renderer: Node) -> Node2D:
	var s := PlanetSprite.new()
	s.setup(planet_info_for(body), 8)
	return s


## The PlanetInfo the sprite draws. Moons override this (they have none in the data).
func planet_info_for(body: Body) -> PlanetInfo:
	return body.planet_info


func canvas_extent(body: Body) -> float:
	var p := planet_info_for(body)
	if p and p.has_ring:
		return 3.2       # Deep-Fold rings reach well past the disc
	return 1.4           # atmosphere + rim light


func update_visual(inst: BodyVisualInstance, frame: RenderFrame) -> void:
	var s := inst.visual as PlanetSprite
	if s == null or not frame.has_star:
		return
	var world := inst.global_position
	var light: Vector3
	if frame.classic_light or not frame.context.real_sun_light:
		var d := frame.star_screen - inst.screen_pos
		d = d.normalized() if d.length() > 0.001 else Vector2(-0.6, -0.4).normalized()
		light = Vector3(d.x, -d.y, 0.25).normalized()
	else:
		light = PlanetLighting.view_light(world, frame.star_world, frame.camera_position,
				frame.camera_right, frame.camera_up)
	var eclipse := 0.0
	if inst.depth < frame.star_depth:
		eclipse = PlanetLighting.coverage(inst.screen_pos, inst.diameter_px * 0.5,
				frame.star_screen, frame.star_radius_px)
	s.set_sun(light, eclipse, frame.rim_light and not frame.classic_light)
