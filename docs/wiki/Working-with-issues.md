# Working with issues

Every piece of work is a GitHub issue, so progress can be followed from the issue list.

## Labels

- **Team** (one or more): `team: integration`, `team: planets-terrain`, `team: camera-rendering`,
  `team: modelling`, `team: art-design`, `team: narrative-science`, `team: rover-inventory`,
  `team: performance`, `team: qa-playtest`. An issue shared by two teams gets both labels.
- **Type:** `feature`, `bug`, `playtest-feedback` (from Luke playing the game).
- **`needs-luke`:** waiting on a check or a decision from Luke.

## The loop

1. A thread starts work by opening an issue (or finding the existing one) with its team label.
2. Progress and questions go in issue comments.
3. The PR into `claude/godot-base` says `Closes #N`, so merging closes the issue.
4. Cross-team asks: open an issue with the other team's label. The team `inbox/` notes still
   work and link the issue.

Note: GitHub only auto-closes from PRs merged into the default branch (`main`). Integration closes
issues by hand when it merges into `claude/godot-base`, or when `main` is updated.

## Playtest feedback

Luke's notes from a playtest become one issue per problem, labelled `playtest-feedback`, plus
`bug` if something is broken and the team that owns the area.
