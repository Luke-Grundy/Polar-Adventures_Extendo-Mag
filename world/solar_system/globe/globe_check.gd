extends SceneTree
## Screenshot check for PlanetGlobe. Saves user://globe.png (Terra, facing the polar trail,
## grid + marker on), user://globe_terra_spin.png (default look) and user://globe_<id>.png
## for each non-Earth planet. Run:
##   xvfb-run -a -s "-screen 0 1280x960x24" godot --path . --rendering-driver vulkan \
##       --resolution 640x480 -s world/solar_system/globe/globe_check.gd

const SCREEN_SIZE := Vector2i(400, 300)  # the wall screen's SubViewport
const DIAMETER := 210
## Preloaded rather than using the class_name so this runs before the editor has scanned it.
const PlanetGlobeScript := preload("res://world/solar_system/globe/planet_globe.gd")


func _initialize() -> void:
	await process_frame
	var registry = root.get_node("DataRegistry")

	var terra: PlanetInfo = registry.get_planet(&"terra")
	var region: RegionInfo = registry.get_region(&"terra", &"polar_trail")
	await _shoot(terra, "user://globe.png", func(globe):
		globe.set_light_dir(Vector2(-0.6, -0.4), 0.9)
		globe.face(region.lon, region.lat - 0.25)
		globe.set_grid(true)
		globe.set_marker(true, region.lon, region.lat, 0.1))

	# Default look: side-lit and spinning, no overlays (shows the terminator and night side).
	await _shoot(terra, "user://globe_terra_spin.png", func(globe): pass)

	for p in registry.planets:
		if p.look != PlanetInfo.Look.EARTH_LIKE:
			await _shoot(p, "user://globe_%s.png" % p.id, func(globe):
				globe.set_light_dir(Vector2(-0.6, -0.4), 0.5)
				globe.set_spinning(false))
	quit()


## Build a wall-screen-sized 2D viewport with a globe in the middle and save it.
func _shoot(planet: PlanetInfo, path: String, configure: Callable) -> void:
	var screen := SubViewport.new()
	screen.size = SCREEN_SIZE
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Color("0b0f1a")
	bg.size = Vector2(SCREEN_SIZE)
	screen.add_child(bg)
	root.add_child(screen)

	var globe = PlanetGlobeScript.new()
	globe.setup(planet, DIAMETER)
	globe.position = Vector2(SCREEN_SIZE) / 2.0
	screen.add_child(globe)
	configure.call(globe)

	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := screen.get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
	screen.queue_free()
	await process_frame
