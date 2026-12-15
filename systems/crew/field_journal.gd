class_name FieldJournal
extends RefCounted
## The crew's field journal for one run: what the leader's specialty found along the trail
## (wildlife sightings, fossil finds, repairs). Filled from two places:
## - arriving at a stop with a role note for the leader's specialty (NarrativeFill.arrival_text)
## - travel events marked as a find (TravelEvent.find) and field repairs (RoverTravel)
## Lives on GameState.journal and is saved with the run.

## One entry: {"kind": StringName (a CrewRole.specialty), "place": String, "text": String}.
var entries: Array[Dictionary] = []


func add(kind: StringName, place: String, text: String) -> void:
	entries.append({"kind": kind, "place": place, "text": text})


## How many entries of [param kind] (e.g. &"wildlife").
func count(kind: StringName) -> int:
	var n := 0
	for entry in entries:
		if entry.kind == kind:
			n += 1
	return n


## Kinds in the order they were first logged.
func kinds() -> Array[StringName]:
	var out: Array[StringName] = []
	for entry in entries:
		if not entry.kind in out:
			out.append(entry.kind)
	return out


func to_array() -> Array:
	return entries.map(func(e): return {"kind": String(e.kind), "place": e.place, "text": e.text})


func from_array(data: Array) -> void:
	entries.clear()
	for e in data:
		if e is Dictionary:
			add(StringName(e.get("kind", "")), str(e.get("place", "")), str(e.get("text", "")))
