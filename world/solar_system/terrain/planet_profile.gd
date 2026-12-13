@tool
class_name PlanetProfile
extends Resource
## Terrain "recipe" for one planet. All presets are Earth-like for now:
## they only move sea level, continent size, climate and ice caps around.

@export var profile_name := "Terra"
@export_range(-0.5, 0.5, 0.01) var sea_level := 0.06
@export_range(0.3, 3.0, 0.05) var continent_scale := 1.0
@export_range(-0.5, 0.5, 0.01) var moisture_bias := 0.0
@export_range(-0.5, 0.5, 0.01) var temperature_bias := 0.0
## Temperature below which land/sea freezes. Bigger = larger polar caps.
@export_range(0.0, 0.6, 0.01) var ice_cap_size := 0.2
@export_range(0.0, 1.5, 0.05) var mountain_strength := 0.6
@export_range(0.0, 1.0, 0.05) var cloud_cover := 0.45
@export var atmosphere_color := Color(0.45, 0.7, 1.0, 0.65)


static func make(p_name: String, sea: float, scale: float, moist: float, temp: float,
		ice: float, mountains: float, clouds: float, atmo: Color) -> PlanetProfile:
	var p := PlanetProfile.new()
	p.profile_name = p_name
	p.sea_level = sea
	p.continent_scale = scale
	p.moisture_bias = moist
	p.temperature_bias = temp
	p.ice_cap_size = ice
	p.mountain_strength = mountains
	p.cloud_cover = clouds
	p.atmosphere_color = atmo
	return p


## Five Earth-style variants, one per starting planet.
static func presets() -> Array[PlanetProfile]:
	var list: Array[PlanetProfile] = [
		make("Terra", 0.06, 1.0, 0.0, 0.0, 0.2, 0.6, 0.45, Color(0.45, 0.7, 1.0, 0.65)),
		make("Archipelago", 0.2, 1.8, 0.12, 0.08, 0.16, 0.45, 0.5, Color(0.4, 0.8, 1.0, 0.65)),
		make("Pangaea", -0.1, 0.6, -0.1, 0.04, 0.18, 0.8, 0.35, Color(0.55, 0.75, 1.0, 0.6)),
		make("Glacial", 0.04, 1.1, -0.05, -0.2, 0.38, 0.7, 0.4, Color(0.7, 0.85, 1.0, 0.7)),
		make("Verdant", 0.1, 1.3, 0.22, 0.12, 0.12, 0.5, 0.6, Color(0.5, 0.9, 0.8, 0.65)),
	]
	return list


func to_dict() -> Dictionary:
	return {
		"name": profile_name, "sea_level": sea_level, "continent_scale": continent_scale,
		"moisture_bias": moisture_bias, "temperature_bias": temperature_bias,
		"ice_cap_size": ice_cap_size, "mountain_strength": mountain_strength,
		"cloud_cover": cloud_cover, "atmosphere_color": atmosphere_color.to_html(),
	}
