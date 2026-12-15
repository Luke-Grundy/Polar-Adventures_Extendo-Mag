# Gameplay Systems / UI report: rover inventory and diagnostics

Tag: `prototype-v2` (7d64300). Thread: "Build rover inventory diagnostics screen". PRs 9 and 10.

This is the groundwork for the **bidding stage**, which replaces the assignment's shop. The rover now
carries the crew's supplies in cabin bays with limited room, and a diagnostics screen shows the
rover's cargo and capabilities. The bidding itself is not built yet.

Systems in this report:

1. Rover cargo (`RoverCargo`, `CargoBay`, `SupplyType.bulk`)
2. Rover spec and capabilities (`RoverSpec`)
3. Seeded rover wear (`RoverCondition`)
4. Diagnostics screen (`ui/rover_diagnostics/`)
5. Bidding hooks

---

## 1. Rover cargo

**What it does.** Holds the run's supplies (food, water, fuel, oxygen, equipment) and knows which
cabin bay every unit sits in. `RoverCargo` extends the existing `Inventory`, so travel events, the
field quiz, saves and the HUD all work unchanged through `get_amount / add / remove / set_amount`.

- When a total goes up, the extra is stowed into the bays that accept that supply, in fill order
  (`fill_priority`, then list order). Dedicated bays fill first, and the roof rack takes the overflow.
- When a total goes down, it comes out of the last-filled bay first, so the roof rack empties before
  the galley.
- With `enforce_capacity` on, a full rover turns supplies away. It emits `overflowed`, which
  `GameState` forwards as `EventBus.cargo_overflowed`, and the HUD shows "Rover full: N food left behind."
- Saves are unchanged: totals are saved and bays are rebuilt by stowing them again on load.

**Where it lives.**

| File | Role |
|---|---|
| `systems/rover/rover_cargo.gd` | `RoverCargo`: stowing, unstowing, bay queries, bidding hooks |
| `systems/rover/cargo_bay.gd` | `CargoBay` resource: one storage area |
| `systems/inventory/supply_type.gd` | added `bulk` (cargo space per unit) |
| `data/supplies/*.tres` | `bulk` values; colours now Art & Design crate colours (`ArtPalette.CRATES`) |
| `core/game_state.gd` | `inventory` is a `RoverCargo` (`new_cargo()`), `rover_id` saved |
| `core/event_bus.gd` | `cargo_overflowed(supply_id, amount)` |

**Inspector tunables.**

- `CargoBay` (sub-resources in `data/rovers/expedition_8x8.tres`): `id`, `display_name`,
  `short_name` (label in the slot), `description`, `capacity` (cargo space), `accepts` (supply ids;
  empty = anything), `fill_priority` (lower fills first).
- `SupplyType.bulk`: food 0.25, water 0.25, fuel 0.5, oxygen 1, equipment 2.

Bays on the expedition truck:

| Bay | Takes | Capacity | Holds |
|---|---|---|---|
| Galley | food | 56 | 224 food |
| Water tank | water | 44 | 176 water |
| Oxygen rack | oxygen | 24 | 24 oxygen |
| Port fuel tank | fuel | 10 | 20 fuel |
| Starboard fuel tank | fuel | 10 | 20 fuel |
| Equipment bay | equipment | 26 | 13 equipment |
| Roof rack (priority 10) | anything | 30 | overflow |

Every role's starting supplies fit without touching the roof rack. The Scientist is the biggest
loadout (200 food, 150 water, 30 fuel, 20 oxygen, 10 equipment).

## 2. Rover spec and capabilities

**What it does.** One resource per rover model describes its bays and what it can do. The
diagnostics screen reads it. Later systems (supply use while driving, bidding) should read the same rates.

**Where it lives.** `systems/rover/rover_spec.gd`, data in `data/rovers/expedition_8x8.tres`,
loaded by `DataRegistry.rovers` / `get_rover(id)`. Current rover: `GameState.rover_spec()`.

**Inspector tunables** (grouped):

