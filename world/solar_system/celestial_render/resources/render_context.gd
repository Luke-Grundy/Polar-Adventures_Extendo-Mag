class_name RenderContext
extends Resource
## How one screen presents a celestial Body tree (Planets team, 3D celestial renderer, #165).
## Presentation only: nothing here is ever written back to a Body or its Orbit, so the same
## tree can be shown by several contexts at once (wall screen, exploration view, ...).
##
##   var ctx: RenderContext = load(".../celestial_render/data/system_display.tres")
##   renderer.show_system(system_body, ctx)
##
## Add new enum values at the end: saved .tres files store the number.

## What the context is for. Only SYSTEM_DISPLAY is built so far (Stages 1-2).
enum Purpose { SYSTEM_DISPLAY, EXPLORATION, PLANET_APPROACH }
## How orbits are laid out on screen. INCLINED = the real tilts from the data. FLAT = every orbit
## folded into its parent's plane. Either way the whole display plane can be turned (plane_turn_deg).
enum Layout { INCLINED, FLAT }
## How km become view units. APPARENT_SIZE = the current wall screen numbers exactly
## (ScaleLevel system.tres). COMPRESSED = closer orbits and more even planet sizes, moons pushed
## clear of their planet. CUSTOM = custom_profile below.
enum ScaleMode { APPARENT_SIZE, COMPRESSED, CUSTOM }
## STATIC_PRESENTATION = bodies held at presentation_time. INTERACTIVE_SIMULATION = time runs.
enum Simulation { STATIC_PRESENTATION, INTERACTIVE_SIMULATION }
## How body sprites turn. CAMERA_FACING = always square to the camera. ORBIT_PLANE_ALIGNED =
## stand upright on the display plane and turn round its normal. FIXED_ORIENTATION = never turn.
enum Billboard { CAMERA_FACING, ORBIT_PLANE_ALIGNED, FIXED_ORIENTATION }
## Orbit line looks (OrbitPathRenderer).
enum OrbitStyle { SOLID, DOTTED, DASHED, HIDDEN }

const APPARENT_PROFILE := "res://world/solar_system/celestial_render/data/scale_apparent.tres"
const COMPRESSED_PROFILE := "res://world/solar_system/celestial_render/data/scale_compressed.tres"

@export var purpose: Purpose = Purpose.SYSTEM_DISPLAY

@export_group("Scope")
## The Body shown at the centre (its children around it). Empty = the tree's root.
@export var scope_id: StringName = &""
## How many levels under the scope are drawn (1 = planets only, 2 = planets and moons).
@export_range(1, 4) var scope_depth := 2

@export_group("Layout")
@export var layout: Layout = Layout.INCLINED
## Turns the whole display plane (degrees, x then y then z), e.g. to stand the system up on a
## hologram table. The orbits are not changed, only the frame they are drawn in.
@export var plane_turn_deg := Vector3.ZERO

@export_group("Scale")
@export var scale_mode: ScaleMode = ScaleMode.APPARENT_SIZE
## Used when scale_mode is CUSTOM.
@export var custom_profile: RenderScaleProfile

@export_group("Time")
@export var simulation: Simulation = Simulation.INTERACTIVE_SIMULATION
## The time shown in STATIC_PRESENTATION, and where INTERACTIVE_SIMULATION starts (sim seconds).
@export var presentation_time := 0.0
## Simulation seconds per real second (1 = the periods stored in the data).
@export_range(0.0, 8.0) var time_scale := 1.0

@export_group("Bodies")
@export var billboard: Billboard = Billboard.CAMERA_FACING
## Bodies are redrawn at their true on-screen size (focal * units / distance), never scaled,
## so every texel is one screen pixel. They never draw smaller than this (px).
@export_range(1, 16) var min_body_px := 2
## Turn real sun lighting (phases) off to light every planet side-on like the classic look.
@export var real_sun_light := true

@export_group("Orbits")
@export var orbit_style: OrbitStyle = OrbitStyle.DOTTED
@export var orbit_color := Color(0.62, 0.8, 1.0, 0.7)
## Moon orbits are this much fainter than planet orbits (0..1).
@export_range(0.0, 1.0) var moon_orbit_alpha := 0.45
## Space between dots / dash period along an orbit (view units).
@export var orbit_dot_spacing := 5.0
## Points per orbit before resampling (higher = smoother big orbits).
@export_range(32, 1024) var orbit_samples := 256
## Orbits fade with their angle from their body: full at the body, this much on the far side.
@export_range(0.0, 1.0) var orbit_far_alpha := 0.25


## The scale profile in use for [member scale_mode].
func scale_profile() -> RenderScaleProfile:
	match scale_mode:
		ScaleMode.COMPRESSED:
			return load(COMPRESSED_PROFILE)
		ScaleMode.CUSTOM:
			if custom_profile:
				return custom_profile
	return load(APPARENT_PROFILE)


## The display plane's turn as a Basis (applied to the renderer's SystemPivot node).
func plane_basis() -> Basis:
	var r := plane_turn_deg * (PI / 180.0)
	return Basis.from_euler(r)
