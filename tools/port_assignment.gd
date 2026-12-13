extends SceneTree
## Rebuilds the Polar Adventures data resources from COMP 1405 Assignment 6.
## Run from the project folder:
##   godot --headless -s tools/port_assignment.gd -- "F:/Projects/Polar-Adventures/Assignment 6"
## The landmark text and quiz questions are read from the assignment's .txt files. The trail map,
## crew roles, supplies and events are copied from the assignment's Python code below.
## Re-running overwrites the generated .tres files, so edit those in the editor afterwards instead.

const REGION_DIR := "res://world/planets/terra/regions/polar_trail"
const LANDMARK_FILE := "landmark_descriptions_for_101268449.txt"
const QUIZ_FILE := "quiz_questions_for_101268449.txt"

# id, display name, kind, biome, map position, landing blurb
const PLACES := [
	["mountain_pass", "Mountain Pass", Landmark.Kind.LANDING_SITE, &"mountains", Vector2(80, 366),
		"The shortest trip, but the slopes are steep and storms roll in fast. Very little lives up here except lichens growing on the rocks."],
	["frozen_sea", "Frozen Sea", Landmark.Kind.LANDING_SITE, &"sea_ice", Vector2(236, 366),
		"Flat sea ice makes for fast driving, but cracks in the ice can open into freezing water. Seals live under the ice and polar bears hunt them on top."],
	["glacier_field", "Glacier Field", Landmark.Kind.LANDING_SITE, &"glacier", Vector2(404, 366),
		"A thick sheet of ice hiding deep crevasses. Almost nothing lives on the surface, but fossils and artifacts are frozen inside the ice."],
	["tundra_valley", "Tundra Valley", Landmark.Kind.LANDING_SITE, &"tundra", Vector2(560, 363),
		"The same plants and animals you would find in the Arctic today, like caribou, muskox, Arctic foxes and lemmings. The longest journey, but the most time to prepare."],
	["ice_shelf_edge", "Ice shelf edge", Landmark.Kind.LANDMARK, &"sea_ice", Vector2(88, 254), ""],
	["walrus_herd", "Walrus herd", Landmark.Kind.LANDMARK, &"sea_ice", Vector2(318, 261), ""],
	["caribou_herd", "Caribou herd", Landmark.Kind.LANDMARK, &"tundra", Vector2(556, 261), ""],
	["research_station", "Research station", Landmark.Kind.LANDMARK, &"tundra", Vector2(263, 174), ""],
	["valley", "Valley", Landmark.Kind.LANDMARK, &"tundra", Vector2(455, 180), ""],
	["cliff_face", "Cliff Face", Landmark.Kind.LANDMARK, &"mountains", Vector2(131, 115), ""],
	["ravine", "Ravine", Landmark.Kind.LANDMARK, &"tundra", Vector2(537, 106), ""],
	["north_pole_fuel_depot", "North Pole Fuel Depot", Landmark.Kind.GOAL, &"polar", Vector2(322, 56), ""],
]

# The assignment's trail_map adjacency list: from, to, km
const TRAILS := [
	["mountain_pass", "ice_shelf_edge", 120],
	["frozen_sea", "ice_shelf_edge", 180], ["frozen_sea", "walrus_herd", 210],
	["glacier_field", "walrus_herd", 250], ["glacier_field", "caribou_herd", 230],
	["tundra_valley", "caribou_herd", 320],
	["ice_shelf_edge", "cliff_face", 150], ["ice_shelf_edge", "research_station", 200],
	["walrus_herd", "research_station", 130],
	["caribou_herd", "valley", 140], ["caribou_herd", "ravine", 170], ["caribou_herd", "walrus_herd", 190],
	["research_station", "north_pole_fuel_depot", 240],
	["valley", "research_station", 160],
	["cliff_face", "north_pole_fuel_depot", 260],
	["ravine", "research_station", 220], ["ravine", "north_pole_fuel_depot", 300],
]

