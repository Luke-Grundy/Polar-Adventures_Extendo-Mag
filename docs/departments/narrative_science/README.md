# Narrative & Science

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

Report: `docs/reports/narrative.md`.

## Quiz and field guide (Dec 15, #39)

- Quiz (`question_bank.tres`, 32 questions): one short line of what the crew sees, then the question. Choices under 30 characters (they are buttons in the band). Spread answers over A to D. No tokens: quiz text is not run through `NarrativeFill`.
- Field guide: one `CodexPage` per animal or fossil in `data/codex/fg_<name>.tres`, category `Field guide`. Blocks: At a glance (stats), Field notes (bullets), Where the crew finds it (stop | look for), Sources (short form; full refs in [sources.md](sources.md)). New animal = copy a page, keep numbers from a named source.

**Next up:** landing-site arrival texts, more role-only journal events (`TravelEvent.roles` + `find`, see the Field journal codex page), and linking journal finds to their field guide pages.
