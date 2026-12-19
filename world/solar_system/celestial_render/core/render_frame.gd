class_name RenderFrame
extends RefCounted
## What every BodyVisualHandler may need to know about the current frame (Planets team, #165):
## the camera's place and axes in world space, and where the star is. Filled by
## CelestialRenderer before it calls update_visual().

var context: RenderContext
var camera_position := Vector3.ZERO
var camera_right := Vector3.RIGHT
var camera_up := Vector3.UP
## The scope's central star in world space and on screen (radius in px). has_star = false when
## the scope has none (a planet's moon system, a galaxy).
var has_star := false
var star_world := Vector3.ZERO
var star_screen := Vector2.ZERO
var star_radius_px := 0.0
var star_depth := 0.0
## Settings > Visuals > Planets: classic side light, rim light on.
var classic_light := false
var rim_light := true
