class_name CelestialBridge
extends RefCounted
## Phase 1 of the move to Body data (Planets team): the wall screen asks for the home system
## here, gets a Body tree, and hands OrbitView the same Array[PlanetInfo] it always drew.
##
##   var system := CelestialBridge.home_system(system_seed, terra)   # Body tree (with moons)
##   var planets := CelestialBridge.planet_infos(system)              # what OrbitView draws
##
## Same seed, same planets as SolarSystemGen.planets_for() (celestial_check proves it).
## Next phases (docs: world/solar_system/celestial/README.md): OrbitView reads positions from
## PositionCalculator and sizes from ScaleManager instead of PlanetInfo; then moons get drawn;
## then PlanetInfo shrinks to the landing data of landable planets.

const STAR_SYSTEM_TYPE := "res://world/solar_system/celestial/data/types/star_system.tres"
const SCALE_LEVELS := [
	"res://world/solar_system/celestial/data/scale/system.tres",
	"res://world/solar_system/celestial/data/scale/galaxy.tres",
]


## The home star system for [param system_seed] (the "solar_system" stream), with
## [param landable] (Terra) in it. Root id &"home_system".
static func home_system(system_seed: int, landable: PlanetInfo = null) -> Body:
	var gen := BodyGenerator.new()
	var root := gen.generate_root(load(STAR_SYSTEM_TYPE), system_seed, BodyGenerator.DEFAULT_MAX_DEPTH,
			BodyGenerator.DEFAULT_MAX_CHILDREN, 400, {"home": true, "landable": landable, "root_id": "home_system"})
	if root and not gen.last_problems.is_empty():
		push_warning("CelestialBridge: home system problems: %s" % gen.last_problems)
	return root


## The planets of [param system] as PlanetInfo, inner to outer (the order SolarSystemGen gave).
static func planet_infos(system: Body) -> Array[PlanetInfo]:
	var out: Array[PlanetInfo] = []
	if system == null:
		return out
	for c in system.children:
		if c.planet_info:
			out.append(c.planet_info)
	return out


## A ScaleManager with every level file loaded, set to [param level].
static func scale_manager(level: StringName = &"system") -> ScaleManager:
	var levels: Array = []
	for path in SCALE_LEVELS:
		levels.append(load(path))
	var sm := ScaleManager.new(levels)
	sm.set_level(level)
	return sm
