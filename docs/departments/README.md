# Departments

Each department is its own Claude thread in the project and owns one branch of the game. Work moves between them as written handoffs.

| Department | Owns | Takes in | Hands off |
|---|---|---|---|
| [Art & Design](art_design/README.md) | `assets/concepts/`, palette, UI look, `ui/theme/` | Luke's ideas and reference | A design doc per location, asset or character |
| [Modelling](modelling/README.md) | `source_art/`, `assets/models/`, `assets/sprites/` | Design docs | Assets that meet `docs/pipeline/asset_spec.md` |
| [World & Level](world_level/README.md) | `world/planets/*/regions/` scenes and maps | Design docs + finished assets | Playable regions and landmark scenes |
| [Systems](systems/README.md) | `core/`, `systems/`, data schemas, `tests/` | Feature requests from any department | Mechanics and resource types |
| [Narrative & Science](narrative_science/README.md) | Landmark text, events, quiz, codex | Region design docs | Data in `.tres` files |

## Typical flow

1. Luke brings an idea and reference to **Art & Design**.
2. Art & Design writes a design doc from [the template](art_design/design_doc_template.md) and saves it in `docs/design/<area>/`.
3. **Modelling** builds the assets in the doc, **Narrative & Science** writes its text, **Systems** adds any new mechanic it needs.
4. **World & Level** puts it together in a region scene.

## Handoff notes

To ask another department for something, add a short markdown note in `docs/departments/<their folder>/inbox/`, named `YYYY-MM-DD_<topic>.md`, with what you need, why, and a link to the design doc. The receiving department moves it to `done/` when finished.
