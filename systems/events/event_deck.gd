@tool
class_name EventDeck
extends Resource
## A weighted set of TravelEvents for a region.

@export var events: Array[TravelEvent] = []
## Chance of an event per km driven. The assignment's 1-in-40 per 2 km tick is 1/80 per km.
@export var chance_per_km: float = 1.0 / 80.0
@export var debug_chance_per_km: float = 1.0 / 16.0


## Rolls once for one km of driving. Returns null when nothing happens.
## Pass the run's "events" generator (GameState.events_rng) so the same world seed gives the same events.
## [param specialty] is the leader's CrewRole.specialty: events with a roles filter only roll
## for those roles. [param season] scales the chance (SeasonInfo.event_chance_scale) and each
## event's weight (TravelEvent.season_weights). [param average_wheel] is the rover's wheel condition (RoverCondition.average_wheel()): worn
## wheels make breakdown events (TravelEvent.wear_weight) more likely.
func roll(biome: StringName, debug_mode: bool, rng: RandomNumberGenerator = null,
		average_wheel: float = 1.0, specialty: StringName = &"", season: SeasonInfo = null) -> TravelEvent:
	var chance := debug_chance_per_km if debug_mode else chance_per_km * (season.event_chance_scale if season else 1.0)
	if (rng.randf() if rng else randf()) >= chance:
		return null
	var pool: Array[TravelEvent] = []
	for event in events:
		if not event.roles.is_empty() and not specialty in event.roles:
			continue
		if event.biomes.is_empty() or biome in event.biomes:
			# Debug mode only picks crew events, so the name swap gets tested (same as the assignment).
			if not debug_mode or event.mentions_crew():
				if event.weight_for(average_wheel, season.id if season else &"") > 0.0:
					pool.append(event)
	return pick_weighted(pool, rng, average_wheel, season.id if season else &"")


static func pick_weighted(pool: Array[TravelEvent], rng: RandomNumberGenerator = null,
		average_wheel: float = 1.0, season: StringName = &"") -> TravelEvent:
	if pool.is_empty():
		return null
	var total := 0.0
	for event in pool:
		total += event.weight_for(average_wheel, season)
	var pick := (rng.randf() if rng else randf()) * total
	for event in pool:
		pick -= event.weight_for(average_wheel, season)
		if pick <= 0.0:
			return event
	return pool.back()