# id, name, price, colour, description
const SUPPLIES := [
	["food", "Food", 5.0, Color("d9a441"), "Rations to keep the crew fed. Your body burns a lot more energy in the cold."],
	["water", "Water", 2.0, Color("4fa3d9"), "For drinking. Melting snow takes a lot of fuel, so it helps to bring some with you."],
	["fuel", "Fuel", 40.0, Color("d9534f"), "Put this in the rover's engine to start moving. The ship's fuel is waiting at the North Pole."],
	["oxygen", "Oxygen", 25.0, Color("e8e8e8"), "Breathable air canisters for when the air gets too thin or too cold to breathe safely."],
	["equipment", "Equipment", 15.0, Color("6fbf73"), "Spare parts and repair tools."],
]

# id, name, funds, specialty, starting supplies, description
const ROLES := [
	["scientist", "Scientist", 3000.0, &"wildlife", {"food": 200, "water": 150, "fuel": 30, "oxygen": 20, "equipment": 10},
		"Scientists study the living plants and animals of the ice age. Their research proposal won a lot of grant money, so they start with the most supplies."],
	["historian", "Historian", 2000.0, &"fossils", {"food": 150, "water": 100, "fuel": 22, "oxygen": 14, "equipment": 8},
		"Historians study the fossils and artifacts frozen in the ice. Museums paid for the chance to see what they find, so they start with a moderate amount."],
	["ship_engineer", "Ship Engineer", 1200.0, &"repairs", {"food": 100, "water": 70, "fuel": 15, "oxygen": 10, "equipment": 12},
		"Ship engineers keep the ship and rover running. Their mission proposal was so optimized that it got the smallest budget, but they pack extra spare parts."],
]

# text, effects, biomes
const EVENTS := [
	["{crew} spots a polar bear hunting seals in the distance.", {}, [&"sea_ice"]],
	["{crew} has frostbite on their fingers!", {"equipment": -1}, []],
	["{crew} finds an old artifact sticking out of the snow!", {}, []],
	["{crew} falls into a snowdrift but climbs out laughing.", {}, []],
	["A crack opens in the ice and the rover has to go around it.", {"fuel": -1}, [&"sea_ice", &"glacier"]],
	["A blizzard rolls in and the crew can barely see.", {"food": -5}, []],
	["A herd of muskox forms a circle to protect their young.", {}, [&"tundra"]],
	["One of the rover's tracks slips off and needs repairs.", {"equipment": -1}, []],
	["An Arctic fox follows the rover, hoping for scraps.", {"food": -2}, [&"tundra", &"sea_ice"]],
]


