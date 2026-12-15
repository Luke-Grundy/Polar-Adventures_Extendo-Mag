@tool
class_name PlanetInfo
extends Resource
## The link between the solar system generator and the game world.
## The generator owns how a planet looks; this resource says what's on it.

## How the planet is drawn. EARTH_LIKE samples real terrain (and can have regions); the others
## are Deep-Fold Pixel Planets scenes (PlanetSprite.DEEP_FOLD_SCENES).
## New kinds go at the end (saved .tres files store the number).
enum Look { EARTH_LIKE, BARREN, GAS_GIANT, LAVA, ICE, DRY, OCEAN, ISLANDS, ASTEROID }

@export var id: StringName
@export var display_name: String
@export var look: Look = Look.EARTH_LIKE
@export_multiline var scan_note: String

@export_group("System view")
## Orbit radius and diameter in system-view pixels (the 400x300 wall screen).
@export var orbit_radius: float = 80.0
@export var orbit_period_s: float = 60.0
@export var orbit_phase: float = 0.0
@export var size_px: int = 24

@export_group("Variant look")
## Darkest to lightest, used by the non-Earth looks.
@export var palette: PackedColorArray = PackedColorArray()
@export var glow_color: Color = Color(1.0, 0.55, 0.15)
@export var atmosphere_color: Color = Color(0.6, 0.8, 1.0, 0.0)
@export var has_ring: bool = false
## Spin axis tilt in degrees from straight up, and which way it leans on screen (0 = right,
## 90 = toward the camera). Generated planets get both from the seed (SolarSystemGen, 5-30°);
## authored planets keep these (Terra: Earth's 23.4°).
@export var axial_tilt_deg: float = 23.4
@export var axial_tilt_toward_deg: float = 20.0
@export_group("")
## Which planet of the generated system this is: SolarSystem.generate(system_seed, count)
## then planets[planet_index]. See world/solar_system/README.md.
@export var system_seed: int = 0
@export var planet_index: int = 0
## Terrain recipe and seed for TerrainGenerator (world/solar_system/terrain/).
@export var profile_name: String = "Terra"
@export var terrain_seed: int = 0
## How far from the pole the polar landing map reaches, in degrees of latitude.
@export var polar_span_deg: float = 40.0
## Scene from world/solar_system/ that renders this planet. Optional until the generator lands.
@export_file("*.tscn") var visual_scene_path: String
## The 2D terrain map the pixel planet is drawn from (and the isometric world is built on).
@export var terrain_map: Texture2D
@export var regions: Array[RegionInfo] = []


func is_landable() -> bool:
	return not regions.is_empty()


func get_region(region_id: StringName) -> RegionInfo:
	for region in regions:
		if region.id == region_id:
			return region
	return null


func make_generator() -> TerrainGenerator:
	var profile: PlanetProfile = PlanetProfile.presets()[0]
	for preset in PlanetProfile.presets():
		if preset.profile_name == profile_name:
			profile = preset
	return TerrainGenerator.new(profile, terrain_seed)
