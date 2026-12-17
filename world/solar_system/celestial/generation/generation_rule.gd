class_name GenerationRule
extends Resource
## One "may grow children of this type" rule on a BodyType (Planets team). BodyGenerator runs a
## type's rules in order for each new body: checks the conditions, rolls [member probability]
## once, then makes [member min_count]..[member max_count] children (cut by the generation
## limits and the parent type's allowed/forbidden child types).

## Type of the children this rule makes.
@export var child_type: BodyType
@export_range(0, 64) var min_count: int = 1
@export_range(0, 64) var max_count: int = 1
## Chance the rule fires at all, 0..1.
@export_range(0.0, 1.0, 0.01) var probability: float = 1.0

@export_group("Conditions")
## Only at these hierarchy depths of the PARENT (root = 0). -1 = no limit.
@export var min_depth: int = -1
@export var max_depth: int = -1
## Parent must be at least this big, km (e.g. only planets over 2000 km get moons). 0 = any.
@export var min_parent_diameter_km: float = 0.0
## Parent must have this key set truthy in Body.properties (e.g. &"accretion_disk"). Empty = any.
@export var requires_parent_property: StringName

@export_group("Combinations")
## Only the first rule that fires in the same group runs (pick one of several options).
@export var exclusive_group: StringName
## Skip this rule if the parent already has a child of any of these type ids.
@export var excludes_types: Array[StringName] = []
@export_group("")


## Do the conditions hold for [param parent] at [param depth]? [param fired_groups] = exclusive
## groups that already fired on this parent.
func applies_to(parent: Body, depth: int, fired_groups: Dictionary) -> bool:
	if child_type == null:
		return false
	if min_depth >= 0 and depth < min_depth:
		return false
	if max_depth >= 0 and depth > max_depth:
		return false
	if min_parent_diameter_km > 0.0 and parent.diameter_km < min_parent_diameter_km:
		return false
	if requires_parent_property != &"" and not parent.properties.get(requires_parent_property, false):
		return false
	if exclusive_group != &"" and fired_groups.has(exclusive_group):
		return false
	for c in parent.children:
		if c.type and excludes_types.has(c.type.type_id):
			return false
	return true


## How many children this time (0 when the probability roll fails).
func roll_count(rng: RandomNumberGenerator) -> int:
	if rng.randf() >= probability:
		return 0
	return rng.randi_range(mini(min_count, max_count), maxi(min_count, max_count))
