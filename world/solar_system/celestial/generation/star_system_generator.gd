class_name StarSystemGenerator
extends TypeGenerator
## Star systems (Planets team).
##
## Home system (options "home" = true): built from SolarSystemGen.planets_for(seed, landable),
## so every existing seed keeps exactly the planets, sizes and orbits the wall screen shows
## today. Each PlanetInfo becomes a planet Body whose real km values are the inverse of the
## system ScaleLevel (so ScaleManager maps them straight back to today's px). Planets still
## grow moons from their own rules.
##
## Other systems: the type's rules (stars, planets, asteroids). Afterwards, two or more stars
## become an OrbitalGroup ("binary"): stars circle the barycentre, planets circle the whole
## group and are pushed outside circumbinary_min_factor x the separation.

## Types for the home system's star and planets.
@export var star_type: BodyType
@export var planet_type: BodyType
## The wall screen's system scale (data/scale/system.tres): converts SolarSystemGen's px back
## to km. Must be the same resource the ScaleManager uses for the "system" level.
@export var system_scale: ScaleLevel
## The home star's size on the system view (MapScreen.star_diameter), in view units.
@export var home_star_units: float = 48.0

const GROUP_ID := &"binary"


func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	super.generate(body, ctx, index, count)
	if ctx.parent == null and ctx.options.get("home", false):
		body.properties["home"] = true


func make_children(body: Body, ctx: GenerationContext, gen: BodyGenerator) -> bool:
	if not body.properties.get("home", false) or star_type == null or planet_type == null or system_scale == null:
		return false
	var star_km := system_scale.size_to_km(home_star_units, star_type.type_id)
	gen.add_child(body, star_type, ctx, 0, 1, func(b: Body) -> void:
		b.diameter_km = star_km
		b.display_name = body.display_name)
	var landable: PlanetInfo = ctx.options.get("landable", null)
	var planets := SolarSystemGen.planets_for(body.body_seed, landable)
	for i in planets.size():
		var p := planets[i]
		gen.add_child(body, planet_type, ctx, i, planets.size(), func(b: Body) -> void:
			b.display_name = p.display_name
			b.planet_info = p
			b.diameter_km = system_scale.size_to_km(p.size_px, planet_type.type_id)
			b.properties["look"] = p.look
			b.properties["has_ring"] = p.has_ring
			b.properties["landable"] = p.is_landable()
			var o := Orbit.new()
			o.model = Orbit.Model.CIRCULAR
			o.semi_major_axis_km = system_scale.distance_to_km(p.orbit_radius)
			o.period_s = p.orbit_period_s
			o.phase = p.orbit_phase
			b.orbit = o, p.id)
	return true


func after_children(body: Body, ctx: GenerationContext) -> void:
	var stars := body.children.filter(func(c: Body) -> bool: return c.type is StarType)
	if stars.size() < 2:
		return
	var sst := body.type as StarSystemType
	var sep_range := sst.binary_separation_km if sst else Vector2(2.0e7, 5.0e7)
	var sep := ctx.rng.randf_range(sep_range.x, sep_range.y)
	var host := body.type.orbital_or_default()
	var period := host.child_period(sep)
	var group := OrbitalGroup.new()
	group.id = GROUP_ID
	var total := 0.0
	for s in stars:
		total += maxf(1.0, s.diameter_km)
	var phase0 := ctx.rng.randf() * TAU
	for i in stars.size():
		var s: Body = stars[i]
		group.member_ids.append(s.id)
		var o := Orbit.new()
		o.model = Orbit.Model.CIRCULAR
		o.around = GROUP_ID
		# heavier (bigger) stars sit closer to the barycentre
		var share := 1.0 - maxf(1.0, s.diameter_km) / total if stars.size() == 2 else 0.5
		o.semi_major_axis_km = sep * share
		o.period_s = period
		o.phase = fposmod(phase0 + i * TAU / stars.size(), TAU)
		s.orbit = o
	body.orbital_groups.append(group)
	var min_axis := sep * (sst.circumbinary_min_factor if sst else 3.0)
	for c in body.children:
		if c.type is StarType or c.orbit == null:
			continue
		c.orbit.around = GROUP_ID
		if c.orbit.semi_major_axis_km < min_axis:
			var scale := (c.orbit.semi_major_axis_km + min_axis) / maxf(1.0, c.orbit.semi_major_axis_km)
			c.orbit.semi_major_axis_km *= scale
			c.orbit.period_s *= pow(scale, 1.5)