# Templates for generated maps: id, name, kind, icon, biomes, needs coast, max, weight,
# description key (landmark file name) or blurb
const TEMPLATES := [
	["depot", "North Pole Fuel Depot", Landmark.Kind.GOAL, &"depot", [], false, 1, 1.0, "North Pole Fuel Depot", ""],
	["crash_tundra", "Crash site", Landmark.Kind.LANDING_SITE, &"crash", ["Tundra", "Taiga", "Grassland", "Forest", "Beach"], false, 9, 1.0, "",
		"The same plants and animals you would find in the Arctic today, like caribou, muskox, Arctic foxes and lemmings. Solid ground for the rover."],
	["crash_mountain", "Crash site", Landmark.Kind.LANDING_SITE, &"crash", ["Mountain", "Snow"], false, 9, 1.0, "",
		"Steep slopes and storms that roll in fast. Very little lives up here except lichens growing on the rocks."],
	["crash_sea_ice", "Crash site", Landmark.Kind.LANDING_SITE, &"crash", ["Sea ice"], false, 9, 1.0, "",
		"Flat sea ice makes for fast driving, but cracks in the ice can open into freezing water. Seals live under the ice and polar bears hunt them on top."],
	["crash_glacier", "Crash site", Landmark.Kind.LANDING_SITE, &"crash", ["Ice cap"], false, 9, 1.0, "",
		"A thick sheet of ice hiding deep crevasses. Almost nothing lives on the surface, but fossils and artifacts are frozen inside the ice."],
	["ice_shelf_edge", "Ice shelf edge", Landmark.Kind.LANDMARK, &"ice_shelf", ["Ice cap", "Sea ice", "Snow"], true, 2, 1.5, "Ice shelf edge", ""],
	["walrus_herd", "Walrus herd", Landmark.Kind.LANDMARK, &"herd", ["Sea ice", "Beach", "Tundra"], true, 2, 1.2, "Walrus herd", ""],
	["caribou_herd", "Caribou herd", Landmark.Kind.LANDMARK, &"herd", ["Tundra", "Taiga", "Grassland"], false, 2, 1.2, "Caribou herd", ""],
	["research_station", "Research station", Landmark.Kind.LANDMARK, &"station", ["Tundra", "Taiga", "Snow", "Ice cap", "Sea ice", "Mountain"], false, 2, 0.8, "Research station", ""],
	["valley", "Valley", Landmark.Kind.LANDMARK, &"valley", ["Tundra", "Taiga", "Forest", "Grassland"], false, 2, 1.0, "Valley", ""],
	["cliff_face", "Cliff Face", Landmark.Kind.LANDMARK, &"cliff", ["Mountain", "Snow"], false, 2, 1.0, "Cliff Face", ""],
	["ravine", "Ravine", Landmark.Kind.LANDMARK, &"ravine", ["Mountain", "Tundra", "Snow"], false, 2, 0.8, "Ravine", ""],
]

