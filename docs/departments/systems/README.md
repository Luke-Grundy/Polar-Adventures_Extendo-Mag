# Systems

**Owns:** `core/`, `systems/`, resource schemas, `tests/`, `tools/`.

**Job:** mechanics and data types. Keep content in data and logic in code.

- New mechanic = new resource type or component in `systems/`, a signal on `EventBus` if other scenes need to know, and a check in `tests/run_checks.gd`.
- Don't hard-code content (names, numbers, text) in scripts.

**Backlog:**
1. Supply use while driving (fuel per km, food per day) with a fail state.
2. Season effects: polar night / midnight sun lighting and event odds.
3. Crew specialties: Scientist documents wildlife, Historian documents fossils, Engineer repairs; feeds a journal.
4. Bring back the store using `SupplyType.price` and `CrewRole.starting_funds`.
5. Planet view: list a planet's regions and enter one (needs the solar system generator merged).