- Cargo: `bays`, `enforce_capacity`
- Drive: `wheel_count` 8, `top_speed_kmh` 40, `fuel_per_km` 0.12, `drivetrain`
- Life support: `crew_seats` 5, `food_per_crew_day` 2, `water_per_crew_day` 1.5,
  `oxygen_per_crew_day` 0.2, `heater_kw` 6
- Power and comms: `battery_kwh` 120, `radio_range_km` 60
- Seeded wear: `worst_wheel` 0.72, `worst_hull` 0.8, `worst_battery` 0.75

These numbers are display-only for now. Nothing uses fuel or food while driving yet.

## 3. Seeded rover wear

**What it does.** Each run rolls the condition of the rover's 8 wheels, hull and battery, plus a call
sign (e.g. PA-376). It uses the universal world seed's `"rover"` stream, so the same seed always
gives the same rover and saves only need the seed.

**Where it lives.** `systems/rover/rover_condition.gd` (`RoverCondition.roll(spec, world_seed)`, which
uses `Seeds.rng(world_seed, "rover")`), `GameState.rover_condition()`. The stream is listed in `core/seeds.gd`.

**Tunables.** The `worst_*` ranges on `RoverSpec`.

**Wear in travel (issue #38).** `GameState.condition` holds the live wear for the run. Every km
`RoverTravel` calls `RoverCondition.wear()` (spec `wheel_wear_per_km` x each wheel's seeded
`wear_rates`, no random rolls), drives at `speed_factor()` (lerp `worn_out_speed`..1 by average
wheel) and passes the average wheel to `EventDeck.roll`, where `TravelEvent.wear_weight` makes
breakdowns likelier on worn wheels and `wheel_damage` hits a `{wheel}`. A leader role with
`CrewRole.field_repair` > 0 (Ship Engineer = 1.0) patches the worst wheel below `repair_below`
for `repair_equipment_cost` equipment; `RoverTravel.repaired` flashes it on the HUD. Saves keep
`rover_wheels`. Tunables: RoverSpec "Wear in travel" group.

## 4. Diagnostics screen

**What it does.** A see-through hologram screen opened with **Tab** or **I** on the trail, or "Rover
diagnostics" in the expedition menu. It holds the rover while it's open and returns to the menu if
it was opened from there.

- Left: `RoverBlueprint`, a top-down x-ray of the 8-wheel truck drawn in lines (grid, hull, cab
  seats, wheels with tread, chassis rails, dimension callouts, scan line).
- **CARGO** tab: a `CargoBaySlot` over each bay shows its short name, a crate-colour swatch with
  the supply and amount, a fill gauge and fill %. The outline turns orange when the bay is nearly
  full. Clicking a bay shows its details. The right page has the selected bay and a manifest:
  amount aboard and room left for each supply, total space used and list value.
- **DRIVE**: wheels light up with each wheel's condition (orange under 80%), plus top speed,
  drivetrain, fuel use, range on current fuel, average and most-worn wheel.
- **LIFE SUPPORT**: seats and bunks with crew dots, heater coil, crew aboard, days of food, water
  and oxygen at the daily rations, and cabin seal.
- **POWER**: battery pack and cables to the hub motors, light bar, radio mast, battery health,
  usable kWh, hours of heat on battery, radio range and hull integrity.

**Where it lives.**

| File | Role |
|---|---|
| `ui/rover_diagnostics/rover_diagnostics.tscn` | saved node tree (baked by `tools/bake_scenes.gd`) |
| `ui/rover_diagnostics/rover_diagnostics.gd` | `RoverDiagnostics`: data, tabs, pages, `build_default_nodes()` |
| `ui/rover_diagnostics/rover_blueprint.gd` | `RoverBlueprint`: the x-ray drawing, `to_px` / `m_rect` in metres |
| `ui/rover_diagnostics/cargo_bay_slot.gd` | `CargoBaySlot`: one bay on the blueprint |
| `ui/hud/trail_hud.gd` | `open_diagnostics()`, Tab/I action, menu button, overflow toast |
| `project.godot` | input action `rover_diagnostics` (Tab, I) |

Node tree: `RoverDiagnostics > Backdrop, Hologram (CanvasGroup, hologram shader) > Frame, Title,
Subtitle, Tabs (4 buttons), Blueprint > Bays > Galley, WaterTank, OxygenRack, FuelLeft, FuelRight,
EquipmentBay, RoofRack; Highlights; Pages > Cargo, Drive, Life, Power; Footer`. Values go into
`%UniqueName` labels, so you can move and restyle them freely. Slots are linked to bays by
`bay_id`, so you can drag and resize them in the editor.

**Inspector tunables.**

- `RoverDiagnostics`: Preview (`preview_rover`, `preview_role`, `preview_seed`), Behaviour
  (`start_tab`, `free_on_close`), Look (`backdrop_color`, font sizes).
- `RoverBlueprint`: `focus`, Scale (`px_per_m` 64, `rover_center`, `length_label` "14 m",
  `width_label` "8 m"), Look (line, dim, fill, glow, grid colours, `grid_step`, `warning_color`,
  `wheel_warning` 0.8, `text_size`, `scan_seconds`).
- `CargoBaySlot`: `bay_id`, Look (colours, `gauge_alpha`, `gauge_height`, `full_warning` 0.95).
- The Hologram material's `tint_mix` is 0.3, lower than the wall screen's 0.6, so crate colours
  and orange warnings still read through the cyan.

**Editor preview.** The scripts are `@tool`. Open the scene, or run it with F6, and it shows the
Scientist's loadout rolled from seed 1405, with no game running.

## 5. Bidding hooks

The bidding stage can plug in without changing the cargo:

- `cargo.space_for(supply_id)`: units that still fit across every bay that takes it.
- `cargo.fits(lot)` and `cargo.lot_overflow(lot)`: check a lot `{supply_id: amount}` before bidding.
  This runs on a copy, so supplies sharing the roof rack are counted together.
- `cargo.stow_lot(lot, preferred_bay)`: load a won lot. It returns what didn't fit.
- `cargo.value_of(lot)`: list value from `SupplyType.price`. `CrewRole.starting_funds` is still there as the purse.
- `cargo.bay_changed` and `EventBus.cargo_overflowed` for UI.

## How it's tested

`godot --headless --path . -s tests/run_checks.gd` (must print `All checks passed.`):

- The expedition rover is registered with its bays.
- Each role's starting supplies fit their own bays, with the roof rack empty.
- Fuel fills the port tank first. Food past the galley goes on the roof rack and comes off it first.
- `space_for`, `fits`, `lot_overflow` (and that it doesn't change the cargo), `stow_lot`, `value_of`.
- A save round trip keeps totals and bay contents.
- Same seed gives the same wear. A different seed gives different wear.
- The diagnostics scene has a slot for every bay.
- In the generated-map run: the run's inventory is a `RoverCargo`, and the diagnostics open from the
  HUD on the run's rover and close again.

Screenshots were taken headless with Vulkan on lavapipe: each tab, the roof rack overflow, and the
screen in game over the 3D trail (`/mnt/project-files/rover-diagnostics/`).

## Still open

1. **Bidding stage**: lots, bids, the purse and the screen. It uses the hooks above.
2. **Supply use while driving** (Systems backlog 1): use `fuel_per_km` and the daily rations, with a fail state.
3. **Wear effects**: worn wheels slow the rover and the Engineer repairs (Systems backlog 6). Wear is
   only shown for now and never changes during a run.
4. **Cabin screen**: Modelling's haul-truck rover has a `Screen_Diag` quad in its walk-in cabin. The
   diagnostics could render there in the Cabin camera view.
5. **Blueprint vs the new truck**: the drawing is a schematic of the older 5 m 8x8. The callouts now
   say 14 x 8 m. Redraw it from the haul truck's top view if you want it to match.
6. **Overflow choices**: a full rover silently drops the extra, with a toast. The bidding stage may
   want to ask the player what to leave behind instead.
7. **Text**: bay descriptions and stat captions are placeholder copy, so Narrative can rewrite them.
