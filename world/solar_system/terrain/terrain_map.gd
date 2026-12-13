@tool
class_name TerrainMap
extends RefCounted
## A grid of sampled terrain. Cell (x, y) maps to longitude/latitude through
## an equirectangular projection; odd rows may be shifted by half a cell
## (odd_row_shift) so the same class also describes the stacked isometric world.

var width: int
var height: int
var odd_row_shift := 0.0
var biomes := PackedByteArray()
var heights := PackedFloat32Array()
var levels := PackedByteArray()


func _init(w: int, h: int, shift := 0.0) -> void:
	width = w
	height = h
	odd_row_shift = shift
	biomes.resize(w * h)
	heights.resize(w * h)
	levels.resize(w * h)


func cell_lon(x: int, y: int) -> float:
	var u := (x + 0.5 + 0.5 * odd_row_shift * (y & 1)) / width
	return (u - 0.5) * TAU


func cell_lat(y: int) -> float:
	return (0.5 - (y + 0.5) / height) * PI


func biome_at(x: int, y: int) -> int:
	return biomes[clampi(y, 0, height - 1) * width + posmod(x, width)]


func level_at(x: int, y: int) -> int:
	return levels[clampi(y, 0, height - 1) * width + posmod(x, width)]


## Nearest cell for a longitude/latitude (ignores odd-row shift, fine for lookups).
func biome_at_lonlat(lon: float, lat: float) -> int:
	var x := int(floor((lon / TAU + 0.5) * width))
	var y := int(floor((0.5 - lat / PI) * height))
	return biome_at(x, y)


func biome_histogram() -> PackedInt32Array:
	var hist := PackedInt32Array()
	hist.resize(Biomes.COUNT)
	for b in biomes:
		hist[b] += 1
	return hist


func land_fraction() -> float:
	var land := 0
	for b in biomes:
		if not Biomes.is_water(b):
			land += 1
	return float(land) / biomes.size()
