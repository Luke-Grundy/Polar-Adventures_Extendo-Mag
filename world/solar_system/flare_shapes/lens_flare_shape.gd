class_name LensFlareShape
extends Resource
## One sun lens flare shape (Planets team), drawn by LensFlareDraw on top of the star's glow and
## ghosts. Every shape is built from the same parts: rays (spikes out of the star), an optional
## halo ring (whole or broken into arcs), detached dashes further out, and small sparkle stars
## around the sun. The nine presets in this folder copy Luke's reference sheet; duplicate one
## (.tres) and change the numbers to make a new shape. Lengths are in star diameters, so a shape
## keeps its proportions at any star size.

@export var display_name := "Shape"

@export_group("Rays")
## Spikes out of the star, evenly spaced round it. 0 = no rays.
@export_range(0, 24) var ray_count := 4
## Length of the long rays, in star diameters.
@export var ray_length := 2.5
## Every second ray is this fraction of ray_length (1 = all equal; 0.4 gives long/short stars).
@export_range(0.0, 1.0) var alt_ray_length := 1.0
## Turns the whole ray set (degrees). 0 puts the first ray pointing right; 45 makes an X.
@export_range(-180.0, 180.0) var ray_angle := 0.0
## Random length change per ray (0..1), for ragged starbursts. Fixed per shape, not per frame.
@export_range(0.0, 1.0) var ray_jitter := 0.0
## Rays are this many pixels wide at the star (1 = thin line; 3 = thick core tapering to 1).
@export_range(1, 4) var ray_width := 1
## Brightness of the rays at the star (fades to nothing at the tip).
@export_range(0.0, 1.0) var ray_brightness := 0.7
## Keep the original thin horizontal streak too.
@export var keep_streak := false

@export_group("Ring")
## Halo ring radius in star diameters. 0 = no ring.
@export var ring_radius := 0.0
## Break the ring into this many arcs (0 = a whole circle).
@export_range(0, 12) var ring_arcs := 0
## Each arc covers this fraction of its share of the circle (the rest is gap).
@export_range(0.1, 1.0) var ring_arc_fill := 0.6
@export_range(0.0, 1.0) var ring_brightness := 0.3
## A second, smaller ring (fraction of ring_radius). 0 = none.
@export_range(0.0, 1.0) var inner_ring := 0.0

@export_group("Dashes and sparkles")
## Short ray pieces floating further out, between the rays.
@export_range(0, 12) var dash_count := 0
## Where the dashes sit, in star diameters from the centre, and how long they are.
@export var dash_distance := 2.5
@export var dash_length := 0.8
## Tiny 4-point stars scattered round the sun.
@export_range(0, 12) var sparkle_count := 0
## How far out the sparkles sit, in star diameters (they spread between half this and this).
@export var sparkle_distance := 2.2
## Size of each sparkle's arms in pixels.
@export_range(1, 6) var sparkle_size := 2

@export_group("Motion")
## Slow spin of rays, dashes and ring arcs (degrees per second). 0 = still.
@export var spin_speed := 0.0
## How much ray length flickers (0..1). Stepped at LensFlareDraw.redraw_fps so pixels stay crisp.
@export_range(0.0, 1.0) var twinkle := 0.0
## Point the first ray along the star -> screen centre line, like a real lens, so the shape
## turns as the camera moves (spin is added on top).
@export var align_to_centre := false

@export_group("Colour")
## Multiplied with the flare colour (white = the sun's flare colour unchanged).
@export var tint := Color.WHITE
## Give each ray a slightly different hue, like the coloured ghosts.
@export var prismatic := false
