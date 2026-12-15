class_name VisualTuning
extends RefCounted
## Every look number the player can tune from Settings > Visuals (Luke, Dec 15: "if there's a
## tuner available make it available in visuals, sorted into subcategories").
##
## TUNERS is the whole list: one entry per slider. Add a slider by adding an entry here; the
## settings screen builds its rows from this list and the feature picks the value up live.
##   group   subcategory heading on the Visuals tab
##   id      key saved in user://settings.cfg (Settings "visual_tuning")
##   target  what the number lives on:
##             &"lighting"    the shared PlanetLighting resource (planet_lighting.tres)
##             &"orbit_view"  each OrbitView (wall screen space camera)
##             &"globe"       each PlanetGlobe (Terra in 3D layers)
##             &"map_screen"  the wall screen (MapScreen)
##             &"starfield"   each Starfield (wall screen and main menu sky)
##   prop    the exported property on that target
##   min / max / step, and a tip: the description shown in the preview panel on hover
##   preview (optional) which live preview the panel shows; else the group's (SettingsScreen)
##
## Only values the player has moved are saved; everything else stays at the feature's own
## value (its .tres or Inspector value). A node opts in with VisualTuning.attach(self, target).

const TUNERS := [
	# --- lighting: the cheats that bend real sun light so planets stay readable ---
	{"group": "Lighting cheats", "id": "phase_floor", "label": "Backlit floor", "target": &"lighting",
		"prop": "phase_floor", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "Least light a planet keeps with the sun behind it (0 = real, black)"},
	{"group": "Lighting cheats", "id": "night_fill", "label": "Night fill", "target": &"lighting",
		"prop": "night_fill", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How much day colour Terra's night side keeps (0 = real, black)"},
	{"group": "Lighting cheats", "id": "backlit_shade", "label": "Backlit shade", "target": &"lighting",
		"prop": "backlit_shade", "min": 0.0, "max": 1.0, "step": 0.01,
		"tip": "How far backlit Pixel Planets darken towards night"},
	{"group": "Lighting cheats", "id": "home_min_z", "preview": &"orbit", "label": "Home front light", "target": &"lighting",
		"prop": "home_min_z", "min": -1.0, "max": 1.0, "step": 0.05,
		"tip": "Least front light on the home planet at the orbit lock (-1 = real)"},
	{"group": "Lighting cheats", "id": "planet_stage_min_z", "preview": &"planet", "label": "Close-up light", "target": &"lighting",
		"prop": "planet_stage_min_z", "min": -1.0, "max": 1.0, "step": 0.05,
		"tip": "Least front light on the planet close-up (region picking)"},
	# --- rim light and eclipse ---
	{"group": "Rim light & eclipse", "id": "rim_strength", "label": "Rim strength", "target": &"lighting",
		"prop": "rim_strength", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Light through a backlit planet's edge"},
	{"group": "Rim light & eclipse", "id": "rim_width_px", "label": "Rim width", "target": &"lighting",
		"prop": "rim_width_px", "min": 1, "max": 4, "step": 1, "tip": "Rim thickness in pixels"},
	{"group": "Rim light & eclipse", "id": "rim_start_deg", "label": "Rim starts at", "target": &"lighting",
		"prop": "rim_start_deg", "min": 90.0, "max": 180.0, "step": 1.0,
		"tip": "Sun angle behind the planet (degrees) where the rim begins"},
	{"group": "Rim light & eclipse", "id": "rim_levels", "label": "Rim steps", "target": &"lighting",
		"prop": "rim_levels", "min": 2, "max": 6, "step": 1, "tip": "Pixel-art banding steps in rim and corona"},
	{"group": "Rim light & eclipse", "id": "atmosphere_backlight", "label": "Air backlight", "target": &"lighting",
		"prop": "atmosphere_backlight", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Glow of Terra's atmosphere with the sun behind it"},
	{"group": "Rim light & eclipse", "id": "corona_px", "label": "Corona size", "target": &"lighting",
		"prop": "corona_px", "min": 0, "max": 12, "step": 1, "tip": "Sun glow round a planet in an eclipse (px)"},
	{"group": "Rim light & eclipse", "id": "corona_strength", "label": "Corona strength", "target": &"lighting",
		"prop": "corona_strength", "min": 0.0, "max": 1.0, "step": 0.05, "tip": "Brightness of the eclipse corona"},
	{"group": "Rim light & eclipse", "id": "flare_dim", "label": "Eclipse flare dim", "target": &"lighting",
		"prop": "flare_dim", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "How much the lens flare fades when a planet covers the sun"},
	# --- sun and lens flare ---
	{"group": "Sun & flare", "id": "flare_strength", "label": "Flare (orbit)", "target": &"orbit_view",
		"prop": "flare_strength", "min": 0.0, "max": 1.5, "step": 0.05, "tip": "Lens flare brightness at the orbit lock"},
	{"group": "Sun & flare", "id": "flare_overview_strength", "preview": &"system", "label": "Flare (system)", "target": &"orbit_view",
		"prop": "flare_overview_strength", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Lens flare brightness on the system view"},
	# --- stars ---
	{"group": "Stars", "id": "star_density_scale", "label": "Star amount", "target": &"starfield",
		"prop": "star_density_scale", "min": 0.0, "max": 2.5, "step": 0.05, "tip": "x the style's bright stars"},
	{"group": "Stars", "id": "dust_density_scale", "label": "Dust amount", "target": &"starfield",
		"prop": "dust_density_scale", "min": 0.0, "max": 2.5, "step": 0.05, "tip": "x the style's dust specks"},
	{"group": "Stars", "id": "nebula_strength_scale", "label": "Nebula", "target": &"starfield",
		"prop": "nebula_strength_scale", "min": 0.0, "max": 2.0, "step": 0.05, "tip": "x the style's nebula band"},
	{"group": "Stars", "id": "spike_length_scale", "label": "Spike length", "target": &"starfield",
		"prop": "spike_length_scale", "min": 0.0, "max": 2.0, "step": 0.05, "tip": "x the style's star spikes"},
	{"group": "Stars", "id": "twinkle_share_scale", "label": "Twinklers", "target": &"starfield",
		"prop": "twinkle_share_scale", "min": 0.0, "max": 4.0, "step": 0.1, "tip": "x how many stars twinkle"},
	{"group": "Stars", "id": "twinkle_speed_scale", "label": "Twinkle speed", "target": &"starfield",
		"prop": "twinkle_speed_scale", "min": 0.0, "max": 4.0, "step": 0.1, "tip": "x how fast they twinkle"},
	{"group": "Stars", "id": "sky_focal_px", "label": "Star spread", "target": &"starfield",
		"prop": "sky_focal_px", "min": 120.0, "max": 800.0, "step": 10.0,
		"tip": "Sky lens: bigger spreads the stars further apart"},
	# --- orbits, paths and trail ---
	{"group": "Orbits & trail", "id": "time_scale", "preview": &"orbit", "label": "Orbit speed", "target": &"orbit_view",
		"prop": "time_scale", "min": 0.0, "max": 2.0, "step": 0.05, "tip": "How fast planets move at the orbit lock"},
	{"group": "Orbits & trail", "id": "overview_time_scale", "preview": &"system", "label": "Orbit speed (system)", "target": &"orbit_view",
		"prop": "overview_time_scale", "min": 0.0, "max": 4.0, "step": 0.1, "tip": "How fast planets move on the system view"},
	{"group": "Orbits & trail", "id": "other_orbit_alpha", "label": "Other orbits", "target": &"orbit_view",
		"prop": "other_orbit_alpha", "min": 0.0, "max": 1.0, "step": 0.05, "tip": "Opacity of the other planets' orbit dots"},
	{"group": "Orbits & trail", "id": "path_far_alpha", "label": "Far path fade", "target": &"orbit_view",
		"prop": "path_far_alpha", "min": 0.0, "max": 1.0, "step": 0.05, "tip": "Opacity of orbit dots on the far side"},
	{"group": "Orbits & trail", "id": "path_dot_spacing", "label": "Dot spacing", "target": &"orbit_view",
		"prop": "path_dot_spacing", "min": 2.0, "max": 14.0, "step": 0.5, "tip": "Gap between orbit dots"},
	{"group": "Orbits & trail", "id": "path_sun_clear", "label": "Sun clearance", "target": &"orbit_view",
		"prop": "path_sun_clear", "min": 0.5, "max": 4.0, "step": 0.1,
		"tip": "Orbit dots behind the sun vanish within this many sun radii"},
	{"group": "Orbits & trail", "id": "trail_max_px", "preview": &"orbit", "label": "Trail width", "target": &"orbit_view",
		"prop": "trail_max_px", "min": 1.0, "max": 16.0, "step": 0.5, "tip": "Widest the home planet's trail gets (px)"},
	{"group": "Orbits & trail", "id": "trail_sway", "preview": &"orbit", "label": "Trail sway", "target": &"orbit_view",
		"prop": "trail_sway", "min": 0.0, "max": 1.0, "step": 0.05, "tip": "How much the trail waves"},
	{"group": "Orbits & trail", "id": "path_lock_density", "preview": &"orbit", "label": "Dots at lock", "target": &"orbit_view",
		"prop": "path_lock_density", "min": 0.0, "max": 2.0, "step": 0.05, "tip": "Orbit dot density at the orbit lock"},
	# --- asteroid belt ---
	{"group": "Asteroid belt", "id": "belt_max_px", "label": "Rock size", "target": &"orbit_view",
		"prop": "belt_max_px", "min": 1, "max": 6, "step": 1, "tip": "Largest a belt rock draws (px)"},
	{"group": "Asteroid belt", "id": "belt_min_px", "label": "Rock cut-off", "target": &"orbit_view",
		"prop": "belt_min_px", "min": 0.05, "max": 1.0, "step": 0.05,
		"tip": "Rocks smaller than this on screen are not drawn"},
	# --- camera ---
	{"group": "Camera", "id": "lock_focal_px", "label": "Orbit lens", "target": &"orbit_view",
		"prop": "lock_focal_px", "min": 50.0, "max": 300.0, "step": 5.0, "tip": "Smaller = wider lens at the orbit lock"},
	{"group": "Camera", "id": "look_toward_star", "label": "Look at sun", "target": &"orbit_view",
		"prop": "look_toward_star", "min": 0.0, "max": 1.0, "step": 0.02,
		"tip": "Orbit lock aim: 0 = the home planet, 1 = the sun"},
	{"group": "Camera", "id": "overview_zoom", "preview": &"system", "label": "System zoom", "target": &"orbit_view",
		"prop": "overview_zoom", "min": 0.5, "max": 1.5, "step": 0.05, "tip": "Zoom of the system view"},
	{"group": "Camera", "id": "orbit_fly_in_seconds", "label": "Fly-in time", "target": &"map_screen",
		"prop": "orbit_fly_in_seconds", "min": 0.5, "max": 6.0, "step": 0.1, "tip": "System view to orbit lock (s)"},
	{"group": "Camera", "id": "planet_approach_seconds", "label": "Approach time", "target": &"map_screen",
		"prop": "planet_approach_seconds", "min": 0.5, "max": 6.0, "step": 0.1, "tip": "Orbit lock to planet close-up (s)"},
	# --- planet view and screen ---
	{"group": "Planet view", "id": "spin_speed", "preview": &"planet", "label": "Terra spin", "target": &"globe",
		"prop": "spin_speed", "min": 0.0, "max": 1.0, "step": 0.01, "tip": "How fast Terra turns (radians/s)"},
	{"group": "Planet view", "id": "grid_alpha", "label": "Lat/lon grid", "target": &"globe",
		"prop": "grid_alpha", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Terra's latitude/longitude grid (applies on the next stage)"},
	{"group": "Planet view", "id": "space_grid_opacity", "label": "Space grid", "target": &"map_screen",
		"prop": "space_grid_opacity", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Screen grid over the space views (applies on the next stage)"},
	{"group": "Planet view", "id": "map_grid_opacity", "preview": &"", "label": "Map grid", "target": &"map_screen",
		"prop": "map_grid_opacity", "min": 0.0, "max": 1.0, "step": 0.05,
		"tip": "Screen grid over the region and site maps (applies on the next stage)"},
]

## Script for each node target, to read the feature's own default value.
const TARGET_SCRIPTS := {
	&"orbit_view": "res://world/solar_system/orbit_view.gd",
	&"globe": "res://world/solar_system/globe/planet_globe.gd",
	&"map_screen": "res://ui/incident_report/map_screen.gd",
	&"starfield": "res://world/solar_system/starfield/starfield.gd",
}

## Live nodes that opted in (weak refs, so freed nodes simply drop out).
static var _attached: Array[WeakRef] = []
static var _defaults := {}
static var _lighting_orig := {}


## A node opts in: its tunable props take the player's values now and whenever they change.
## The node may define _on_visual_tuning() to rebuild anything that caches those values.
static func attach(node: Object, target: StringName) -> void:
	node.set_meta(&"visual_tuning_target", target)
	_attached.append(weakref(node))
	_apply_to(node, target)


## Re-applies every value (Settings calls this when "visual_tuning" changes or loads).
static func apply_all() -> void:
	_apply_lighting()
	var alive: Array[WeakRef] = []
	for ref in _attached:
		var node: Object = ref.get_ref()
		if node == null:
			continue
		alive.append(ref)
		_apply_to(node, node.get_meta(&"visual_tuning_target"))
	_attached = alive


## The feature's own value for a tuner (before the player moved it).
static func default_value(tuner: Dictionary) -> float:
	var id: String = tuner.id
	if _defaults.has(id):
		return _defaults[id]
	var value := 0.0
	if tuner.target == &"lighting":
		value = _lighting_orig.get(tuner.prop, PlanetLighting.shared().get(tuner.prop))
	else:
		var obj: Object = load(TARGET_SCRIPTS[tuner.target]).new()
		value = obj.get(tuner.prop)
		if obj is Node:
			obj.free()
	_defaults[id] = value
	return value


## The value in use: the player's saved value, else the default.
static func current_value(tuner: Dictionary) -> float:
	var saved := _saved()
	return saved.get(tuner.id, default_value(tuner))


static func _saved() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null(^"Settings") if tree else null
	return settings.get_value(&"visual_tuning") if settings else {}


static func _apply_lighting() -> void:
	var saved := _saved()
	var res := PlanetLighting.shared()
	for t in TUNERS:
		if t.target != &"lighting":
			continue
		if not _lighting_orig.has(t.prop):
			_lighting_orig[t.prop] = res.get(t.prop)
		res.set(t.prop, _cast(_lighting_orig[t.prop], saved.get(t.id, _lighting_orig[t.prop])))


static func _apply_to(node: Object, target: StringName) -> void:
	var saved := _saved()
	var orig: Dictionary = node.get_meta(&"visual_tuning_orig", {})
	for t in TUNERS:
		if t.target != target:
			continue
		if not orig.has(t.prop):
			orig[t.prop] = node.get(t.prop)
		node.set(t.prop, _cast(orig[t.prop], saved.get(t.id, orig[t.prop])))
	node.set_meta(&"visual_tuning_orig", orig)
	if node.has_method(&"_on_visual_tuning"):
		node.call(&"_on_visual_tuning")


## Keeps whole-number props whole (a slider gives floats).
static func _cast(like: Variant, value: Variant) -> Variant:
	return roundi(value) if typeof(like) == TYPE_INT else float(value)
