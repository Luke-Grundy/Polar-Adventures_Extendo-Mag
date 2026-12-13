# Rover & Inventory

**Job:** what the rover carries and what state it's in (architecture.md: "Rover inventory and
diagnostics", "Hooks for the bidding stage").

- `GameState.inventory` is a `RoverCargo`; keep `Inventory`'s API working for everyone else.
- Rover wear rolls from the `"rover"` stream. Blueprint labels follow the 14 x 8 m haul truck.
- Next: the bidding stage that replaces the shop (backlog #4).
