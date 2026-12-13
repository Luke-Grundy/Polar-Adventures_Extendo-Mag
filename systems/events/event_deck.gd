@tool
class_name EventDeck
extends Resource
## A weighted set of TravelEvents for a region.

@export var events: Array[TravelEvent] = []
## Chance of an event per km driven. The assignment's 1-in-40 per 2 km tick is 1/80 per km.
@export var chance_per_km: float = 1.0 / 80.0
@export var debug_chance_per_km: float = 1.0 / 16.0


## Rolls once for one km of driving. Returns null when nothing happens.
func roll(biome: StringName, debug_mode: bool) -> TravelEvent:
	var chance := debug_chance_per_km if debug_mode else chance_per_km
	if randf() >= chance:
		return null
	var pool: Array[TravelEvent] = []
	for event in events:
		if event.biomes.is_empty() or biome in event.biomes:
			# Debug mode only picks crew events, so the name swap gets tested (same as the assignment).
			if not debug_mode or event.mentions_crew():
				pool.append(event)
	return pick_weighted(pool)


static func pick_weighted(pool: Array[TravelEvent]) -> TravelEvent:
	if pool.is_empty():
		return null
	var total := 0.0
	for event in pool:
		total += event.weight
	var pick := randf() * total
	for event in pool:
		pick -= event.weight
		if pick <= 0.0:
			return event
	return pool.back()
