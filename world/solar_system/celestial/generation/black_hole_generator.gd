class_name BlackHoleGenerator
extends TypeGenerator
## Black holes (Planets team): mass by log-uniform roll in BlackHoleType.mass_solar, diameter =
## event horizon (2 x 2.95 km per solar mass), accretion disk by chance. Sits at its parent's
## centre (no orbit) when its parent is a galaxy; otherwise orbits like anything else.

const KM_PER_SOLAR_MASS := 5.9


func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	var bt := body.type as BlackHoleType
	var mass_range := bt.mass_solar if bt else Vector2(10.0, 10.0)
	var mass := exp(ctx.rng.randf_range(log(maxf(1.0, mass_range.x)), log(maxf(1.0, mass_range.y))))
	body.properties["mass_solar"] = mass
	body.properties["accretion_disk"] = bt != null and ctx.rng.randf() < bt.accretion_disk_chance
	body.diameter_km = mass * KM_PER_SOLAR_MASS
	if body.display_name == "":
		body.display_name = make_name(body, ctx, index) + " Abyss"
	var in_galaxy := ctx.parent != null and ctx.parent.type is GalaxyType
	body.orbit = null if in_galaxy else make_orbit(body, ctx, index, count)
