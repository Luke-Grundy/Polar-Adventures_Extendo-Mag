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
## What this role documents or fixes (wildlife, fossils, repairs). Picks the arrival note at
## each stop, the role-only travel events (TravelEvent.roles), and the field journal's entries.
@export var specialty: StringName
## How well this role patches the rover on the trail: scales RoverSpec.repair_amount.
## 0 = can't do field repairs (the wheels just keep wearing).
@export_range(0.0, 1.0) var field_repair := 0.0
