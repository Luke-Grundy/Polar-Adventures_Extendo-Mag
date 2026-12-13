# Narrative & Science

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** landmark text (`data/landmark_templates/*.tres`: `description`, `blurb`, `role_notes`), fixed game copy (`data/narrative/narrative.tres`), crew role text (`data/crew_roles/*.tres` `description`), travel events (`event_deck.tres`), quiz questions (`question_bank.tres`), and the future codex/journal.

**Job:** the words and the science. The original game is educational (Arctic ecology, fossils, permafrost), so facts should be checkable. Keep a source for any science fact in [sources.md](sources.md).

## Voice (Luke, Dec 13: "field journal, short")

- 60 to 90 words per place, plain and a bit warm, present tense, "you" = the crew.
- One checkable Arctic fact per place. One hazard or reason to move on.
- Never name another place in a description. The game appends the real trails.
- Each landmark gets one short `role_notes` line per crew specialty (`wildlife`, `fossils`, `repairs`), shown only to that role.

## Tokens

Text is filled by `NarrativeFill` (`systems/narrative/narrative_fill.gd`):

| Token | Becomes |
|---|---|
| `{leader}` | the reporting officer's name |
| `{crew}` | one other crew member (same one for the whole text) |
| `{role}` | the leader's role, e.g. Historian |
| `{place}`, `{grid}` | this place's name and grid ref (landmarks only) |
| `{terrain}` | tundra, sea ice, ice cap, mountains, polar ice |

Fields in `narrative.tres` list any extra tokens (`{routes}`, `{count}`, `{planet}`...). Travel events use `{crew}` and `effects` for supply changes, as before.

Arrival text = description + the role's note + "Trails lead on from here to the Valley (30 km) and ...". `tests/run_checks.gd` checks every token gets filled on generated maps.

**Next up:** codex entries per animal and fossil, landing-site arrival texts, a quiz pass in the same voice, and role-specific travel events (needs a `roles` filter on `TravelEvent` from Systems).
