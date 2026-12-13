# Narrative & Science: system report (prototype-v2)

The Narrative thread delivered PR 6 and closed; this report is kept by Integration.

## What it does

All game words come from data, in one voice: Luke's "field journal, short". 60 to 90 words per
place, present tense, one checkable Arctic fact and one hazard or reason to move on.

## Pieces

| Piece | Where | Notes |
|---|---|---|
| Fixed copy | `data/narrative/narrative.tres` (`NarrativeText`) | Grouped in the Inspector: Incident report, Wall screen prompts, Trail, Finish |
| Landmark text | `data/landmark_templates/*.tres` | 15 templates: depot, 4 crash sites (tundra, mountain, sea ice, glacier), 10 points of interest. `description`, `blurb`, `role_notes` per specialty |
| Events | `polar_trail/event_deck.tres` | `{crew}` token, weights, biome filters, supply effects |
| Quiz | `polar_trail/question_bank.tres` | 32 questions (from the assignment; needs a voice pass) |
| Sources | `docs/departments/narrative_science/sources.md` | One source per science fact |
| Filler | `systems/narrative/narrative_fill.gd` (`NarrativeFill`) | Tokens and arrival text |

## Tokens

`{leader}`, `{crew}` (one other crew member, same for the whole text), `{role}`, `{place}`,
`{grid}`, `{terrain}`, plus per-field tokens (`{routes}`, `{count}`, `{planet}`, `{number}`...).

## Arrival text

description + the player's role note (Scientist: wildlife, Historian: fossils, Engineer: repairs)
+ the real trails onward from the generated map ("Trails lead on from here to ..."). Descriptions
never name neighbouring places, so text stays true on every generated map.

## Seeded

Which crew member `{crew}` names comes from the world seed's `narrative` stream (arrival text) and
`events` stream (travel events), so a seed always tells the same story.

## Verified

`run_checks` fills every token on several generated maps and checks the arrival text names each
real trail; QA's matrix ran 61 full runs with no unfilled tokens.

## Next (no owner while the thread is closed)

Codex entries per animal and fossil, a quiz rewrite in the same voice with sources, role-specific
travel events (needs a `roles` filter on `TravelEvent`), text for the Orbit stage prompt and the
depot megastructure.
