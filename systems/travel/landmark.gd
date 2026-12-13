@tool
class_name Landmark
extends Resource
## A place on a region's trail map: a landing site, a landmark, or the goal.

enum Kind { LANDING_SITE, LANDMARK, GOAL }

@export var id: StringName
@export var display_name: String
@export var kind: Kind = Kind.LANDMARK
@export var biome: StringName
## Map icon (see ui/screen/map_icons.gd): crash, depot, station, herd, cliff, ravine, valley, ice_shelf...
@export var icon: StringName
## Where the place sits on the region map, in map pixels (640x480 reference).
@export var map_position: Vector2
## Shown on the landing-site picker. Empty for landmarks.
@export_multiline var landing_blurb: String
## Arrival text (Narrative & Science). Becomes the journal/codex entry.
@export_multiline var description: String
## CrewRole.specialty -> extra arrival line (copied from the LandmarkTemplate).
@export var role_notes: Dictionary = {}
## Optional detailed scene for this place, built by World & Level. Empty = map only.
@export_file("*.tscn") var scene_path: String
