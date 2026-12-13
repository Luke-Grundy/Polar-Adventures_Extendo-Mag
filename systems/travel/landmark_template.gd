@tool
class_name LandmarkTemplate
extends Resource
## A kind of place the trail generator can put on a map (Research station, Caribou herd...).
## Narrative & Science own the text; Systems own the placement rules.

@export var id: StringName
@export var display_name: String
@export var kind: Landmark.Kind = Landmark.Kind.LANDMARK
@export var icon: StringName
## Terrain biomes (names from world/solar_system/terrain/biomes.gd, e.g. "Tundra") it can sit on.
@export var biomes: PackedStringArray = []
## Prefer cells next to open water (ice shelf edges, walrus haul-outs).
@export var needs_coast: bool = false
@export var max_count: int = 2
## Relative chance when several templates fit a cell.
@export var weight: float = 1.0
@export_multiline var description: String
## Crash sites only: shown when the site is picked on the incident report.
@export_multiline var blurb: String
## Extra line on arrival for the player's crew role: CrewRole.specialty ("wildlife", "fossils",
## "repairs") -> text. Uses NarrativeFill tokens.
@export var role_notes: Dictionary = {}
