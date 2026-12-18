class_name StarGenerator
extends TypeGenerator
## Stars (Planets team): spectral class by weight ("spectral_class", "color" in properties),
## diameter in that class's slice of the StarType range (cool M dwarfs small, A stars big).
## A lone star sits at its system's centre (no orbit); StarSystemGenerator gives binary stars
## their orbits round the barycentre.


func generate(body: Body, ctx: GenerationContext, index: int = 0, count: int = 1) -> void:
	var st := body.type as StarType
	var cls := 0
	if st and not st.spectral_classes.is_empty():
		cls = pick_weighted(Array(st.class_weights), ctx.rng)
		cls = clampi(cls, 0, st.spectral_classes.size() - 1)
		body.properties["spectral_class"] = st.spectral_classes[cls]
		if cls < st.class_colors.size():
			body.properties["color"] = st.class_colors[cls]
	var classes := st.spectral_classes.size() if st else 1
	# this class's slice of the range, log scale
	var lo := log(maxf(1.0, body.type.diameter_km_min))
	var hi := log(maxf(1.0, body.type.diameter_km_max))
	var a := lerpf(lo, hi, float(cls) / classes)
	var b := lerpf(lo, hi, float(cls + 1) / classes)
	body.diameter_km = exp(ctx.rng.randf_range(a, b))
	if body.display_name == "":
		var system_name := ctx.parent.display_name if ctx.parent else make_name(body, ctx, index)
		body.display_name = system_name if count <= 1 and index == 0 else "%s %s" % [system_name, "ABCDEFGH"[index % 8]]
	body.orbit = null
