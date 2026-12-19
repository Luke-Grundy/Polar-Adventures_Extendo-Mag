class_name OrbitPathRenderer
extends Node3D
## Every orbit in the scope as real 3D geometry (Planets team, #165): one MeshInstance3D per
## orbiting Body ("Orbit_<id>"), built once by OrbitPathBuilder and cached. The mesh is centred
## on the orbit's reference point (the star, or a moon's planet) and only that centre moves each
## frame, so moving bodies never rebuild their paths. A path is rebuilt only when its key
## changes: layout, scale profile, style, spacing or samples. The orbit is never billboarded.

const SHADER := preload("res://world/solar_system/celestial_render/shaders/orbit_path.gdshader")

var _paths := {}   # Body -> MeshInstance3D
var _keys := {}    # Body -> String (what the cached mesh was built from)
## How many meshes were built since the last clear (tests check the cache works).
var builds := 0


## Makes sure every orbiting body in [param bodies] ([Body, parent, depth] triples) has its
## path, building only those whose key changed. Removes paths of bodies no longer listed.
func sync(bodies: Array, space: RenderSpace) -> void:
	var ctx := space.context
	var seen := {}
	for entry in bodies:
		var body: Body = entry[0]
		var parent: Body = entry[1]
		var depth: int = entry[2]
		seen[body] = true
		var key := "%d|%s|%d|%.3f|%d" % [ctx.layout, space.profile.resource_path, ctx.orbit_style,
				ctx.orbit_dot_spacing, ctx.orbit_samples]
		if _keys.get(body, "") == key:
			continue
		_keys[body] = key
		var mi: MeshInstance3D = _paths.get(body)
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = "Orbit_" + String(body.id).replace("/", "_")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := ShaderMaterial.new()
			mat.shader = SHADER
			mi.material_override = mat
			add_child(mi)
			_paths[body] = mi
		var pts := space.orbit_points(body, parent, depth, ctx.orbit_samples)
		mi.mesh = OrbitPathBuilder.build(pts, ctx.orbit_style, ctx.orbit_dot_spacing)
		builds += 1
		var mat := mi.material_override as ShaderMaterial
		var col := ctx.orbit_color
		if depth > 0:
			col.a *= ctx.moon_orbit_alpha
		mat.set_shader_parameter("line_color", col)
		mat.set_shader_parameter("far_alpha", ctx.orbit_far_alpha)
	for body in _paths.keys():
		if not seen.has(body):
			_paths[body].queue_free()
			_paths.erase(body)
			_keys.erase(body)


## Moves each path to its reference point and tells it where its body is (for the fade).
## [param centres] / [param offsets]: Body -> Vector3 in the display plane (view units).
func place(centres: Dictionary, offsets: Dictionary) -> void:
	for body in _paths:
		var mi: MeshInstance3D = _paths[body]
		mi.position = centres.get(body, Vector3.ZERO)
		(mi.material_override as ShaderMaterial).set_shader_parameter("body_offset", offsets.get(body, Vector3.ZERO))


func path_for(body: Body) -> MeshInstance3D:
	return _paths.get(body)


func clear() -> void:
	for body in _paths:
		_paths[body].queue_free()
	_paths.clear()
	_keys.clear()
	builds = 0


## Forces every path to rebuild next sync (after editing a custom profile's curves).
func invalidate() -> void:
	_keys.clear()
