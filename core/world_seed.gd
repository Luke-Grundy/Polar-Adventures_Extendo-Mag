extends Node
## The universal world seed (autoload "WorldSeed"). Everything random in the game is derived
## from this one number, so the same seed always builds the same world: the solar system, the
## planets' looks and terrain, the trail map, travel events, quiz questions and so on.
##
## The seed shows on the incident report (WORLD SEED field) and in the Inspector: select the
## WorldSeed node in the Remote scene tree while the game runs. Set start_seed below to start
## every run on one seed (0 = a new random seed each launch).
##
## Systems never call randi()/randf() directly; they ask for their own stream:
##   WorldSeed.sub_seed("trail_map")   -> int seed for a generator
##   WorldSeed.rng("events")           -> RandomNumberGenerator
## See core/seeds.gd for the list of stream names.

## Emitted after the seed changes. Screens that show generated content rebuild from it.
signal seed_changed(new_seed: int)

## Seed used when the game starts. 0 = pick a new random seed each launch.
@export var start_seed: int = 0

## The current world seed. Change it with set_seed() so listeners hear about it.
@export var world_seed: int = 0
## The word or phrase the seed was typed as, if any (shown instead of the number).
var seed_text := ""


func _ready() -> void:
	world_seed = start_seed if start_seed != 0 else Seeds.fresh()


## Use a specific seed (typed by the player, loaded from a save, or set by a test).
func set_seed(value: int) -> void:
	seed_text = ""
	if value == world_seed:
		return
	world_seed = value
	seed_changed.emit(world_seed)


## Use a seed the player typed: a number, or any word or phrase ("aurora" is a valid world).
func set_seed_text(text: String) -> void:
	var clean := text.strip_edges()
	world_seed = Seeds.parse(clean)
	seed_text = "" if clean.is_valid_int() else clean.to_lower()
	seed_changed.emit(world_seed)


## Roll a brand new world.
func reroll() -> void:
	set_seed(Seeds.fresh())


## Seed for one named stream of the current world (see core/seeds.gd).
func sub_seed(stream: String) -> int:
	return Seeds.derive(world_seed, stream)


## A RandomNumberGenerator for one named stream of the current world. Each call starts the
## stream from the beginning; keep the returned generator if you need a sequence.
func rng(stream: String) -> RandomNumberGenerator:
	return Seeds.rng(world_seed, stream)


## The seed as the player sees and types it.
func label() -> String:
	return seed_text if seed_text != "" else str(world_seed)
