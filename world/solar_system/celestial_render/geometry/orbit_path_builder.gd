class_name OrbitPathBuilder
extends RefCounted
## Turns an orbit's sampled points (RenderSpace.orbit_points) into line geometry for one style
## (Planets team, #165). Pure maths, no nodes: OrbitPathRenderer caches what this returns.


## A mesh for a closed loop through [param points] in [param style]. [param spacing] = gap
## between dots, or the dash period (view units). Null for HIDDEN or too few points.
static func build(points: PackedVector3Array, style: RenderContext.OrbitStyle, spacing: float) -> ArrayMesh:
	if style == RenderContext.OrbitStyle.HIDDEN or points.size() < 3:
		return null
	var verts := PackedVector3Array()
	var primitive := Mesh.PRIMITIVE_LINE_STRIP
	match style:
		RenderContext.OrbitStyle.SOLID:
			verts = points.duplicate()
			verts.append(points[0])
		RenderContext.OrbitStyle.DOTTED:
			primitive = Mesh.PRIMITIVE_POINTS
			verts = resample(points, spacing)
		RenderContext.OrbitStyle.DASHED:
			primitive = Mesh.PRIMITIVE_LINES
			var even := resample(points, spacing * 0.5)
			for i in range(0, even.size() - 1, 2):
				verts.append(even[i])
				verts.append(even[i + 1])
	if verts.size() < 2:
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(primitive, arrays)
	return mesh


## Points every [param spacing] units along the closed loop [param points] (same spacing on
## every orbit, like the wall screen's dots).
static func resample(points: PackedVector3Array, spacing: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := points.size()
	if n < 2 or spacing <= 0.0:
		return out
	var total := 0.0
	for i in n:
		total += points[i].distance_to(points[(i + 1) % n])
	var count := maxi(3, roundi(total / spacing))
	var step := total / count
	var seg := 0
	var seg_start := 0.0
	var seg_len := points[0].distance_to(points[1 % n])
	for k in count:
		var at := k * step
		while at > seg_start + seg_len and seg < n - 1:
			seg_start += seg_len
			seg += 1
			seg_len = points[seg].distance_to(points[(seg + 1) % n])
		var f := 0.0 if seg_len <= 0.0 else (at - seg_start) / seg_len
		out.append(points[seg].lerp(points[(seg + 1) % n], clampf(f, 0.0, 1.0)))
	return out
