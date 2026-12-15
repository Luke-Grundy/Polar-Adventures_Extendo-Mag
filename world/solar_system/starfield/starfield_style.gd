class_name StarfieldStyle
extends Resource
## One starfield look (Planets team), drawn by Starfield (starfield.gdshader) behind the wall
## screen's space views. Every style is built from the same three layers, back to front:
##   nebula - a faint dithered cloud band (0 strength = none)
##   dust   - tiny dim 1 px stars and small square specks
##   stars  - bright stars with 4-point spikes, a few of which twinkle
## The presets in this folder (01_..., 02_...) are the choices in Settings > Display > Stars.
## Duplicate one (.tres) and change the numbers to make a new look; add it to
## Starfield.STYLE_FILES to list it in Settings.
##
## Everything sits on a sky fixed in space: turn the camera and the stars turn with it. Densities
## are "chance a sky cell has one", and a cell is Starfield.cell_px screen pixels across.

@export var display_name := "Style"

@export_group("Sky")
## Colour behind everything (alpha lets the wall screen's backing and room show through).
@export var background := Color(0.0, 0.0, 0.0, 0.0)

@export_group("Nebula")
## How strong the cloud band is. 0 = no nebula.
@export_range(0.0, 1.0) var nebula_strength := 0.0
## Cloud colours: thin edges use nebula_color_a, thick middles blend to nebula_color_b.
@export var nebula_color_a := Color(0.07, 0.06, 0.13)
@export var nebula_color_b := Color(0.12, 0.11, 0.22)
## Size of the cloud shapes (bigger = smaller, busier clouds).
@export_range(0.5, 8.0) var nebula_scale := 2.2
## How much the clouds gather into one band across the sky (0 = all over, 1 = a tight band).
@export_range(0.0, 1.0) var nebula_band := 0.6
## Ordered dither between cloud and empty sky (the checker edges in Luke's reference).
@export var nebula_dither := true

@export_group("Dust")
## Chance a dust cell has a speck.
@export_range(0.0, 1.0) var dust_density := 0.5
## Share of specks drawn as 2x2 squares instead of single pixels.
@export_range(0.0, 1.0) var dust_square_share := 0.25
@export var dust_color := Color(0.45, 0.55, 0.7)
@export_range(0.0, 1.0) var dust_brightness := 0.55

@export_group("Stars")
## Chance a star cell has a bright star.
@export_range(0.0, 1.0) var star_density := 0.35
## Up to four star tints; each star picks one (weights below).
@export var star_colors: PackedColorArray = PackedColorArray([
	Color(0.85, 0.92, 1.0), Color(0.45, 0.95, 0.95), Color(0.7, 0.5, 0.95), Color(0.45, 0.55, 1.0)])
## How often each tint is picked (same order as star_colors).
@export var star_color_weights := Vector4(4, 2, 1, 1)
## Longest spike arm in pixels (the biggest stars get this; small ones get 0-1).
@export_range(0, 6) var spike_length := 4
## Vertical spikes are this much longer than horizontal ones (Luke's reference: about 1.4).
@export_range(1.0, 2.0) var spike_vertical := 1.0
## Share of stars big enough to have spikes (the rest are 1 px cores with a faint plus).
@export_range(0.0, 1.0) var spike_share := 0.45
## Brightness of the spikes next to the core (they fade out to the tip).
@export_range(0.0, 1.0) var spike_brightness := 0.75
## Faint 3x3 glow round the core of spiked stars (the teal "blob" stars in the reference).
@export_range(0.0, 1.0) var glow := 0.35
## How far the core goes toward white (0 = core keeps the tint, 1 = pure white).
@export_range(0.0, 1.0) var core_white := 0.7

@export_group("Twinkle")
## Share of bright stars that twinkle ("a few" = about 0.08).
@export_range(0.0, 1.0) var twinkle_share := 0.08
## Twinkles per second (each star has its own phase).
@export_range(0.0, 4.0) var twinkle_speed := 0.6
## How dim a twinkler gets at its lowest (0 = vanishes, 1 = never changes).
@export_range(0.0, 1.0) var twinkle_floor := 0.3
## Twinkle brightness steps (keeps it pixel-crisp; 0 = smooth).
@export_range(0, 8) var twinkle_steps := 4
## Spikes grow and shrink with the twinkle, not just the brightness.
@export var twinkle_spikes := true


## Packs this style into the shader's uniforms.
func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("background", background)
	mat.set_shader_parameter("nebula_strength", nebula_strength)
	mat.set_shader_parameter("nebula_color_a", nebula_color_a)
	mat.set_shader_parameter("nebula_color_b", nebula_color_b)
	mat.set_shader_parameter("nebula_scale", nebula_scale)
	mat.set_shader_parameter("nebula_band", nebula_band)
	mat.set_shader_parameter("nebula_dither", nebula_dither)
	mat.set_shader_parameter("dust_density", dust_density)
	mat.set_shader_parameter("dust_square_share", dust_square_share)
	mat.set_shader_parameter("dust_color", dust_color)
	mat.set_shader_parameter("dust_brightness", dust_brightness)
	mat.set_shader_parameter("star_density", star_density)
	var cols := star_colors.duplicate()
	while cols.size() < 4:
		cols.append(cols[0] if cols.size() > 0 else Color.WHITE)
	for i in 4:
		mat.set_shader_parameter("star_color_%d" % i, cols[i])
	var w := star_color_weights
	var total := maxf(0.0001, w.x + w.y + w.z + w.w)
	# cumulative pick thresholds for tints 0..2 (tint 3 takes the rest)
	mat.set_shader_parameter("star_color_cuts", Vector3(w.x, w.x + w.y, w.x + w.y + w.z) / total)
	mat.set_shader_parameter("spike_length", spike_length)
	mat.set_shader_parameter("spike_share", spike_share)
	mat.set_shader_parameter("spike_vertical", spike_vertical)
	mat.set_shader_parameter("spike_brightness", spike_brightness)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("core_white", core_white)
	mat.set_shader_parameter("twinkle_share", twinkle_share)
	mat.set_shader_parameter("twinkle_speed", twinkle_speed)
	mat.set_shader_parameter("twinkle_floor", twinkle_floor)
	mat.set_shader_parameter("twinkle_steps", twinkle_steps)
	mat.set_shader_parameter("twinkle_spikes", twinkle_spikes)
