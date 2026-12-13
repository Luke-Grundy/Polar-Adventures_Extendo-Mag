extends Node
## Game-wide signals so departments' scenes don't need references to each other.

signal planet_selected(planet_id: StringName)
signal region_entered(region_id: StringName)
signal landmark_reached(landmark_id: StringName)
signal travel_event(text: String)
signal journey_finished(reached_goal: bool)
