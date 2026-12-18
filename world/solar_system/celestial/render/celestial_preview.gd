extends Node2D
## Bench for the celestial data (Planets team): pick what to generate in the Inspector and run
## the scene (F6). Shows the Body tree from above with BodyRenderer and prints it to Output.

enum View { HOME_SYSTEM, RANDOM_SYSTEM, GALAXY, BLACK_HOLE }

## What to generate and show.
@export var view: View = View.HOME_SYSTEM
## Seed for the generated tree (home system: the "solar_system" seed).
@export var preview_seed: int = 42
@export var print_tree := true

const TYPES := "res://world/solar_system/celestial/data/types/"


func _ready() -> void:
	var gen := BodyGenerator.new()
	var body: Body
	var renderer: BodyRenderer = $Renderer
	match view:
		View.HOME_SYSTEM:
			body = CelestialBridge.home_system(preview_seed, load("res://world/planets/terra/planet.tres"))
		View.RANDOM_SYSTEM:
			body = gen.generate_root(load(TYPES + "star_system.tres"), preview_seed)
		View.GALAXY:
			renderer.level = &"galaxy"
			renderer.max_depth = 1
			body = gen.generate_root(load(TYPES + "galaxy.tres"), preview_seed, 3, 32, 400)
		View.BLACK_HOLE:
			renderer.level = &"galaxy"
			renderer.max_depth = 2
			body = gen.generate_root(load(TYPES + "black_hole.tres"), preview_seed, 3, 32, 400)
	renderer.show_body(body)
	$Info.text = "%s  %d bodies  seed %d" % [body.display_name, body.count(), preview_seed]
	if print_tree:
		body.walk(func(b: Body, d: int) -> void:
			print("%s%s [%s] %s" % ["  ".repeat(d), b.display_name, b.type.type_id,
				("%.0f km" % b.diameter_km) if b.has_diameter() else "organizational"]))
