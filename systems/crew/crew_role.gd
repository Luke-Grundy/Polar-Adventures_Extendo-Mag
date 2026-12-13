@tool
class_name CrewRole
extends Resource
## A crew specialty the player can lead as (Scientist, Historian, Ship Engineer).

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Kept from the assignment for when the store economy returns.
@export var starting_funds: float = 0.0
## supply id -> amount the crew leaves the ship with (v1 has no store).
@export var starting_supplies: Dictionary = {}
## What this role documents or fixes. Hook for future interactions (wildlife, fossils, repairs).
@export var specialty: StringName
