@tool
class_name Seeds
extends RefCounted
## Turns one world seed into a separate, stable seed for each system that uses randomness.
##
## Every random thing in the game asks for its own "stream" by name, e.g.
##   Seeds.derive(world_seed, "trail_map")   -> the seed for the generated trail map
##   Seeds.rng(world_seed, "events")         -> a RandomNumberGenerator for travel events
## The same world seed and the same name always give the same numbers, on every machine, so the
## same seed always builds the same world. Different names give unrelated numbers, so adding a
## new stream never changes the old ones.
##
## Pure helpers (no autoloads), so data scripts, tests and editor previews can call them.
## The game's current world seed lives in the WorldSeed autoload (core/world_seed.gd).
##
## Stream names in use (add yours here so teams don't collide):
##   "solar_system"       which planets the home system has, their order and look
##   (celestial Bodies)   no stream of their own: the home system Body tree starts from the
##                        "solar_system" seed, each child from Seeds.derive(parent seed, "<type>:<n>")
##   "planet:<id>"        a planet's pixel-planet colours and features
##   "terrain:<id>"       a planet's terrain heights and biomes
##   "scatter:<id>"       grass, rocks and snow drifts on a planet's terrain
##   "trail_map"          crash sites, points of interest and trails for the region
##   "route_paths"        small wander in the cost of trail roads (derived from the trail_map seed)
##   "report"             incident report form number
##   "events"             travel events and which crew member they mention
##   "quiz"               which questions get asked
##   "narrative"          which crew member arrival text mentions
##   "camera"             any camera shake or idle drift
##   "rover"              rover wear (wheels, hull, battery) and call sign
##   "asteroids"          the asteroid belt round the star on the wall screen (AsteroidBelt)
##   "asteroids:large"    the few large, selectable belt asteroids (AsteroidBelt.build_large)
##   "sun_flare"          which lens flare shape the sun gets (from the system seed)
##   "starfield"          wall screen star sky: star layout and seeded style (system seed)
##   "menu_backdrop"      stars on the main menu backdrop (fixed seed, same every launch)


## Seed for one named stream. 64-bit SplitMix64 mix of the world seed and the name's hash:
## the mix is one-to-one for a given name, so different world seeds give different stream seeds.
static func derive(world_seed: int, stream: String) -> int:
	return _mix(world_seed ^ _mix(_string_hash(stream)))


## A RandomNumberGenerator for one named stream, ready to use.
static func rng(world_seed: int, stream: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = derive(world_seed, stream)
	return r


## Reads a seed the player typed: digits are used as the number, any other text (a word, a
## phrase) is turned into a number, so "aurora" is a valid seed too.
static func parse(text: String) -> int:
	var clean := text.strip_edges()
	if clean.is_valid_int():
		return clean.to_int()
	return _mix(_string_hash(clean.to_lower()))


## A fresh random world seed (only used when the player asks for a new world).
static func fresh() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	# keep it short enough to read out and type back in
	return r.randi_range(1, 99_999_999)


## Fisher-Yates shuffle driven by [param r] (Array.shuffle() ignores seeds).
static func shuffle(items: Array, r: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp


## SplitMix64 finaliser: a one-to-one scramble of a 64-bit integer.
static func _mix(x: int) -> int:
	x = x + -7046029254386353131          # 0x9E3779B97F4A7C15
	x = (x ^ _shr(x, 30)) * -4658895280553007687   # 0xBF58476D1CE4E5B9
	x = (x ^ _shr(x, 27)) * -7723592293110705685   # 0x94D049BB133111EB
	return x ^ _shr(x, 31)


## Logical shift right (GDScript's >> keeps the sign bit).
static func _shr(x: int, bits: int) -> int:
	return (x >> bits) & ((1 << (64 - bits)) - 1)


## FNV-1a over the UTF-8 bytes. String.hash() is fine too, but this one is written down here so
## it can never change between Godot versions.
static func _string_hash(text: String) -> int:
	var h := -3750763034362895579   # 0xCBF29CE484222325
	for b in text.to_utf8_buffer():
		h = (h ^ b) * 1099511628211
	return h
