class_name Starfield
extends ColorRect
## The wall screen's star sky (Planets team): a shader (starfield.gdshader) that plants the stars
## in space, so they turn with the space camera as it flies from the system overview down to the
## orbit lock. A few stars twinkle. The look is a StarfieldStyle preset from this folder.
##
## Which preset: the player's Settings > Visuals > Stars (seed driven = each solar system rolls
## its own from the "starfield" stream, or a picked style), else the `style` export when
## follow_settings is off. Change look numbers in the preset .tres files, not here.
##
## The owner (MapScreen) calls set_camera() every frame with OrbitView.camera_basis(); with no
## camera the sky holds its last orientation (the PLANET stage keeps the lock's sky).

## The presets, in Settings order. Add a preset .tres here to list it.
enum Style { NEBULA_DRIFT, SPARSE_CLASSIC, DENSE_DUST, COLOURFUL_SPARKLE }
const STYLE_FILES := {
	Style.NEBULA_DRIFT: "res://world/solar_system/starfield/01_nebula_drift.tres",
	Style.SPARSE_CLASSIC: "res://world/solar_system/starfield/02_sparse_classic.tres",
	Style.DENSE_DUST: "res://world/solar_system/starfield/03_dense_dust.tres",
	Style.COLOURFUL_SPARKLE: "res://world/solar_system/starfield/04_colourful_sparkle.tres",
}
const SHADER := preload("res://world/solar_system/starfield/starfield.gdshader")

@export_group("Style")
## Follow Settings > Visuals > Stars. Off = use `style` below (handy when tuning in the editor).
@export var follow_settings := true
@export var style := Style.NEBULA_DRIFT:
	set(v):
		style = v
		_apply_style()
## A hand-made style that wins over the presets (leave empty to use them).
@export var style_custom: StarfieldStyle:
	set(v):
		style_custom = v
		_apply_style()

@export_group("Sky")
## The sky's own lens in px: bigger = stars spread further apart on screen. The stars only turn
## with the camera; they never zoom with its focal length.
@export_range(60.0, 1200.0) var sky_focal_px := 260.0
## Screen size of a bright-star cell (about one bright star per cell at density 1).
@export_range(6.0, 64.0) var cell_px := 28.0
## Screen size of a dust cell.
@export_range(3.0, 32.0) var dust_cell_px := 14.0
## Where the view's centre is (the camera's aim point on screen).
@export var screen_center := Vector2(200, 150)

@export_group("Player tuning")
## Multipliers on whichever style is showing (Settings > Visuals > Stars sliders; 1 = as the
## preset has it). Tune a preset itself in its .tres instead.
@export_range(0.0, 2.5) var star_density_scale := 1.0
@export_range(0.0, 2.5) var dust_density_scale := 1.0
@export_range(0.0, 2.0) var nebula_strength_scale := 1.0
@export_range(0.0, 2.0) var spike_length_scale := 1.0
@export_range(0.0, 4.0) var twinkle_share_scale := 1.0
@export_range(0.0, 4.0) var twinkle_speed_scale := 1.0

## Seed for this sky (star positions, nebula band, seeded style). Set with set_sky_seed().
var sky_seed := 0
var _seeded_style := Style.NEBULA_DRIFT
var _time := 0.0
var _mat: ShaderMaterial


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE


func _ready() -> void:
	_ensure_material()
	var settings := get_node_or_null("/root/Settings")
	if settings:
		settings.changed.connect(func(key: StringName):
			if key == &"starfield_mode" or key == &"starfield_style":
				_apply_style())
	VisualTuning.attach(self, &"starfield")
	_apply_style()


func _process(delta: float) -> void:
	_time += delta
	_mat.set_shader_parameter("time_s", _time)
	_mat.set_shader_parameter("view_size", size)


# --- public API ---------------------------------------------------------------------------------

## Seeds the sky from a solar system's seed: star positions and the seed-driven style.
func set_sky_seed(system_seed: int) -> void:
	var rng := Seeds.rng(system_seed, "starfield")
	sky_seed = rng.randi() & 0xffffff
	_seeded_style = rng.randi_range(0, Style.size() - 1) as Style
	_ensure_material()
	_mat.set_shader_parameter("sky_seed", float(sky_seed))
	_apply_style()


## Points the sky: the camera's right, up and forward (OrbitView.camera_basis() columns).
func set_camera(basis: Basis) -> void:
	_ensure_material()
	_mat.set_shader_parameter("cam_right", basis.x)
	_mat.set_shader_parameter("cam_up", basis.y)
	_mat.set_shader_parameter("cam_forward", basis.z)


## The preset in use now (Settings choice, the seeded one, or the export).
func current_style() -> Style:
	var settings := get_node_or_null(^"/root/Settings") if is_inside_tree() else null
	if follow_settings and settings:
		if settings.get_value(&"starfield_mode") == 1:   # Settings.StarfieldMode.PICK
			return clampi(settings.get_value(&"starfield_style"), 0, Style.size() - 1) as Style
		return _seeded_style
	return style


## The StarfieldStyle resource in use.
func style_resource() -> StarfieldStyle:
	if style_custom:
		return style_custom
	return load(STYLE_FILES[current_style()])


## Display names of the presets, in Style order (for the Settings list).
static func style_names() -> PackedStringArray:
	var out := PackedStringArray()
	for s in STYLE_FILES:
		out.append((load(STYLE_FILES[s]) as StarfieldStyle).display_name)
	return out


# --- internals ----------------------------------------------------------------------------------

func _ensure_material() -> void:
	if _mat:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat


## VisualTuning calls this after setting the player's slider values.
func _on_visual_tuning() -> void:
	_apply_style()


func _apply_style() -> void:
	if not is_inside_tree() and _mat == null:
		return
	_ensure_material()
	var st := style_resource()
	st.apply_to(_mat)
	# player tuning multipliers on top of the preset
	_mat.set_shader_parameter("star_density", clampf(st.star_density * star_density_scale, 0.0, 1.0))
	_mat.set_shader_parameter("dust_density", clampf(st.dust_density * dust_density_scale, 0.0, 1.0))
	_mat.set_shader_parameter("nebula_strength", clampf(st.nebula_strength * nebula_strength_scale, 0.0, 1.0))
	_mat.set_shader_parameter("spike_length", roundi(st.spike_length * spike_length_scale))
	_mat.set_shader_parameter("twinkle_share", clampf(st.twinkle_share * twinkle_share_scale, 0.0, 1.0))
	_mat.set_shader_parameter("twinkle_speed", st.twinkle_speed * twinkle_speed_scale)
	_mat.set_shader_parameter("sky_focal_px", sky_focal_px)
	_mat.set_shader_parameter("cell_px", cell_px)
	_mat.set_shader_parameter("dust_cell_px", dust_cell_px)
	_mat.set_shader_parameter("screen_center", screen_center)
	_mat.set_shader_parameter("view_size", size)
