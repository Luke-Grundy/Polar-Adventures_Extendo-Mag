@tool
class_name TerrainStyle
extends RefCounted
## Art & Design terrain look (art-design/docs/terrain_look.md) as data:
## the Terrain3D texture slots, their 4-step colour ramps, which biome uses
## which slot, and the final pixel palette the world is posterized to.
##
## The control map stores a texture slot per spot; that slot IS the biome data
## that props, cities and features read back (TEXTURE_BIOME below).

enum Tex { SEABED, SAND, GRASS, FOREST, ROCK, SNOW, TUNDRA, SAVANNA, JUNGLE, TAIGA, DESERT }

const TEX_NAMES := ["Seabed", "Sand", "Grass", "Forest", "Rock", "Snow", "Tundra", "Savanna", "Jungle", "Taiga", "Desert"]

## dark -> light ramps (hex)
const RAMPS := [
	["141d3f", "1a4a72", "2e86ab", "59b4d9"],  # seabed
	["6b4a3a", "a3714e", "d4a373", "ecd3a2"],  # sand
	["1f3a2e", "2f5a37", "4f7f3a", "86a84a"],  # grass
	["142a24", "1f3a2e", "2f5a37", "4f7f3a"],  # forest
	["262230", "433a4a", "6a5e6b", "9a8f96"],  # rock
	["4a6fa5", "9cbde0", "c9def0", "ebf3fa"],  # snow
	["3e4a4f", "5f6e6a", "8a9890", "b4c1bb"],  # tundra (Arctic lichen, A&D)
	["6b4a3a", "8a7a3e", "b5a35a", "d8c98a"],  # savanna
	["142a24", "1d4a2e", "2f6f3a", "5a9a44"],  # jungle
	["141d3f", "1f3a2e", "2b4a3c", "4a6a58"],  # taiga
	["6b4a3a", "a35a3a", "c2703d", "e0a070"],  # desert
]

## Biomes.* -> Tex.*
const BIOME_TEXTURE := {
	Biomes.DEEP_OCEAN: Tex.SEABED, Biomes.OCEAN: Tex.SEABED, Biomes.SHALLOWS: Tex.SAND,
	Biomes.SEA_ICE: Tex.SNOW, Biomes.BEACH: Tex.SAND, Biomes.GRASSLAND: Tex.GRASS,
	Biomes.FOREST: Tex.FOREST, Biomes.JUNGLE: Tex.JUNGLE, Biomes.SAVANNA: Tex.SAVANNA,
	Biomes.DESERT: Tex.DESERT, Biomes.TAIGA: Tex.TAIGA, Biomes.TUNDRA: Tex.TUNDRA,
	Biomes.MOUNTAIN: Tex.ROCK, Biomes.SNOW: Tex.SNOW, Biomes.ICE_CAP: Tex.SNOW,
}

## Art & Design arctic palette (polar_arctic_v1.hex) + terrain ramps = final palette.
const ARCTIC := [
	"0b1026", "141d3f", "1d2b53", "2b3f73", "3d5a99", "4a6fa5", "6c93c4", "9cbde0", "c9def0", "ebf3fa", "ebe1d2",
	"1a4a72", "2e86ab", "59b4d9", "a3e1f0", "2c303b", "474d5b", "6b7180", "9499a3", "c3c1ba", "262230", "433a4a",
	"6a5e6b", "c4472f", "f08a3c", "ffc56b", "ffe9b0", "147a63", "2fd18a", "9df5c4", "235f80", "3d9cc4", "8fd0e8",
]


static func palette_image() -> Image:
	var seen := {}
	var cols: Array[Color] = []
	for hx in ARCTIC:
		if hx == "0b1026":
			continue  # void is for skies/UI; terrain shadows stay blue (style guide)
		if not seen.has(hx):
			seen[hx] = true
			cols.append(Color(hx))
	for ramp in RAMPS:
		for hx in ramp:
			if not seen.has(hx):
				seen[hx] = true
				cols.append(Color(hx))
	var img := Image.create_empty(cols.size(), 1, false, Image.FORMAT_RGBA8)
	for i in cols.size():
		img.set_pixel(i, 0, cols[i])
	return img


## Seamless 32x32 albedo (alpha = height for blending) + normal for one slot.
## Calm on purpose (A&D landscape scale fix): one base colour with small specks of the next
## ramp step up or down, never two steps apart. Big shapes come from the control map, the
## height and the toon light bands, not from the tile. Used at 48 texels per metre.
static func make_texture_asset(slot: int, seed_value: int) -> Terrain3DTextureAsset:
	var size := 32
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + slot * 31
	noise.frequency = 0.18 if slot != Tex.ROCK else 0.12
	noise.fractal_octaves = 2
	var nimg := noise.get_seamless_image(size, size, false, false, 0.1, true)
	var ramp: Array = RAMPS[slot]
	var speck_up := 0.86    # noise above this -> lighter step
	var speck_down := 0.14  # below this -> darker step
	var alb := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var v := nimg.get_pixel(x, y).r
			var c := Color(ramp[2])
			if v < speck_down:
				c = Color(ramp[1])
			elif v > speck_up:
				c = Color(ramp[3])
			c.a = v
			alb.set_pixel(x, y, c)
	alb.generate_mipmaps()
	var nrm := nimg.duplicate() as Image
	nrm.convert(Image.FORMAT_RGBA8)
	nrm.bump_map_to_normal_map(1.2 if slot == Tex.ROCK else 0.25)
	for y in size:
		for x in size:
			var c := nrm.get_pixel(x, y)
			c.a = 0.85  # roughness
			nrm.set_pixel(x, y, c)
	nrm.generate_mipmaps()
	var ta := Terrain3DTextureAsset.new()
	ta.name = TEX_NAMES[slot]
	ta.albedo_texture = ImageTexture.create_from_image(alb)
	ta.normal_texture = ImageTexture.create_from_image(nrm)
	ta.uv_scale = 1.5   # 32 texels per 0.67 m = 48 texels/m = 1 texel per pixel at 7.5 m zoom
	ta.detiling_rotation = 0.2
	return ta
