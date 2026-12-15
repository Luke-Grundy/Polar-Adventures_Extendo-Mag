# Feature backlog (to do)

Ordered roughly by priority. Each item names its owner and when it counts as done. Add new
requests from Luke here; move finished items to the bottom with the PR that did them.

| # | Feature | Owner | Done when |
|---|---|---|---|
| 1 | **Route pathing.** Plan each trail on the top-down site map instead of driving in a straight line: a path search over the trail-map grid (A* on the 40 px cells or a finer cost grid) that weighs slope, biome (avoid open water and cliffs, prefer tundra and sea ice), and keeps roads smooth. The path is stored per `TrailEdge` (polyline in map px, seeded), drawn on the site map and the trail HUD map, graded into the terrain (`keep_clear_line` per segment) and followed by `RoverTravel`; trail km = path length. (Luke, Dec 13) | Integration & Systems (path search, RoverTravel), Planets & Terrain (cost grid, road grading) | Rover follows a curved, terrain-aware path between stops; same seed gives the same paths; run_checks checks every edge has a path |
| 3 | Supply use while driving (fuel per km, food per day) with a fail state | Integration & Systems | Running out ends the run with Narrative's text |
| 4 | Bidding stage replacing the shop (`RoverCargo` hooks ready). Open question for Luke: keep the funds economy? | Rover & Inventory + Systems | Bid on lots with `starting_funds`, won lots stowed |
| 5 | Season effects: polar night / midnight sun lighting and event odds | Systems + Camera & Rendering | Season changes light and events |
| 6 | Crew specialties feeding a journal (wildlife, fossils, repairs) | Systems + Narrative | Each role logs finds |
| 7 | Rover wear in travel (worn wheels slow the rover, Engineer repairs) | Rover & Inventory | `RoverCondition` affects speed and events |


## Done

- #8 Quiz voice pass and field guide codex pages with sources (Narrative & Science, closes #39: 32 questions rewritten, 15 `fg_*` pages, refs in `narrative_science/sources.md`).
- #9 Planet view lists a planet's regions and enters one: Fjord Peninsula is the second playable region (Planets + Systems, issue #40).
- #2 Consistent pixel density on the wall screen (Planets & Terrain, PR 17: bodies redrawn at apparent diameter, no scaling).
