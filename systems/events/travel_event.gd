@tool
class_name TravelEvent
extends Resource
## Something that can happen while the rover drives. {crew} is replaced with a crew member's name
## (never the leader), like RANDOM_NAME in the assignment.

@export_multiline var text: String
@export var weight: float = 1.0
## supply id -> change in amount, e.g. {"equipment": -1}. Empty = flavour only.
@export var effects: Dictionary = {}
## Only roll this event in these biomes. Empty = anywhere.
@export var biomes: Array[StringName] = []


func mentions_crew() -> bool:
	return text.contains("{crew}")


func format_text(crew_names: PackedStringArray, rng: RandomNumberGenerator = null) -> String:
	if not mentions_crew() or crew_names.size() < 2:
		return text.replace("{crew}", "A crew member")
	var index := rng.randi_range(1, crew_names.size() - 1) if rng else randi_range(1, crew_names.size() - 1)
	return text.replace("{crew}", crew_names[index])
