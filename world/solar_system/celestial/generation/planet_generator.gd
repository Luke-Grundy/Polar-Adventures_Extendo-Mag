class_name PlanetGenerator
extends TypeGenerator
## Planets (Planets team): the shared diameter + orbit, plus a look (PlanetInfo.Look, which
## Deep-Fold pixel planet draws it) and rings. The home system's planets are preset from
## SolarSystemGen by StarSystemGenerator, so these rolls only apply to other systems.


func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	super.generate(body, ctx, index, count)
	var pt := body.type as PlanetType
	var looks: Array = pt.look_weights.keys() if pt else []
	var look: int = PlanetInfo.Look.BARREN
	if not looks.is_empty():
		look = looks[pick_weighted(looks.map(func(k): return pt.look_weights[k]), ctx.rng)]
	body.properties["look"] = look
	body.properties["has_ring"] = look == PlanetInfo.Look.GAS_GIANT and pt != null and ctx.rng.randf() < pt.ring_chance
