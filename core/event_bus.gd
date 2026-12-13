extends Node
## Game-wide signals so departments' scenes don't need references to each other.
## They are emitted and connected from other scripts, so silence "unused_signal" here.
@warning_ignore_start("unused_signal")

signal planet_selected(planet_id: StringName)
signal region_entered(region_id: StringName)
signal landmark_reached(landmark_id: StringName)
signal travel_event(text: String)
signal journey_finished(reached_goal: bool)
## Supplies were turned away because the rover's bays that take them are full.
signal cargo_overflowed(supply_id: StringName, amount: int)
