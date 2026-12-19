class_name DebugLaunchConfig
extends Resource
## Everything the debug launcher needs to start one part of the game on its own: which part,
## the world seed, a stubbed run (crew role, season, cargo, start stop) and debug toggles.
##
## The launcher edits one of these and saves it to user://debug_launch.tres, so the menu opens
## with your last choices and F9 relaunches the same part. Open that file (or make a .tres of
## this type) in the Inspector to see every field.

## The parts of the game the launcher can start. Append new ones at the end (saved by number).
enum Target {
	FULL_GAME,     ## The normal flow from the incident report.
	WALL_SCREEN,   ## The control-room wall screen on its own: solar system to landing site.
	TRAIL,         ## The 3D trail, starting at a chosen stop.
	ROVER_CABIN,   ## The 3D trail held at the start stop with the Cabin camera.
	CAMERA_TEST,   ## The 3D trail held at the start stop: switch Micro / Macro with the camera key.
	DIAGNOSTICS,   ## The rover diagnostics (inventory) screen with the stubbed cargo.
	HUD_BENCH,     ## Trail HUD with no 3D world: events, field quiz, stop text, route choice, ending.
	CELESTIAL_3D,  ## The new 3D celestial renderer next to the classic wall screen (compare bench, #165).
}

## Starting cargo for the stubbed run.
enum Cargo {
	ROLE_START,  ## What the chosen crew role starts with (same as the real game).
	FULL,        ## Every bay filled, shared evenly between the supplies.
	LOW,         ## One of each supply, for testing shortages.
	EMPTY,       ## Nothing at all.
}

## Event chance while driving.
enum Events {
	NORMAL,    ## The region's event deck as designed.
	OFF,       ## No travel events.
	FREQUENT,  ## About one event every few km (see frequent_events_per_km).
}

@export var target: Target = Target.TRAIL

@export_group("World")
## The world seed as typed: a number or any word ("aurora"). Empty = keep the current seed.
@export var seed_text := ""

@export_group("Stub run")
## Region of the landable planet to play (RegionInfo.id). Empty or unknown = the first region.
@export var region_id: StringName = &""
## Crew role id (data/crew_roles). Empty = the first role.
@export var crew_role_id: StringName = &""
@export_enum("spring", "summer", "fall", "winter") var season := "spring"
@export var cargo: Cargo = Cargo.ROLE_START
## Stop the rover starts at (a landmark id on this seed's trail map). Empty or missing on this
## seed = the first landing site.
@export var start_landmark_id: StringName = &""

@export_group("Trail")
## Camera while driving and at stops (CameraRig.Mode: 0 Micro, 1 Macro, 2 Cabin).
@export_enum("Micro", "Macro", "Cabin") var camera := 1
## Rover speed in trail km per real second (the game's default is 30).
@export_range(1.0, 400.0) var km_per_second := 30.0
@export var events: Events = Events.NORMAL
## Chance per km when events are FREQUENT.
@export_range(0.0, 1.0) var frequent_events_per_km := 0.2
## Keep the rover parked at the start stop until you press F8.
@export var hold_at_start := false
## Open the stop panel straight away instead of waiting for the crew to walk out.
@export var skip_walk_out := false

@export_group("Debug")
## The F3 overlay (fps, stop, supplies). Note: debug mode also raises the event chance and only
## rolls crew events, the same as the assignment's DEBUG_MODE.
@export var debug_overlay := false
## Engine.time_scale while the part runs (1 = normal speed).
@export_range(0.1, 8.0) var time_scale := 1.0
