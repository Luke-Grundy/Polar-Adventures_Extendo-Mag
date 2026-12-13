@tool
class_name CargoBay
extends Resource
## One storage area in the rover's cabin (galley, water tank, fuel tank, roof rack...).
## Shown as a slot on the rover diagnostics screen. Owned by Systems; numbers are data.

@export var id: StringName
@export var display_name: String
## Short label drawn inside the slot on the blueprint (keep it under ~8 letters).
@export var short_name: String
@export_multiline var description: String
## How much this bay holds, in cargo space units. A supply's space per unit is SupplyType.bulk.
@export var capacity: float = 20.0
## Supply ids this bay can hold. Leave empty for a general bay that takes anything.
@export var accepts: Array[StringName] = []
## Lower numbers fill first. Dedicated bays should come before general ones so the roof rack
## only takes what the proper bay can't.
@export var fill_priority: int = 0


func accepts_supply(supply_id: StringName) -> bool:
	return accepts.is_empty() or supply_id in accepts
