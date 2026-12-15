extends SceneTree
## Renders the five Arctic locations (build_locations.py) through a game-like pixel camera:
## map icons for the repo and review shots for the handoff checklist.
##
##   xvfb-run -a godot --path . --rendering-driver vulkan -s tools/character-pipeline/render_locations.gd
##
## Icons:  assets/sprites/icons/<icon>_32.png and <icon>_16.png. Isometric (pitch 30, yaw 45, the
##         game camera), transparent, snapped to the palette, 1 px void outline.
## Shots:  $SHOTS_DIR (default user://location_shots/): each location at 640x360 next to the
##         76 px Scientist, plus a game-scale (1 m = 48 px) close-up, saved 2x nearest.

const ICONS := ["station", "dome_habitat", "depot_outbuilding", "frozen_lake", "landing_site"]
const ICON_DIR := "res://assets/sprites/icons/"
const PROPS := "res://assets/models/props/"
const PITCH := -30.0
const YAW := 45.0
const PX_PER_M := 48.0
## Icon framing where fitting the whole model would shrink the hero shape (guy wires, tracks
## and guide poles reach far out): icon -> [look-at point, ortho size in metres].
const ICON_FRAME := {
	"dome_habitat": [Vector3(3.0, 3.0, 1.0), 19.0],
	"depot_outbuilding": [Vector3(2.5, 2.0, 0.0), 24.0],
}

var _palette: Array[Color] = []


func _initialize() -> void:
	for c in (ArtPalette as Script).get_script_constant_map().values():
		if c is Color:
			_palette.append(c)
	call_deferred("_go")


func _go() -> void:
	var shots := OS.get_environment("SHOTS_DIR") if OS.has_environment("SHOTS_DIR") else ProjectSettings.globalize_path("user://location_shots/")
	DirAccess.make_dir_recursive_absolute(shots)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ICON_DIR))
	for icon in ICONS:
		for px in [32, 16]:
			var img := await _render(icon, Vector2i(px, px), true, 0.0, false)
			_outline(_snap(img)).save_png(ProjectSettings.globalize_path(ICON_DIR + "%s_%d.png" % [icon, px]))
		var wide := await _render(icon, Vector2i(640, 360), false, 0.0, true)
		_save2x(wide, shots.path_join(icon + "_wide.png"))
		var close := await _render(icon, Vector2i(640, 360), false, 360.0 / PX_PER_M, true)
		_save2x(close, shots.path_join(icon + "_game_scale.png"))
		print("rendered ", icon)
	quit()


## One frame of `icon` in its own world. ortho_size 0 = fit the model's bounds.
func _render(icon: String, size: Vector2i, transparent: bool, ortho_size: float, with_crew: bool) -> Image:
	var vp := SubViewport.new()
	vp.size = size
	vp.own_world_3d = true
	vp.transparent_bg = transparent
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var prop: Node3D = (load(PROPS + icon + ".tscn") as PackedScene).instantiate()
	vp.add_child(prop)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = ArtPalette.DUSK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = ArtPalette.POWDER
	env.environment.ambient_light_energy = 0.5
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -60, 0)     # low sun from the upper left of the view
	sun.shadow_enabled = true
	vp.add_child(sun)
	var aabb := _bounds(prop)
	if not transparent:
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(400, 400)
		ground.mesh = plane
		ground.material_override = PixelMaterials.toon(ArtPalette.RIME)
		ground.position.y = -0.02
		vp.add_child(ground)
	var focus := aabb.get_center()
	if transparent and ICON_FRAME.has(icon):
		focus = ICON_FRAME[icon][0]
		ortho_size = ICON_FRAME[icon][1]
	if with_crew:
		var crew := CrewModel.spawn("scientist")
		if crew:
			# stand the Scientist at the front-left corner of the model's footprint
			crew.position = Vector3(aabb.position.x - 1.0, 0, aabb.end.z + 1.0)
			vp.add_child(crew)
			if ortho_size > 0.0:
				focus = crew.position.lerp(aabb.get_center(), 0.5)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(PITCH, YAW, 0)
	cam.size = ortho_size if ortho_size > 0.0 else _fit(aabb, size) * (1.12 if transparent else 1.0)
	cam.position = focus + cam.basis.z * 200.0
	cam.far = 1000.0
	vp.add_child(cam)
	if not transparent:
		var outline := MeshInstance3D.new()
		outline.mesh = QuadMesh.new()
		outline.material_override = PixelMaterials.outline()
		outline.extra_cull_margin = 16384.0
		outline.position = Vector3(0, 0, -1)
		cam.add_child(outline)
	for i in 8:
		await process_frame
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img


func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	out.position.y = maxf(out.position.y, -0.5)     # ignore footings below ground
	out.size.y = maxf(out.size.y, 0.5)
	return out


## Ortho size (vertical metres) that fits the bounds' 8 corners seen from the camera angle.
func _fit(aabb: AABB, size: Vector2i) -> float:
	var basis := Basis.from_euler(Vector3(deg_to_rad(PITCH), deg_to_rad(YAW), 0))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in 8:
		var p := basis.inverse() * aabb.get_endpoint(i)
		lo = lo.min(Vector2(p.x, p.y))
		hi = hi.max(Vector2(p.x, p.y))
	var span := hi - lo
	var aspect := float(size.x) / size.y
	return maxf(span.y, span.x / aspect) * 1.04


## Every opaque pixel to its nearest palette colour; alpha to 0 or 1.
func _snap(img: Image) -> Image:
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var best := _palette[0]
			var d := INF
			for p in _palette:
				var e := (Vector3(p.r, p.g, p.b) - Vector3(c.r, c.g, c.b)).length_squared()
				if e < d:
					d = e
					best = p
			img.set_pixel(x, y, best)
	return img


## 1 px outline in the palette's darkest colour round the opaque shape.
func _outline(img: Image) -> Image:
	var src := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and src.get_pixelv(q).a > 0.5:
					img.set_pixel(x, y, ArtPalette.VOID)
					break
	return img


func _save2x(img: Image, path: String) -> void:
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
