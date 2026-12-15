# Fjord Fuel Cache model (from Integration + Planets, issue #40)

**What:** the second region's goal, Fjord Fuel Cache (`data/landmark_templates/16_fjord_fuel_cache.tres`),
uses icon `depot`, so it currently spawns the North Pole depot megastructure. A smaller cache
(a couple of tanks in a ridge saddle) would fit the text. Give it its own icon, e.g. `fuel_cache`,
drop `assets/models/props/fuel_cache.tscn`, and switch the template's icon (and add a map icon in
`ui/screen/map_icons.gd`, Planets/Integration can do that part).
