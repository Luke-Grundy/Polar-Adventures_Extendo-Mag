class_name GalaxyGenerator
extends TypeGenerator
## Galaxies (Planets team): shape, arm count and radius ("shape", "arms", "radius_ly"), then
## after its children exist, every star system gets a FIXED orbit along the shape: spiral arms
## for spirals, a round cloud for ellipticals, a lopsided cloud for irregulars. A black hole
## child (if its optional rule fired) stays at the centre.

const KM_PER_LY := 9.4607e12


func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	var gt := body.type as GalaxyType
	var shape := pick_weighted(Array(gt.shape_weights), ctx.rng) if gt else 0
	body.properties["shape"] = shape
	body.properties["arms"] = ctx.rng.randi_range(gt.arm_count.x, gt.arm_count.y) if gt else 2
	body.properties["radius_ly"] = ctx.rng.randf_range(gt.radius_ly.x, gt.radius_ly.y) if gt else 30000.0
	if body.display_name == "":
		body.display_name = make_name(body, ctx, index) + " Galaxy"
	body.orbit = make_orbit(body, ctx, index, count) if ctx.parent else null


func after_children(body: Body, ctx: GenerationContext) -> void:
	var radius_km: float = body.properties["radius_ly"] * KM_PER_LY
	var arms: int = maxi(1, body.properties["arms"])
	var shape: int = body.properties["shape"]
	var systems := body.children.filter(func(c: Body) -> bool: return c.type is StarSystemType)
	for i in systems.size():
		var s: Body = systems[i]
		var o := Orbit.new()
		o.model = Orbit.Model.FIXED
		var r := sqrt(ctx.rng.randf()) * radius_km
		var angle := ctx.rng.randf() * TAU
		if shape == GalaxyType.Shape.SPIRAL or shape == GalaxyType.Shape.BARRED_SPIRAL:
			# on an arm: angle grows with radius (log spiral), a little scatter
			r = lerpf(0.1, 1.0, ctx.rng.randf()) * radius_km
			angle = (i % arms) * TAU / arms + 2.2 * log(r / radius_km + 1.0) * TAU / 2.0 + ctx.rng.randf_range(-0.25, 0.25)
		elif shape == GalaxyType.Shape.IRREGULAR:
			r *= ctx.rng.randf_range(0.3, 1.0)
		o.semi_major_axis_km = r
		o.phase = fposmod(angle, TAU)
		o.period_s = 0.0
		s.orbit = o
