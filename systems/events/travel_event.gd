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
## Only roll this event when the leader's CrewRole.specialty is one of these. Empty = any role.
@export var roles: Array[StringName] = []
## Log this event in the field journal under this kind (a specialty, e.g. &"wildlife").
## Empty = not a find.
@export var find: StringName

@export_group("Rover wear")
## Condition taken off one wheel (picked with the events stream). {wheel} in the text names it.
@export_range(0.0, 1.0) var wheel_damage := 0.0
## Extra weight per unit of average wheel wear: weight * (1 + wear_weight * (1 - avg wheel)).
## A breakdown with wear_weight 4 is 3x as likely on wheels at 50%.
@export var wear_weight := 0.0


## This event's weight for a rover whose wheels average [param average_wheel].
func weight_for(average_wheel: float) -> float:
	return weight * (1.0 + wear_weight * (1.0 - clampf(average_wheel, 0.0, 1.0)))


func mentions_crew() -> bool:
	return text.contains("{crew}")


func format_text(crew_names: PackedStringArray, rng: RandomNumberGenerator = null) -> String:
	if not mentions_crew() or crew_names.size() < 2:
		return text.replace("{crew}", "A crew member")
	var index := rng.randi_range(1, crew_names.size() - 1) if rng else randi_range(1, crew_names.size() - 1)
	return text.replace("{crew}", crew_names[index])
