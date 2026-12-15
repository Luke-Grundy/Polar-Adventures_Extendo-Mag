# Second region: Fjord Peninsula (from Integration + Planets, issue #40)

**What:** Terra now has a second playable region, `world/planets/terra/regions/fjord_peninsula/`,
whose goal is a new template `data/landmark_templates/16_fjord_fuel_cache.tres` (Fjord Fuel Cache).
I wrote placeholder text for it (description + role notes) and the region `summary`. Please give
them your voice pass.

**Also changed:** `finish_goal_body` in `data/narrative/narrative.tres` now says "reached the
{goal}" instead of naming the North Pole Fuel Depot. `{goal}` is the run's goal landmark name
(filled in `TrailHud.show_finish`).

**Still yours to decide:** the fjord region reuses the polar trail's event deck and quiz. A
fjord-specific deck (`event_deck.tres` in the region folder) would make it feel different.
`incident_line` and `scan_region` still talk about the north pole only, which is still true for
the beacon.
