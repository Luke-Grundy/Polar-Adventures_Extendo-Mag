@tool
class_name NarrativeText
extends Resource
## Fixed game copy written by Narrative & Science: the incident report, map prompts, route lines
## and finish screens. Text can use tokens filled by NarrativeFill: {leader}, {crew}, {role},
## {place}, {grid}, {terrain}, plus the ones listed on each field.

@export_group("Incident report")
@export var form_title: String = "INCIDENT REPORT"
## {number} = random report number.
@export var form_code: String = "Form PA-6  //  Report no. PA-{number}"
@export_multiline var incident_line: String
@export var submit_label: String = "SUBMIT REPORT"
## Shown in the prompt when a role is picked. {role}, {description}.
@export_multiline var role_prompt: String

@export_group("Wall screen prompts")
@export_multiline var scan_system: String
## {planet}, {scan_note}, {coords}.
@export_multiline var scan_planet: String
## {planet}.
@export_multiline var scan_region: String
## {count} = number of crash sites.
@export_multiline var scan_sites: String

@export_group("Trail")
## {routes} = the one trail onward, e.g. "the Ravine (40 km)".
@export_multiline var route_one: String
## {routes} = "the Valley (30 km) and the Ravine (40 km)", {count} = number of trails.
@export_multiline var route_many: String

@export_group("Finish")
@export var finish_goal_title: String = "Expedition complete!"
@export_multiline var finish_goal_body: String
@export var finish_quit_title: String = "You ended the expedition."
@export_multiline var finish_quit_body: String

@export_group("Field journal")
## Added to the finish screen. {finds} = "3 wildlife sightings and 1 repair".
@export_multiline var journal_line: String = "{leader}'s field journal holds {finds}."
@export_multiline var journal_empty: String = "The field journal is still blank."
## CrewRole.specialty -> "one|many" words for the journal summary.
@export var find_words: Dictionary = {
	"wildlife": "wildlife sighting|wildlife sightings",
	"fossils": "fossil find|fossil finds",
	"repairs": "field repair|field repairs",
}
