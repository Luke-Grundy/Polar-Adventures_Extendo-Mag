@tool
class_name RoverSpec
extends Resource
## What a rover is: its cargo bays and its capabilities. The diagnostics screen reads this, the
## cargo uses its bays, and later systems (supply use, the bidding stage) read its rates.
## One .tres per rover model in data/rovers/.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String

@export_group("Cargo")
## The cabin's storage areas. Their slot positions on the blueprint live in the diagnostics scene
## (ui/rover_diagnostics/rover_diagnostics.tscn > Blueprint/Bays), matched by bay id.
@export var bays: Array[CargoBay] = []
## Off: the cargo never refuses anything (handy while balancing). On: full bays turn supplies away.
@export var enforce_capacity := true

@export_group("Drive")
@export var wheel_count := 8
@export var top_speed_kmh := 40.0
## Fuel used per km driven (units of the fuel supply).
@export var fuel_per_km := 0.12
@export var drivetrain := "8x8 electric hub motors, diesel range extender"

@export_group("Life support")
@export var crew_seats := 5
## Daily use per crew member, in supply units. Used to show days remaining.
@export var food_per_crew_day := 2.0
@export var water_per_crew_day := 1.5
@export var oxygen_per_crew_day := 0.2
@export var heater_kw := 6.0

@export_group("Power and comms")
@export var battery_kwh := 120.0
@export var radio_range_km := 60.0

@export_group("Seeded wear")
## Each run rolls the rover's condition from the run seed (RoverCondition.roll). The worst a part
## can start at, as a fraction (0.7 = 70%).
@export_range(0.0, 1.0) var worst_wheel := 0.72
@export_range(0.0, 1.0) var worst_hull := 0.8
@export_range(0.0, 1.0) var worst_battery := 0.75

@export_group("Wear in travel")
## Wheel condition lost per km driven (before each wheel's own wear rate). 0.0002 = 20% per 1000 km.
@export_range(0.0, 0.01, 0.00001) var wheel_wear_per_km := 0.0002
## Speed multiplier when the wheels average 0 (worn out). New wheels drive at full speed.
@export_range(0.1, 1.0) var worn_out_speed := 0.55
## A crew whose role can repair (CrewRole.field_repair > 0) patches the worst wheel once it
## drops below this.
@export_range(0.0, 1.0) var repair_below := 0.6
## Equipment used per field repair.
@export var repair_equipment_cost := 1
## How much one repair can restore before the role's skill (CrewRole.field_repair) scales it.
@export_range(0.0, 1.0) var repair_amount := 0.3


func get_bay(bay_id: StringName) -> CargoBay:
	for bay in bays:
		if bay.id == bay_id:
			return bay
	return null


## Bays in the order they fill: by fill_priority, then by list order.
func bays_in_fill_order() -> Array[CargoBay]:
	var ordered: Array[CargoBay] = bays.duplicate()
	var index := {}
	for i in bays.size():
		index[bays[i]] = i
	ordered.sort_custom(func(a, b):
		return a.fill_priority < b.fill_priority if a.fill_priority != b.fill_priority \
			else index[a] < index[b])
	return ordered
