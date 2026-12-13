@tool
class_name SupplyType
extends Resource
## One kind of supply the crew can carry (food, water, fuel, oxygen, equipment).
## Owned by Systems. Art can set [member icon] and [member color] without touching code.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Store price per unit. The store/funds economy is parked for v1, but the value is kept.
@export var price: float = 0.0
## Crate colour used by placeholder art and UI (matches the five Level 1 supply crates).
@export var color: Color = Color.WHITE
@export var icon: Texture2D
## Cargo space one unit takes in the rover's bays (CargoBay.capacity is in the same units).
## Light, dense supplies (rations, water) are small; spare parts are bulky.
@export var bulk: float = 1.0
