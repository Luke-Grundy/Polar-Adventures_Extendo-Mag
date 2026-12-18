class_name Body
extends Resource
## One entry in the celestial hierarchy (Planets team): a galaxy, star system, star, planet,
## moon, black hole or asteroid. Every kind uses this same class; what makes a star a star is
## its [member type], a shared BodyType resource.
##
## Data only. A Body never makes or owns Nodes: BodyRenderer (and, for now, OrbitView through
## CelestialBridge) read Bodies and draw them. Positions are never stored here either:
## PositionCalculator works them out from [member orbit] and the simulation time.
##
## Ownership vs orbits: a Body's parent is whichever Body lists it in [member children]
## (one parent, never stored twice). Who it physically circles is its Orbit's
## [member Orbit.around]: empty = the parent's centre, or the id of one of the parent's
## [member orbital_groups] (a barycentre, e.g. a binary star pair).
##
##   var star := Body.new()
##   star.type = load("res://world/solar_system/celestial/data/types/star.tres")
##   star.diameter_km = 1_392_700.0
##
## Saving: a generated tree is rebuilt from its seed, so the game never needs to save it.
## ResourceSaver.save(root, "user://x.tres") still works (Types stay shared by path).

## Unique within its tree, e.g. &"terra" or &"sys/star0".
@export var id: StringName
@export var display_name: String
## Shared configuration for this kind of body. Never edited per body: per-body values go here
## on the Body, and per-body tweaks of a Type default go in [member overrides].
@export var type: BodyType
## Real diameter in km. 0 = not a physical object (galaxies, star systems).
@export var diameter_km: float = 0.0
## How it moves round its parent (or one of the parent's orbital groups). null = it sits at
## its parent's centre (a lone star in its system) or it is a root.
@export var orbit: Orbit
@export var children: Array[Body] = []
## Shared orbits among this body's children (binary stars round a barycentre).
@export var orbital_groups: Array[OrbitalGroup] = []
## Per-body changes to Type defaults, keyed "feature.property", e.g. {"visual.color": Color.RED}.
## Read through get_setting(). Use sparingly: most per-body values have their own field.
@export var overrides: Dictionary = {}
## Values a TypeGenerator rolled for this body that only some kinds have, e.g.
## "spectral_class" (stars), "look" (planets), "shape" (galaxies), "home" (the player's system).
@export var properties: Dictionary = {}
## The seed this body (and everything under it) was generated from. Children derive their own
## seeds from it, so a subtree is the same whatever its siblings rolled.
@export var body_seed: int = 0
## Migration link (phase 1): the wall screen still draws PlanetInfo, so planets carry the one
## SolarSystemGen made (Terra's is a copy of the authored .tres with its regions).
@export var planet_info: PlanetInfo


func is_physical() -> bool:
	return type != null and type.is_physical()


func has_diameter() -> bool:
	return diameter_km > 0.0


func add_child_body(child: Body) -> void:
	children.append(child)


## This body or a descendant with [param body_id], else null.
func find(body_id: StringName) -> Body:
	if id == body_id:
		return self
	for c in children:
		var hit := c.find(body_id)
		if hit:
			return hit
	return null


## The parent of [param body_id] inside this tree (the parent is implied by children lists).
func find_parent_of(body_id: StringName) -> Body:
	for c in children:
		if c.id == body_id:
			return self
		var hit := c.find_parent_of(body_id)
		if hit:
			return hit
	return null


func find_group(group_id: StringName) -> OrbitalGroup:
	for g in orbital_groups:
		if g.id == group_id:
			return g
	return null


## Calls [param visit] (body, depth) on this body and every descendant, parents first.
func walk(visit: Callable, depth: int = 0) -> void:
	visit.call(self, depth)
	for c in children:
		c.walk(visit, depth + 1)


## Number of bodies in this tree, this one included.
func count() -> int:
	var n := 1
	for c in children:
		n += c.count()
	return n


## Children whose type has [param type_id].
func children_of_type(type_id: StringName) -> Array[Body]:
	var out: Array[Body] = []
	for c in children:
		if c.type and c.type.type_id == type_id:
			out.append(c)
	return out


## A Type setting with this body's override applied: "visual.color", "behaviour.landable", ...
func get_setting(key: String, fallback: Variant = null) -> Variant:
	if overrides.has(key):
		return overrides[key]
	if type:
		return type.default_setting(key, fallback)
	return fallback
