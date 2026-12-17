## Headless checks for the celestial Body architecture (Planets team).
##   godot --headless --path . -s world/solar_system/celestial/tests/celestial_check.gd
## Prints "All celestial checks passed." or exits with code 1. tests/run_checks.gd runs the same
## checks through CelestialCheck.run().
extends SceneTree


func _initialize() -> void:
	var failures := CelestialCheck.run()
	for f in failures:
		printerr("FAIL: " + f)
	if failures.is_empty():
		print("All celestial checks passed.")
	quit(0 if failures.is_empty() else 1)
