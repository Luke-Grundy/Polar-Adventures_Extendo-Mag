@tool
class_name RoverCargo
extends Inventory
## The rover's inventory: an Inventory (same totals API the rest of the game already uses) that
## also knows which cabin bay every unit sits in, and how much room is left.
##
## Totals still go through get_amount / add / remove / set_amount, so travel events, the quiz and
## saves work unchanged. When a total goes up, the extra is stowed into the bays that accept it
## (RoverSpec.bays_in_fill_order); when it goes down, it comes out of the last-filled bay first.
##
## Hooks for the bidding stage (not built yet): space_for() says how much of a supply will fit,
## fits() checks a whole lot, stow_lot() loads a won lot and returns whatever didn't fit, and
## value_of() prices cargo from SupplyType.price.

## A bay's contents changed (for the diagnostics screen).
signal bay_changed(bay_id: StringName)
## Supplies were turned away because every bay that takes them is full.
signal overflowed(supply_id: StringName, amount: int)

var spec: RoverSpec
## bay id -> { supply id -> amount }
var _bays: Dictionary = {}
## supply id -> SupplyType (for bulk and price). Filled from DataRegistry or set_supply_types().
var _types: Dictionary = {}


func _init(rover_spec: RoverSpec = null, supply_types: Array = []) -> void:
	spec = rover_spec
	set_supply_types(supply_types)
	if spec:
		for bay in spec.bays:
			_bays[bay.id] = {}


func set_supply_types(types: Array) -> void:
	_types.clear()
	for t in types:
		_types[t.id] = t


## Cargo space one unit of a supply takes (SupplyType.bulk, 1 if unknown).
func bulk_of(supply_id: StringName) -> float:
	var t = _types.get(supply_id)
	return t.bulk if t else 1.0


# --- totals (Inventory API) -----------------------------------------------------------------

func set_amount(supply_id: StringName, amount: int) -> void:
	amount = maxi(amount, 0)
	var current := get_amount(supply_id)
	if spec == null:
		super.set_amount(supply_id, amount)
		return
	if amount > current:
		var stowed := _stow(supply_id, amount - current, &"")
		if stowed < amount - current:
			overflowed.emit(supply_id, amount - current - stowed)
		amount = current + stowed
	elif amount < current:
		_unstow(supply_id, current - amount)
	if amount != current or not _amounts.has(supply_id):
		super.set_amount(supply_id, amount)


func from_dict(data: Dictionary) -> void:
	for bay_id in _bays:
		_bays[bay_id] = {}
	super.from_dict(data)


# --- bays -------------------------------------------------------------------------------------

## { supply id -> amount } in one bay.
func bay_contents(bay_id: StringName) -> Dictionary:
	return _bays.get(bay_id, {}).duplicate()


## Space used in a bay, in cargo space units.
func bay_used(bay_id: StringName) -> float:
	var used := 0.0
	var contents: Dictionary = _bays.get(bay_id, {})
	for supply_id in contents:
		used += contents[supply_id] * bulk_of(supply_id)
	return used


func bay_free(bay_id: StringName) -> float:
	var bay := spec.get_bay(bay_id) if spec else null
	return maxf(bay.capacity - bay_used(bay_id), 0.0) if bay else 0.0


## How many more units of a supply fit across every bay that takes it.
func space_for(supply_id: StringName) -> int:
	if spec == null or not spec.enforce_capacity:
		return 1 << 30
	var units := 0
	for bay in spec.bays:
		if bay.accepts_supply(supply_id):
			units += int(floor(bay_free(bay.id) / bulk_of(supply_id) + 0.0001))
	return units


## True if every supply in [param lot] ({ supply id -> amount }) fits at once.
func fits(lot: Dictionary) -> bool:
	return lot_overflow(lot).is_empty()


## What would be turned away if [param lot] were loaded: { supply id -> amount }.
## Simulates on a copy, so supplies that share general bays are counted together.
func lot_overflow(lot: Dictionary) -> Dictionary:
	var trial := RoverCargo.new(spec, _types.values())
	trial.from_dict(to_dict())
	return trial.stow_lot(lot)


## Loads a lot (e.g. a won bid). [param preferred_bay] is tried first if it accepts the supply.
## Returns what didn't fit: { supply id -> amount } (empty when everything was stowed).
func stow_lot(lot: Dictionary, preferred_bay: StringName = &"") -> Dictionary:
	var leftover := {}
	for key in lot:
		var supply_id := StringName(key)
		var want := int(lot[key])
		var stowed := _stow(supply_id, want, preferred_bay)
		if stowed > 0:
			super.set_amount(supply_id, get_amount(supply_id) + stowed)
		if stowed < want:
			leftover[supply_id] = want - stowed
	return leftover


## Value of [param lot] at SupplyType.price (for bids). Pass {} for the whole cargo.
func value_of(lot: Dictionary = {}) -> float:
	var source := lot if not lot.is_empty() else to_dict()
	var total := 0.0
	for key in source:
		var t = _types.get(StringName(key))
		total += (t.price if t else 0.0) * int(source[key])
	return total


# --- internals --------------------------------------------------------------------------------

## Puts up to [param amount] units into bays (preferred first, then fill order). Returns how many
## went in. Doesn't touch the totals.
func _stow(supply_id: StringName, amount: int, preferred_bay: StringName) -> int:
	var left := amount
	var order := spec.bays_in_fill_order()
	var preferred := spec.get_bay(preferred_bay)
	if preferred:
		order.erase(preferred)
		order.push_front(preferred)
	var bulk := bulk_of(supply_id)
	for bay in order:
		if left <= 0:
			break
		if not bay.accepts_supply(supply_id):
			continue
		var room := left
		if spec.enforce_capacity:
			room = mini(left, int(floor(bay_free(bay.id) / bulk + 0.0001)))
		if room <= 0:
			continue
		var contents: Dictionary = _bays[bay.id]
		contents[supply_id] = contents.get(supply_id, 0) + room
		left -= room
		bay_changed.emit(bay.id)
	if not spec.enforce_capacity and left > 0:
		# nothing accepted it: keep the count anyway so totals stay right
		var fallback: CargoBay = order.back() if not order.is_empty() else null
		if fallback:
			_bays[fallback.id][supply_id] = _bays[fallback.id].get(supply_id, 0) + left
			left = 0
	return amount - left


## Takes [param amount] units out, emptying the last bays in fill order first (roof rack before
## the galley), so the proper bays stay stocked longest.
func _unstow(supply_id: StringName, amount: int) -> void:
	var left := amount
	var order := spec.bays_in_fill_order()
	order.reverse()
	for bay in order:
		if left <= 0:
			break
		var contents: Dictionary = _bays[bay.id]
		var have: int = contents.get(supply_id, 0)
		if have <= 0:
			continue
		var take := mini(have, left)
		contents[supply_id] = have - take
		if contents[supply_id] == 0:
			contents.erase(supply_id)
		left -= take
		bay_changed.emit(bay.id)
