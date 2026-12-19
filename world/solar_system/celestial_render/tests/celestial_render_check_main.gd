extends SceneTree
## Standalone run of CelestialRenderCheck (Planets team, #165).
## godot --headless --path . -s world/solar_system/celestial_render/tests/celestial_render_check_main.gd
## Prints "Celestial render checks passed." and exits 0 when all good.


func _initialize() -> void:
	await process_frame
	var fails = CelestialRenderCheck.run(root)
	if fails.is_empty():
		print("Celestial render checks passed.")
	else:
		print("FAILED:\n  " + "\n  ".join(fails))
	quit(0 if fails.is_empty() else 1)
