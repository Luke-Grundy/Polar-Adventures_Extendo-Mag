@tool
class_name SeasonInfo
extends Resource
## A season on the trail: how the sun and sky look and how it shifts travel events. Near the
## pole winter is polar night (the sun never rises) and summer is the midnight sun (it never
## sets, it just circles low). The player picks the season on the incident report
## (GameState.season); one .tres per season in data/seasons/, matched by id.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String

@export_group("Light")
## Sun angle above the horizon (degrees). Low = long shadows. Polar night uses the moon instead.
@export_range(1.0, 89.0) var sun_elevation_deg := 50.0
## Compass direction the light comes from (degrees, same yaw as the iso camera's frame).
@export_range(-180.0, 180.0) var sun_yaw_deg := -30.0
## The toon shader divides by PI, so ~2.2 reads as plain daylight at 50 degrees. Flat ground
## gets about energy x sin(elevation), so a low sun needs more energy to stay as bright.
@export_range(0.0, 4.0) var sun_energy := 2.2
@export var sun_color := Color(1.0, 0.95, 0.85)
@export var ambient_color := Color(0.55, 0.65, 0.8)
@export_range(0.0, 2.0) var ambient_energy := 0.35
## Sky behind the terrain (the view's flat background colour).
@export var background_color := Color("0b1220")

@export_group("Events")
## Multiplies the region's EventDeck chance per km (more goes wrong in the dark and cold).
@export_range(0.0, 4.0) var event_chance_scale := 1.0


## Lights the 3D trail: sets [param sun] and the WorldEnvironment's environment (duplicated
## first, so the scene's shared resource isn't changed for every instance).
func apply_to(sun: DirectionalLight3D, world_env: WorldEnvironment) -> void:
	if sun:
		sun.rotation_degrees = Vector3(-sun_elevation_deg, sun_yaw_deg, 0.0)
		sun.light_energy = sun_energy
		sun.light_color = sun_color
	if world_env and world_env.environment:
		var env: Environment = world_env.environment.duplicate()
		env.background_color = background_color
		env.ambient_light_color = ambient_color
		env.ambient_light_energy = ambient_energy
		world_env.environment = env
