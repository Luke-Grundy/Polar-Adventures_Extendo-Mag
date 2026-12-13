# Rover & Inventory

> Fresh thread? Read `docs/CONTEXT.md` first; this guide only adds what is specific to this team.

**Owns:** `systems/rover/` (`RoverSpec`, `CargoBay`, `RoverCargo`, `RoverCondition`),
`data/rovers/`, `data/supplies/` numbers (`bulk`, `price`), `ui/rover_diagnostics/`.

**Job:** what the rover carries and what state it's in. See architecture.md, "Rover inventory and
diagnostics" and "Hooks for the bidding stage".

- `GameState.inventory` is a `RoverCargo`; keep `Inventory`'s API working for everyone else.
- Rover wear rolls from the world seed's `"rover"` stream. Saves store only the seed.
- The haul truck is about 14 x 8 m (Modelling's `assets/models/props/rover.tscn`); blueprint labels follow it.
- Next: the bidding stage that replaces the shop (Systems backlog item 4).
