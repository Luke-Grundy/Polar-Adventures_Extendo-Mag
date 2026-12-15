@tool
class_name NarrativeFill
extends RefCounted
## Fills {tokens} in Narrative text and builds the arrival text for a generated trail place:
## the template's description, a line from the player's crew role, and the real trails onward.
## Pure helpers (no autoloads), so tests and any scene can call them.

const COPY_PATH := "res://data/narrative/narrative.tres"
const TERRAIN_WORDS := {
	"tundra": "tundra", "sea_ice": "sea ice", "glacier": "ice cap",
	"mountains": "mountains", "polar": "polar ice",
}

static var _copy: NarrativeText


static func copy() -> NarrativeText:
	if _copy == null:
		_copy = load(COPY_PATH)
	return _copy


## Replaces every {key} in [param text] with tokens[key].
static func fill(text: String, tokens: Dictionary) -> String:
	var out := text
	for key in tokens:
		out = out.replace("{%s}" % key, str(tokens[key]))
	return out


## Standard tokens. {crew} is one crew member other than the leader, the same one for the whole text.
static func tokens_for(crew_names: PackedStringArray, role: CrewRole, landmark: Landmark = null,
		rng: RandomNumberGenerator = null) -> Dictionary:
	var leader := crew_names[0] if crew_names.size() > 0 else "The leader"
	var crew := "A crew member"
	if crew_names.size() > 1:
		var i := rng.randi_range(1, crew_names.size() - 1) if rng else randi_range(1, crew_names.size() - 1)
		crew = crew_names[i]
	var tokens := {
		"leader": leader,
		"crew": crew,
		"role": role.display_name if role else "crew",
	}
	if landmark:
		tokens["place"] = landmark.display_name
		tokens["grid"] = GridRef.label(landmark.map_position)
		tokens["terrain"] = TERRAIN_WORDS.get(String(landmark.biome), "ice")
	return tokens


## Arrival text: description + role note (if the role has one here) + the trails onward.
## Pass [param journal] to log the role note there as a find (once per place).
static func arrival_text(landmark: Landmark, trail_map: TrailMap, crew_names: PackedStringArray,
		role: CrewRole, rng: RandomNumberGenerator = null, journal: FieldJournal = null) -> String:
	var tokens := tokens_for(crew_names, role, landmark, rng)
	var parts := PackedStringArray()
	if landmark.description != "":
		parts.append(fill(landmark.description, tokens))
	if role and landmark.role_notes.has(String(role.specialty)):
		var note := fill(landmark.role_notes[String(role.specialty)], tokens)
		parts.append(note)
		if journal and not journal.entries.any(func(e): return e.text == note):
			journal.add(role.specialty, landmark.display_name, note)
	if trail_map and landmark.kind != Landmark.Kind.GOAL:
		var line := routes_line(trail_map, landmark.id)
		if line != "":
			parts.append(fill(line, tokens))
	return "\n\n".join(parts)


## "Rowan's field journal holds 3 wildlife sightings and 1 repair." from the run's journal.
static func journal_summary(journal: FieldJournal, tokens: Dictionary) -> String:
	var c := copy()
	if journal == null or journal.entries.is_empty():
		return fill(c.journal_empty, tokens)
	var finds := PackedStringArray()
	for kind in journal.kinds():
		var n := journal.count(kind)
		var words: PackedStringArray = str(c.find_words.get(String(kind), "%s note|%s notes" % [kind, kind])).split("|")
		finds.append("%d %s" % [n, words[0] if n == 1 or words.size() < 2 else words[1]])
	var with_finds := tokens.duplicate()
	with_finds["finds"] = join_list(finds)
	return fill(c.journal_line, with_finds)


## "Trails lead on to the Valley (30 km) and the Ravine (40 km)..." from the map's real edges.
static func routes_line(trail_map: TrailMap, from_id: StringName) -> String:
	var names := PackedStringArray()
	for edge in trail_map.edges_from(from_id):
		var target := trail_map.get_landmark(edge.to_id)
		if target:
			names.append("the %s (%d km)" % [target.display_name, edge.distance_km])
	if names.is_empty():
		return ""
	var c := copy()
	var template := c.route_one if names.size() == 1 else c.route_many
	return fill(template, {"routes": join_list(names), "count": names.size()})


static func join_list(items: PackedStringArray) -> String:
	if items.size() <= 1:
		return "".join(items)
	return ", ".join(items.slice(0, items.size() - 1)) + " and " + items[items.size() - 1]
