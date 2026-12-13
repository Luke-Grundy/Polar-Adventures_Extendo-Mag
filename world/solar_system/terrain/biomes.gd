@tool
class_name Biomes
extends RefCounted
## Shared biome table. The planet texture, the isometric tiles and the
## gameplay code all index into these constants, so a biome looks the same
## (and means the same) in every view.

enum {
	DEEP_OCEAN, OCEAN, SHALLOWS, SEA_ICE, BEACH, GRASSLAND, FOREST, JUNGLE,
	SAVANNA, DESERT, TAIGA, TUNDRA, MOUNTAIN, SNOW, ICE_CAP,
}

const COUNT := 15

const NAMES := [
	"Deep ocean", "Ocean", "Shallows", "Sea ice", "Beach", "Grassland", "Forest",
	"Jungle", "Savanna", "Desert", "Taiga", "Tundra", "Mountain", "Snow", "Ice cap",
]

const COLORS := [
	Color(0.106, 0.165, 0.361),  # deep ocean
	Color(0.137, 0.251, 0.557),  # ocean
	Color(0.184, 0.435, 0.753),  # shallows
	Color(0.812, 0.902, 0.961),  # sea ice
	Color(0.910, 0.851, 0.627),  # beach
	Color(0.435, 0.682, 0.290),  # grassland
	Color(0.243, 0.490, 0.227),  # forest
	Color(0.165, 0.420, 0.235),  # jungle
	Color(0.710, 0.702, 0.353),  # savanna
	Color(0.878, 0.761, 0.478),  # desert
	Color(0.255, 0.388, 0.290),  # taiga
	Color(0.604, 0.647, 0.541),  # tundra
	Color(0.490, 0.435, 0.384),  # mountain
	Color(0.949, 0.965, 0.973),  # snow
	Color(0.902, 0.949, 0.980),  # ice cap
]


static func is_water(b: int) -> bool:
	return b <= SEA_ICE


static func is_icy(b: int) -> bool:
	return b == SEA_ICE or b == SNOW or b == ICE_CAP


static func is_green(b: int) -> bool:
	return b == GRASSLAND or b == FOREST or b == JUNGLE or b == SAVANNA or b == TAIGA