const ICONS := {
	"mountain_pass": &"crash", "frozen_sea": &"crash", "glacier_field": &"crash", "tundra_valley": &"crash",
	"ice_shelf_edge": &"ice_shelf", "walrus_herd": &"herd", "caribou_herd": &"herd", "research_station": &"station",
	"valley": &"valley", "cliff_face": &"cliff", "ravine": &"ravine", "north_pole_fuel_depot": &"depot",
}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Pass the Assignment 6 folder after --")
		quit(1)
		return
	var source: String = args[0]
	var descriptions := _read_landmark_descriptions(source.path_join(LANDMARK_FILE))
	var questions := _read_questions(source.path_join(QUIZ_FILE))

	for i in SUPPLIES.size():
		var s = SUPPLIES[i]
		var supply := SupplyType.new()
		supply.id = s[0]
		supply.display_name = s[1]
		supply.price = s[2]
		supply.color = s[3]
		supply.description = s[4]
		_save(supply, "res://data/supplies/%02d_%s.tres" % [i + 1, s[0]])

	for i in ROLES.size():
		var r = ROLES[i]
		var role := CrewRole.new()
		role.id = r[0]
		role.display_name = r[1]
		role.starting_funds = r[2]
		role.specialty = r[3]
		role.starting_supplies = r[4]
		role.description = r[5]
		_save(role, "res://data/crew_roles/%02d_%s.tres" % [i + 1, r[0]])

	var trail_map := TrailMap.new()
	for p in PLACES:
		var landmark := Landmark.new()
		landmark.id = p[0]
		landmark.display_name = p[1]
		landmark.kind = p[2]
		landmark.biome = p[3]
		landmark.map_position = p[4]
		landmark.landing_blurb = p[5]
		landmark.icon = ICONS.get(p[0], &"")
		landmark.description = descriptions.get(p[1], "")
		if landmark.kind != Landmark.Kind.LANDING_SITE and landmark.description.is_empty():
			push_warning("No description found for " + p[1])
		trail_map.landmarks.append(landmark)
	for t in TRAILS:
		var edge := TrailEdge.new()
		edge.from_id = t[0]
		edge.to_id = t[1]
		edge.distance_km = t[2]
		trail_map.edges.append(edge)
	var problems := trail_map.validate()
	if not problems.is_empty():
		push_error("Trail map problems: " + ", ".join(problems))
	_save(trail_map, REGION_DIR.path_join("trail_map.tres"))

	var deck := EventDeck.new()
	for e in EVENTS:
		var event := TravelEvent.new()
		event.text = e[0]
		event.effects = e[1]
		event.biomes.assign(e[2])
		deck.events.append(event)
	_save(deck, REGION_DIR.path_join("event_deck.tres"))

	var bank := QuestionBank.new()
	bank.questions.assign(questions)
	_save(bank, REGION_DIR.path_join("question_bank.tres"))

	var templates: Array[LandmarkTemplate] = []
	DirAccess.make_dir_recursive_absolute("res://data/landmark_templates")
	for i in TEMPLATES.size():
		var t = TEMPLATES[i]
		var template := LandmarkTemplate.new()
		template.id = t[0]
		template.display_name = t[1]
		template.kind = t[2]
		template.icon = t[3]
		template.biomes = PackedStringArray(t[4])
		template.needs_coast = t[5]
		template.max_count = t[6]
		template.weight = t[7]
		template.description = descriptions.get(t[8], "")
		template.blurb = t[9]
		var path := "res://data/landmark_templates/%02d_%s.tres" % [i + 1, t[0]]
		_save(template, path)
		templates.append(load(path))

	var region := RegionInfo.new()
	region.landmark_templates = templates
	region.id = &"polar_trail"
	region.display_name = "Polar Adventures: the trail to the North Pole Fuel Depot"
	region.summary = "The crew's ship is stranded in an ice-age future Arctic. Drive the rover across the ice to the North Pole Fuel Depot and bring back fuel, documenting wildlife and fossils on the way."
	# The region runs from the pole (the depot) out along this bearing, toward the coast.
	region.lon = deg_to_rad(133.0)
	region.lat = deg_to_rad(78.0)
	region.scene_path = REGION_DIR.path_join("trail_world_3d.tscn")
	region.trail_map = load(REGION_DIR.path_join("trail_map.tres"))
	region.event_deck = load(REGION_DIR.path_join("event_deck.tres"))
	region.question_bank = load(REGION_DIR.path_join("question_bank.tres"))
	_save(region, REGION_DIR.path_join("region.tres"))

	var planet := PlanetInfo.new()
	planet.id = &"terra"
	planet.display_name = "Terra"
	planet.profile_name = "Terra"
	planet.terrain_seed = 1185
	planet.polar_span_deg = 40.0
	planet.regions.append(load(REGION_DIR.path_join("region.tres")))
	_save(planet, "res://world/planets/terra/planet.tres")

	print("Ported %d places, %d trails, %d events, %d questions." % [PLACES.size(), TRAILS.size(), EVENTS.size(), questions.size()])
	quit(0)


func _save(resource: Resource, path: String) -> void:
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		push_error("Could not save %s (%s)" % [path, error_string(err)])


func _read_landmark_descriptions(path: String) -> Dictionary:
	var result := {}
	for line in _data_lines(path):
		var parts := line.split("|", true, 1)
		if parts.size() == 2:
			result[parts[0].strip_edges()] = parts[1].strip_edges()
	return result


func _read_questions(path: String) -> Array[QuizQuestion]:
	var result: Array[QuizQuestion] = []
	for line in _data_lines(path):
		var parts := line.split("|")
		if parts.size() != 6:
			push_warning("Skipping quiz line: " + line)
			continue
		var q := QuizQuestion.new()
		q.prompt = parts[0].strip_edges()
		q.choices = PackedStringArray([parts[1], parts[2], parts[3], parts[4]])
		q.answer_index = "ABCD".find(parts[5].strip_edges().to_upper())
		result.append(q)
	return result


func _data_lines(path: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Can't open " + path)
		return lines
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line != "" and not line.begins_with("#"):
			lines.append(line)
	return lines
