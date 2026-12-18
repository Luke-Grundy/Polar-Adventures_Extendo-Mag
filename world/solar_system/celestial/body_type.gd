@abstract
class_name BodyType
extends Resource
## Shared configuration for one kind of celestial body (Planets team). Abstract: use a
## specialised type (StarType, PlanetType, MoonType, BlackHoleType, GalaxyType,
## StarSystemType, AsteroidType). Types live as .tres files in data/types/ and are shared by
## every Body of that kind.
##
## Hybrid design: kind-specific settings sit on the subclass (a StarType's spectral classes),
## common feature blocks are composed resources (visual, physical, behaviour, orbital), so a
## new kind rarely needs a new class.
##
## A Type is read-only at runtime. Generators read ranges and rules from it and write the rolled
## values onto the Body. Nothing may set a Type property while generating (celestial_check
## verifies the files are unchanged after generating hundreds of bodies).

## PHYSICAL bodies have a real diameter (stars, planets, moons...). ORGANIZATIONAL ones only
## group other bodies (galaxies, star systems) and have no size of their own.
enum Category { PHYSICAL, ORGANIZATIONAL }

## Unique id, e.g. &"planet". Rules and restrictions refer to types by this id.
@export var type_id: StringName
@export var display_name: String
@export var category: Category = Category.PHYSICAL
## May a body of this type exist with no parent (top of a generated tree)?
@export var can_be_root: bool = false

@export_group("Size")
## Real diameter range in km for generated bodies (PHYSICAL only).
@export var diameter_km_min: float = 0.0
@export var diameter_km_max: float = 0.0
## A child of this type is never more than this share of its parent's diameter (0 = no cap).
## Keeps moons smaller than their planet.
@export_range(0.0, 1.0, 0.01) var max_parent_fraction: float = 0.0

@export_group("Features")
## How it looks (renderer settings). Optional: missing blocks fall back to defaults.
@export var visual: VisualSettings
## Physical ranges (density, temperature). Optional.
@export var physical: PhysicalProperties
## What it does in the game (emits light, landable, visitable). Optional.
@export var behaviour: BehaviourSettings
## Whether and how it orbits, and how far its children sit. Optional.
@export var orbital: OrbitalCapabilities

@export_group("Generation")
## What children a body of this type may grow (applied by BodyGenerator in order).
@export var generation_rules: Array[GenerationRule] = []
## Optional custom generator; empty = the shared TypeGenerator.
@export var generator: TypeGenerator
## If not empty, only these child type ids are allowed. Empty = any type (the default).
@export var allowed_child_types: Array[StringName] = []
## Child type ids this type may never hold (checked after allowed_child_types).
@export var forbidden_child_types: Array[StringName] = []
@export_group("")


func is_physical() -> bool:
	return category == Category.PHYSICAL


## May a body of this type hold a child of type [param child]? Anything goes unless restricted.
func allows_child(child: BodyType) -> bool:
	if child == null:
		return false
	if not allowed_child_types.is_empty() and not allowed_child_types.has(child.type_id):
		return false
	return not forbidden_child_types.has(child.type_id)


## Is [param km] a valid diameter for this type? (1% slack for float round trips.)
func diameter_in_range(km: float) -> bool:
	if not is_physical():
		return km == 0.0
	return km >= diameter_km_min * 0.99 and km <= diameter_km_max * 1.01


## A default from one of the feature blocks, by "feature.property" ("visual.color").
func default_setting(key: String, fallback: Variant = null) -> Variant:
	var parts := key.split(".", false, 1)
	if parts.size() != 2:
		return get(key) if key in self else fallback
	var block: Resource = get(parts[0]) if parts[0] in self else null
	if block and parts[1] in block:
		return block.get(parts[1])
	return fallback


## The visual block, or a shared default when the type has none (never edit the result).
func visual_or_default() -> VisualSettings:
	return visual if visual else VisualSettings.fallback()


func orbital_or_default() -> OrbitalCapabilities:
	return orbital if orbital else OrbitalCapabilities.fallback()
