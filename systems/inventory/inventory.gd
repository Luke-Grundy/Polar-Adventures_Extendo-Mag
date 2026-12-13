@tool
class_name Inventory
extends RefCounted
## Supply quantities keyed by SupplyType id. Replaces the assignment's supplies dictionary.

signal changed(supply_id: StringName, new_amount: int)

var _amounts: Dictionary = {}


func get_amount(supply_id: StringName) -> int:
	return _amounts.get(supply_id, 0)


func add(supply_id: StringName, amount: int) -> void:
	set_amount(supply_id, get_amount(supply_id) + amount)


## Removes up to [param amount]. Returns false (and removes nothing) if there isn't enough.
func remove(supply_id: StringName, amount: int) -> bool:
	if get_amount(supply_id) < amount:
		return false
	set_amount(supply_id, get_amount(supply_id) - amount)
	return true


func set_amount(supply_id: StringName, amount: int) -> void:
	_amounts[supply_id] = maxi(amount, 0)
	changed.emit(supply_id, _amounts[supply_id])


func apply_effects(effects: Dictionary) -> void:
	for supply_id in effects:
		add(StringName(supply_id), int(effects[supply_id]))


func to_dict() -> Dictionary:
	return _amounts.duplicate()


func from_dict(data: Dictionary) -> void:
	_amounts.clear()
	for key in data:
		set_amount(StringName(key), int(data[key]))
