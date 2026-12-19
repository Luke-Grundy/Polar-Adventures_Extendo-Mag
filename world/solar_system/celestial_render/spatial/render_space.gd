class_name RenderSpace
extends RefCounted
## Where and how big every Body is drawn for one RenderContext (Planets team, #165): the
## proposal's PositionCalculator + ScaleManager step for the 3D renderer. Built on the real
## pieces: PositionCalculator.local_offset for orbits, a ScaleLevel's curves for the squeeze,
## OrbitLayoutTransform for FLAT. Reads Bodies, never writes them.
##
##   var space := RenderSpace.new(context)
##   var spots := space.positions(scope_body, time)   # id -> Vector3 view units, scope at 0
##   var d := space.diameter(body)                    # view units
##
## Positions are squeezed per level of the tree, like ScaleManager.display_positions: a moon's
## offset from its planet goes through the satellite curve (plus the profile's clearance) and is
## added to the planet's squeezed spot, so moons stay round their planet whatever the squeeze.
## APPARENT_SIZE gives exactly ScaleManager's numbers (tested), so it matches the wall screen.

var context: RenderContext
var profile: RenderScaleProfile


func _init(p_context: RenderContext = null) -> void:
	set_context(p_context if p_context else RenderContext.new())


func set_context(p_context: RenderContext) -> void:
	context = p_context
	profile = context.scale_profile()


func diameter(body: Body) -> float:
	return profile.diameter_units(body)


## Every body under [param scope] (to context.scope_depth levels) at time [param t], in view
## units with the scope at the origin. Keys are Body ids.
func positions(scope: Body, t: float) -> Dictionary:
	var out := {}
	if scope == null:
		return out
	out[scope.id] = Vector3.ZERO
	_place(scope, Vector3.ZERO, t, 0, out)
	return out


## The display-unit offset of [param body] from its reference point at time [param t]
## (its parent's centre, or a barycentre). [param parent] = the Body that owns it.
func offset_of(body: Body, parent: Body, depth: int, t: float) -> Vector3:
	var km := OrbitLayoutTransform.offset(body.orbit, t, context.layout)
	return _squeeze(km, depth > 0, diameter(parent) * 0.5 if parent else 0.0)


## Points round [param body]'s whole orbit in view units, relative to its reference point.
## [param samples] points evenly in mean anomaly (closed loop: last joins first).
func orbit_points(body: Body, parent: Body, depth: int, samples: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var o := body.orbit
	if o == null or o.semi_major_axis_km <= 0.0 or o.model == Orbit.Model.FIXED or o.period_s <= 0.0:
		return pts
	var parent_r := diameter(parent) * 0.5 if parent else 0.0
	for i in samples:
		var t := OrbitLayoutTransform.time_at_anomaly(o, o.phase + TAU * i / samples)
		pts.append(_squeeze(OrbitLayoutTransform.offset(o, t, context.layout), depth > 0, parent_r))
	return pts


## Barycentre offset of [param group] (view units) at [param t].
func group_offset(group: OrbitalGroup, depth: int, t: float, parent: Body) -> Vector3:
	if group == null:
		return Vector3.ZERO
	var km := OrbitLayoutTransform.offset(group.barycentre_orbit, t, context.layout)
	return _squeeze(km, depth > 0, diameter(parent) * 0.5)


func _place(parent: Body, parent_units: Vector3, t: float, depth: int, out: Dictionary) -> void:
	if depth >= context.scope_depth:
		return
	var groups := {}
	for g in parent.orbital_groups:
		groups[g.id] = parent_units + group_offset(g, depth, t, parent)
	for c in parent.children:
		var base: Vector3 = parent_units
		if c.orbit and c.orbit.around != &"" and groups.has(c.orbit.around):
			base = groups[c.orbit.around]
		var spot := base + offset_of(c, parent, depth, t)
		out[c.id] = spot
		_place(c, spot, t, depth + 1, out)


## Keeps the direction of [param km_offset], maps its length through the profile.
func _squeeze(km_offset: Vector3, satellite: bool, parent_radius: float) -> Vector3:
	var d := km_offset.length()
	if d <= 0.0:
		return Vector3.ZERO
	return km_offset / d * profile.distance_units(d, satellite, parent_radius)
