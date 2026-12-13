# Landmark text for generated maps

**From:** Systems  **Design doc:** docs/architecture.md, "Generated trail maps"

Trail maps are now generated per run from `data/landmark_templates/`. The landmark descriptions were ported from the assignment, and several name specific routes ("Two routes lie ahead. The Cliff Face offers...", "A trail leads onward to the Research station"). On a generated map those routes may not exist.

**Asks:**
1. Rewrite each template's `description` without naming specific neighbouring places. The game can append the real routes itself.
2. Write a short `blurb` for any new crash-site template (one per terrain type).
3. Optional: more templates for new point-of-interest kinds (e.g. seal colony, ship debris, fossil bed, muskox herd), each with the terrain biomes it can sit on.

**Done (Narrative, Dec 13):** all 1-3 handled. Descriptions no longer name neighbours; `NarrativeFill.arrival_text` appends the real trails from the map. New crash blurbs for all four terrain types, and three new templates (muskox herd, seal colony, fossil bed).
