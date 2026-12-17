class_name TypeGenerator
extends Resource
## Fills in one new Body from its Type (Planets team). This base class IS the shared generator
## used by every type without its own (moons, asteroids): name, diameter from the type range,
## and an orbit from the parent type's child distances. Specialised generators (StarGenerator,
## PlanetGenerator, GalaxyGenerator, BlackHoleGenerator, StarSystemGenerator) extend it and
## override only what differs.
##
## Generators are shared resources: never store per-body state on them. Everything per body
## comes from the GenerationContext and goes onto the Body.
##
## BodyGenerator calls, for each new body:
##   generate(body, ctx)                 roll this body's own values
##   make_children(body, ctx, gen) -> bool   true = handled its children itself, else rules run
##   after_children(body, ctx)           tidy up once the children exist (e.g. binary groups)

const SYLLABLES := ["ka", "ri", "mo", "ve", "ta", "lu", "sor", "vex", "dra", "nim", "os", "pel",
		"qua", "thi", "zan", "bri", "cor", "mir", "ul", "yen"]


## Roll this body's values. [param index] / [param count]: its place among the siblings made
## by the same rule (used to spread orbits).
func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	if body.display_name == "":
		body.display_name = make_name(body, ctx, index)
	if body.type.is_physical():
		body.diameter_km = roll_diameter(body.type, ctx)
	body.orbit = make_orbit(body, ctx, index, count)


func make_children(_body: Body, _ctx: GenerationContext, _gen: BodyGenerator) -> bool:
	return false


func after_children(_body: Body, _ctx: GenerationContext) -> void:
	pass


## Diameter inside the type range, capped by max_parent_fraction of the parent.
func roll_diameter(type: BodyType, ctx: GenerationContext) -> float:
	var lo := type.diameter_km_min
	var hi := maxf(lo, type.diameter_km_max)
	if type.max_parent_fraction > 0.0 and ctx.parent and ctx.parent.has_diameter():
		hi = minf(hi, ctx.parent.diameter_km * type.max_parent_fraction)
		lo = minf(lo, hi)
	# log-uniform: small bodies are more common than big ones
	if lo > 0.0:
		return exp(ctx.rng.randf_range(log(lo), log(hi)))
	return ctx.rng.randf_range(lo, hi)


## A new Orbit round the parent, or null when this type does not orbit (or there is no parent).
func make_orbit(body: Body, ctx: GenerationContext, index: int, count: int) -> Orbit:
	if ctx.parent == null or ctx.parent.type == null:
		return null
	var own := body.type.orbital_or_default()
	var host := ctx.parent.type.orbital_or_default()
	if not own.can_orbit or not host.can_be_orbited:
		return null
	var orbit := Orbit.new()
	orbit.model = own.model
	# spread siblings over the host's child range on a log scale, with a little jitter
	var span := host.child_axis
	var t := (float(index) + ctx.rng.randf_range(0.25, 0.75)) / maxf(1.0, count)
	var axis := span.x * pow(maxf(span.y, span.x) / maxf(span.x, 1e-9), t)
	var unit_km := 1.0
	if host.child_axis_unit == OrbitalCapabilities.AxisUnit.PARENT_RADII:
		unit_km = ctx.parent.diameter_km * 0.5
	orbit.semi_major_axis_km = axis * unit_km
	orbit.period_s = host.child_period(axis)
	orbit.eccentricity = ctx.rng.randf_range(own.eccentricity.x, own.eccentricity.y)
	orbit.inclination_deg = ctx.rng.randf_range(own.inclination_deg.x, own.inclination_deg.y)
	orbit.ascending_node_deg = ctx.rng.randf_range(-180.0, 180.0)
	orbit.periapsis_deg = ctx.rng.randf_range(-180.0, 180.0)
	orbit.phase = ctx.rng.randf() * TAU
	return orbit


## Syllable name for top-level bodies, "<parent> <roman>" for children of named physical bodies.
func make_name(body: Body, ctx: GenerationContext, index: int) -> String:
	if ctx.parent and ctx.parent.is_physical():
		return "%s %s" % [ctx.parent.display_name, roman(index + 1)]
	var n := ""
	for i in ctx.rng.randi_range(2, 3):
		n += SYLLABLES[ctx.rng.randi() % SYLLABLES.size()]
	return n.capitalize()


static func roman(n: int) -> String:
	var vals := [10, 9, 5, 4, 1]
	var syms := ["X", "IX", "V", "IV", "I"]
	var out := ""
	for i in vals.size():
		while n >= vals[i]:
			out += syms[i]
			n -= vals[i]
	return out


## Index into [param weights] picked by weight.
static func pick_weighted(weights: Array, rng: RandomNumberGenerator) -> int:
	var total := 0
	for w in weights:
		total += maxi(0, int(w))
	if total <= 0:
		return 0
	var roll := rng.randi_range(1, total)
	for i in weights.size():
		roll -= maxi(0, int(weights[i]))
		if roll <= 0:
			return i
	return weights.size() - 1
