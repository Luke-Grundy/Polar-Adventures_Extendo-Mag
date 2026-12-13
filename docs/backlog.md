# Feature backlog (to do)

Ordered roughly by priority. Each item names its owner and when it counts as done. Add new
requests from Luke here; move finished items to the bottom with the PR that did them.

| # | Feature | Owner | Done when |
|---|---|---|---|
| 1 | **Route pathing.** Plan each trail on the top-down site map instead of driving in a straight line: a path search over the trail-map grid (A* on the 40 px cells or a finer cost grid) that weighs slope, biome (avoid open water and cliffs, prefer tundra and sea ice), and keeps roads smooth. The path is stored per `TrailEdge` (polyline in map px, seeded), drawn on the site map and the trail HUD map, graded into the terrain (`keep_clear_line` per segment) and followed by `RoverTravel`; trail km = path length. (Luke, Dec 13) | Integration & Systems (path search, RoverTravel), Planets & Terrain (cost grid, road grading) | Rover follows a curved, terrain-aware path between stops; same seed gives the same paths; run_checks checks every edge has a path |
| 2 | **Consistent pixel density on the wall screen.** Every refinement stage has a measurable camera-to-planet distance, and each planet's rendered size comes from that distance so all pixels are the same size as planets move closer or further. (Luke, Dec 13) | Planets & Terrain | One focal length per stage; planet pixel size follows distance; a check asserts pixel scale stays within one texel |
| 3 | Supply use while driving (fuel per km, food per day) with a fail state | Integration & Systems | Running out ends the run with Narrative's text |
| 4 | Bidding stage replacing the shop (`RoverCargo` hooks ready). Open question for Luke: keep the funds economy? | Rover & Inventory + Systems | Bid on lots with `starting_funds`, won lots stowed |
| 5 | Season effects: polar night / midnight sun lighting and event odds | Systems + Camera & Rendering | Season changes light and events |
| 6 | Crew specialties feeding a journal (wildlife, fossils, repairs) | Systems + Narrative | Each role logs finds |
| 7 | Rover wear in travel (worn wheels slow the rover, Engineer repairs) | Rover & Inventory | `RoverCondition` affects speed and events |
| 8 | Quiz voice pass and codex entries, with sources | Narrative & Science | Quiz rewritten; codex per animal/fossil |
| 9 | Planet view: list a planet's regions and enter one | Planets + Systems | Second region playable |
